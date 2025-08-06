# VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.tags,
    {
      Name                                        = "${var.cluster_name}-vpc"
      "kubernetes.io/cluster/${var.cluster_name}" = "shared"
    }
  )
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-igw"
    }
  )
}

# Public Subnets
resource "aws_subnet" "public" {
  count = length(var.public_subnet_cidrs)

  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = merge(
    var.tags,
    {
      Name                                        = "${var.cluster_name}-public-${var.availability_zones[count.index]}"
      "kubernetes.io/role/elb"                    = "1"
      "kubernetes.io/cluster/${var.cluster_name}" = "shared"
    }
  )
}

# Private Subnets
resource "aws_subnet" "private" {
  count = length(var.private_subnet_cidrs)

  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = var.availability_zones[count.index]

  tags = merge(
    var.tags,
    {
      Name                                        = "${var.cluster_name}-private-${var.availability_zones[count.index]}"
      "kubernetes.io/role/internal-elb"           = "1"
      "kubernetes.io/cluster/${var.cluster_name}" = "shared"
    }
  )
}

# Elastic IP for NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-nat-eip"
    }
  )

  depends_on = [aws_internet_gateway.main]
}

# Single NAT Gateway (for cost savings in dev)
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public[0].id

  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-nat"
    }
  )

  depends_on = [aws_internet_gateway.main]
}

# Public Route Table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-public-rt"
    }
  )
}

# Public Route Table Associations
resource "aws_route_table_association" "public" {
  count = length(var.public_subnet_cidrs)

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Private Route Table
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-private-rt"
    }
  )
}

# Private Route Table Associations
resource "aws_route_table_association" "private" {
  count = length(var.private_subnet_cidrs)

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# Pre-destroy cleanup to remove VPC dependencies
resource "null_resource" "vpc_cleanup" {
  triggers = {
    vpc_id = aws_vpc.main.id
    region = var.aws_region
  }

  lifecycle {
    # Run cleanup before VPC deletion
    create_before_destroy = false
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""
      VPC_ID=${self.triggers.vpc_id}
      REGION=${self.triggers.region}
      
      echo "════════════════════════════════════════════════════════════════"
      echo "  VPC PRE-DESTROY CLEANUP: $VPC_ID"
      echo "════════════════════════════════════════════════════════════════"
      
      # Clean Security Groups (4 passes)
      for pass in 1 2 3 4; do
        SG_LIST=$(aws ec2 describe-security-groups --region $REGION --filters "Name=vpc-id,Values=$VPC_ID" --output json 2>/dev/null | \
          jq -r '.SecurityGroups[]|select(.GroupName!="default")|.GroupId' 2>/dev/null)
        if [ -n "$SG_LIST" ]; then
          echo "$SG_LIST" | while read sg; do
            if [ -n "$sg" ]; then
              ING=$(aws ec2 describe-security-groups --group-ids "$sg" --region $REGION --output json 2>/dev/null | jq -c '.SecurityGroups[0].IpPermissions' 2>/dev/null)
              EGR=$(aws ec2 describe-security-groups --group-ids "$sg" --region $REGION --output json 2>/dev/null | jq -c '.SecurityGroups[0].IpPermissionsEgress' 2>/dev/null)
              [ -n "$ING" ] && [ "$ING" != "[]" ] && aws ec2 revoke-security-group-ingress --group-id "$sg" --ip-permissions "$ING" --region $REGION 2>/dev/null || true
              [ -n "$EGR" ] && [ "$EGR" != "[]" ] && aws ec2 revoke-security-group-egress --group-id "$sg" --ip-permissions "$EGR" --region $REGION 2>/dev/null || true
              aws ec2 delete-security-group --group-id "$sg" --region $REGION 2>/dev/null && echo "  ✓ Deleted SG: $sg" || true
            fi
          done
        fi
        [ $pass -lt 4 ] && sleep 3
      done
      
      # Release Elastic IPs
      EIP_LIST=$(aws ec2 describe-addresses --region $REGION --filters "Name=domain,Values=vpc" --output json 2>/dev/null | \
        jq -r '.Addresses[]|select(.AssociationId==null)|.AllocationId' 2>/dev/null)
      if [ -n "$EIP_LIST" ]; then
        echo "$EIP_LIST" | while read eip; do
          aws ec2 release-address --allocation-id "$eip" --region $REGION 2>/dev/null && echo "  ✓ Released EIP: $eip" || true
        done
      fi
      
      echo "✅ VPC cleanup complete"
    EOT
  }

  depends_on = [aws_vpc.main]
}
