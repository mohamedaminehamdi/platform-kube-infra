##############################
# Secrets Store CSI Driver
##############################

# OIDC Provider for IRSA
# Note: If OIDC provider already exists, import it first:
# terraform import aws_iam_openid_connect_provider.eks <provider-arn>
data "tls_certificate" "eks" {
  url = module.eks_cluster.cluster_oidc_issuer
}

resource "aws_iam_openid_connect_provider" "eks" {
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.eks.certificates[0].sha1_fingerprint]
  url             = module.eks_cluster.cluster_oidc_issuer

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-oidc-provider"
  })
}

# Pre-destroy hook: Remove Helm releases before cluster is destroyed
# This prevents refresh errors during terraform destroy
resource "null_resource" "helm_cleanup" {
  triggers = {
    cluster_id = module.eks_cluster.cluster_id
    region     = var.aws_region
  }

  lifecycle {
    create_before_destroy = false
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""
      
      # Refresh AWS credentials if using SSO
      if command -v aws sso login &> /dev/null; then
        aws sts get-caller-identity &>/dev/null || aws sso login || true
      fi
      
      echo "════════════════════════════════════════════════════════════════"
      echo "  HELM CLEANUP: Removing Helm releases before cluster destruction..."
      echo "  Cluster: ${self.triggers.cluster_id}"
      echo "  Region: ${self.triggers.region}"
      echo "  Time: $(date)"
      echo "════════════════════════════════════════════════════════════════"
      
      # Update kubeconfig
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_id} 2>/dev/null || {
        echo "  ⚠️  Cluster not accessible, skipping Helm cleanup"
        exit 0
      }
      
      # Remove Helm releases
      echo "[1/2] Removing secrets-store-csi-driver..."
      helm uninstall secrets-store-csi-driver -n kube-system 2>/dev/null || echo "  ⚠️  secrets-store-csi-driver not found or already removed"
      
      echo "[2/2] Removing argocd..."
      helm uninstall argocd -n argocd 2>/dev/null || echo "  ⚠️  argocd not found or already removed"
      
      echo "════════════════════════════════════════════════════════════════"
      echo "  ✅ HELM CLEANUP COMPLETE"
      echo "  Completed at: $(date)"
      echo "════════════════════════════════════════════════════════════════"
      exit 0
    EOT
  }

  depends_on = [module.eks_cluster]
}

# Secrets Store CSI Driver - Base Driver (using local-exec to avoid provider chicken-and-egg)
resource "null_resource" "secrets_store_csi_driver_install" {
  triggers = {
    cluster_id = module.eks_cluster.cluster_id
    region     = var.aws_region
    version    = "1.4.0"
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""

      # Configure kubectl
      aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks_cluster.cluster_id}

      # Add Helm repo
      helm repo add secrets-store-csi-driver https://kubernetes-sigs.github.io/secrets-store-csi-driver/charts
      helm repo update secrets-store-csi-driver

      # Install CSI driver
      helm upgrade --install secrets-store-csi-driver secrets-store-csi-driver/secrets-store-csi-driver \
        --version 1.4.0 \
        --namespace kube-system \
        --set syncSecret.enabled=true \
        --set syncSecret.secretCreation=merge \
        --wait --timeout 10m

      echo "✅ Secrets Store CSI Driver installed successfully"
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_id} 2>/dev/null || exit 0
      helm uninstall secrets-store-csi-driver -n kube-system 2>/dev/null || true
      exit 0
    EOT
  }

  depends_on = [module.eks_node_group, null_resource.helm_cleanup]
}

# Secrets Store CSI Driver - AWS Provider
# Using kubectl apply instead of Helm to avoid ServiceAccount ownership conflicts
# The base CSI driver creates a ServiceAccount that conflicts with Helm's ownership model
resource "null_resource" "secrets_store_csi_driver_provider_aws" {
  # Trigger re-installation if CSI driver changes
  triggers = {
    csi_driver_version = null_resource.secrets_store_csi_driver_install.triggers.version
    cluster_endpoint   = module.eks_cluster.cluster_endpoint
    cluster_id         = module.eks_cluster.cluster_id
    region             = var.aws_region
  }

  provisioner "local-exec" {
    command = <<-EOT
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      # Update kubeconfig to ensure connection to cluster
      aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks_cluster.cluster_id}
      
      # Apply AWS provider with validation disabled to avoid timing issues
      kubectl apply -f https://raw.githubusercontent.com/aws/secrets-store-csi-driver-provider-aws/main/deployment/aws-provider-installer.yaml --validate=false
    EOT
  }

  # Clean up on destroy
  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      # Update kubeconfig first
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_id} 2>/dev/null || {
        echo "  ⚠️  Cluster not accessible, skipping CSI provider cleanup"
        exit 0
      }
      
      kubectl delete -f https://raw.githubusercontent.com/aws/secrets-store-csi-driver-provider-aws/main/deployment/aws-provider-installer.yaml --ignore-not-found=true || true
      exit 0
    EOT
  }

  depends_on = [
    null_resource.secrets_store_csi_driver_install,
    module.eks_node_group
  ]
}

##############################
# Automatic Cleanup for Kubernetes-created AWS Resources
# This null_resource automatically cleans up AWS resources created by Kubernetes
# during the destroy phase, preventing VPC deletion errors
##############################

resource "null_resource" "cleanup_k8s_resources" {
  # Trigger on any change to ensure cleanup runs
  triggers = {
    cluster_id = module.eks_cluster.cluster_id
    vpc_id     = module.vpc.vpc_id
    region     = var.aws_region
  }

  lifecycle {
    # Ensure cleanup runs before VPC deletion
    create_before_destroy = false
  }

  # Automatic cleanup runs when resource is destroyed
  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""
      export AWS_MAX_ATTEMPTS=3
      export AWS_RETRY_MODE=standard
      
      # Refresh AWS credentials if using SSO or assume role
      if command -v aws sso login &> /dev/null; then
        aws sts get-caller-identity &>/dev/null || aws sso login || true
      fi
      
      echo "════════════════════════════════════════════════════════════════"
      echo "  AUTO-CLEANUP: Starting VPC ${self.triggers.vpc_id} cleanup..."
      echo "  Region: ${self.triggers.region}"
      echo "  Time: $(date)"
      echo "════════════════════════════════════════════════════════════════"
      
      # Function to wait for resource deletion with timeout
      wait_for_deletion() {
        local resource_type=$1
        local check_cmd=$2
        local max_wait=$${3:-120}
        local elapsed=0
        while [ $elapsed -lt $max_wait ]; do
          if eval "$check_cmd" 2>/dev/null | grep -q .; then
            sleep 5
            elapsed=$((elapsed + 5))
            echo "  Waiting for $resource_type to delete... ($${elapsed}s/$${max_wait}s)"
          else
            echo "  ✓ $resource_type deleted"
            return 0
          fi
        done
        echo "  ⚠️  Timeout waiting for $resource_type (continuing anyway)"
        return 0
      }
      
      # STEP 1: Delete Load Balancers
      echo "[1/8] Cleaning up Load Balancers..."
      ELB_LIST=$(aws elb describe-load-balancers --region ${self.triggers.region} --output json 2>/dev/null | \
        jq -r '.LoadBalancerDescriptions[]|select(.VPCId=="${self.triggers.vpc_id}")|.LoadBalancerName' 2>/dev/null)
      if [ -n "$ELB_LIST" ]; then
        echo "$ELB_LIST" | while read lb; do 
          [ -n "$lb" ] && aws elb delete-load-balancer --load-balancer-name "$lb" --region ${self.triggers.region} 2>/dev/null && echo "  ✓ Deleted ELB: $lb"
        done
        wait_for_deletion "ELB" "aws elb describe-load-balancers --region ${self.triggers.region} --output json 2>/dev/null | jq -r '.LoadBalancerDescriptions[]|select(.VPCId==\"${self.triggers.vpc_id}\")|.LoadBalancerName'" 90
      fi
      
      ALB_LIST=$(aws elbv2 describe-load-balancers --region ${self.triggers.region} --output json 2>/dev/null | \
        jq -r '.LoadBalancers[]|select(.VpcId=="${self.triggers.vpc_id}")|.LoadBalancerArn' 2>/dev/null)
      if [ -n "$ALB_LIST" ]; then
        echo "$ALB_LIST" | while read lb; do 
          [ -n "$lb" ] && aws elbv2 delete-load-balancer --load-balancer-arn "$lb" --region ${self.triggers.region} 2>/dev/null && echo "  ✓ Deleted ALB/NLB: $lb"
        done
        wait_for_deletion "ALB/NLB" "aws elbv2 describe-load-balancers --region ${self.triggers.region} --output json 2>/dev/null | jq -r '.LoadBalancers[]|select(.VpcId==\"${self.triggers.vpc_id}\")|.LoadBalancerArn'" 90
      fi
      
      # STEP 2: Delete NAT Gateways
      echo "[2/8] Cleaning up NAT Gateways..."
      NAT_LIST=$(aws ec2 describe-nat-gateways --region ${self.triggers.region} --filter "Name=vpc-id,Values=${self.triggers.vpc_id}" --output json 2>/dev/null | \
        jq -r '.NatGateways[]|select(.State!="deleted" and .State!="deleting")|.NatGatewayId' 2>/dev/null)
      if [ -n "$NAT_LIST" ]; then
        echo "$NAT_LIST" | while read nat; do 
          [ -n "$nat" ] && aws ec2 delete-nat-gateway --nat-gateway-id "$nat" --region ${self.triggers.region} 2>/dev/null && echo "  ✓ Deleted NAT Gateway: $nat"
        done
        wait_for_deletion "NAT Gateway" "aws ec2 describe-nat-gateways --region ${self.triggers.region} --filter Name=vpc-id,Values=${self.triggers.vpc_id} --output json 2>/dev/null | jq -r '.NatGateways[]|select(.State!=\"deleted\" and .State!=\"deleting\")|.NatGatewayId'" 120
      fi
      
      # STEP 3: Delete Network Interfaces (must be before Security Groups)
      echo "[3/8] Cleaning up Network Interfaces..."
      for i in 1 2; do
        ENI_LIST=$(aws ec2 describe-network-interfaces --region ${self.triggers.region} --filters "Name=vpc-id,Values=${self.triggers.vpc_id}" --output json 2>/dev/null | \
          jq -r '.NetworkInterfaces[]|select(.Status!="in-use")|.NetworkInterfaceId' 2>/dev/null)
        if [ -n "$ENI_LIST" ]; then
          echo "$ENI_LIST" | while read eni; do 
            [ -n "$eni" ] && aws ec2 delete-network-interface --network-interface-id "$eni" --region ${self.triggers.region} 2>/dev/null && echo "  ✓ Deleted ENI: $eni"
          done
        fi
        [ $i -lt 2 ] && sleep 5
      done
      
      # STEP 4: Delete VPC Endpoints
      echo "[4/8] Cleaning up VPC Endpoints..."
      VPCE_LIST=$(aws ec2 describe-vpc-endpoints --region ${self.triggers.region} --filters "Name=vpc-id,Values=${self.triggers.vpc_id}" --output json 2>/dev/null | \
        jq -r '.VpcEndpoints[].VpcEndpointId' 2>/dev/null)
      if [ -n "$VPCE_LIST" ]; then
        echo "$VPCE_LIST" | while read vpce; do 
          [ -n "$vpce" ] && aws ec2 delete-vpc-endpoints --vpc-endpoint-ids "$vpce" --region ${self.triggers.region} 2>/dev/null && echo "  ✓ Deleted VPC Endpoint: $vpce"
        done
        sleep 10
      fi
      
      # STEP 5: Delete Security Groups (4 passes, more aggressive)
      echo "[5/8] Cleaning up Security Groups (4 passes)..."
      for pass in 1 2 3 4; do
        SG_LIST=$(aws ec2 describe-security-groups --region ${self.triggers.region} --filters "Name=vpc-id,Values=${self.triggers.vpc_id}" --output json 2>/dev/null | \
          jq -r '.SecurityGroups[]|select(.GroupName!="default")|.GroupId' 2>/dev/null)
        if [ -n "$SG_LIST" ]; then
          echo "  Pass $pass/4: Found $(echo "$SG_LIST" | wc -l | tr -d ' ') security groups"
          echo "$SG_LIST" | while read sg; do
            if [ -n "$sg" ]; then
              # Revoke all ingress rules (batch)
              INGRESS=$(aws ec2 describe-security-groups --group-ids "$sg" --region ${self.triggers.region} --output json 2>/dev/null | \
                jq -c '.SecurityGroups[0].IpPermissions' 2>/dev/null)
              if [ -n "$INGRESS" ] && [ "$INGRESS" != "[]" ] && [ "$INGRESS" != "null" ]; then
                aws ec2 revoke-security-group-ingress --group-id "$sg" --ip-permissions "$INGRESS" --region ${self.triggers.region} 2>/dev/null || true
              fi
              # Revoke all egress rules (batch)
              EGRESS=$(aws ec2 describe-security-groups --group-ids "$sg" --region ${self.triggers.region} --output json 2>/dev/null | \
                jq -c '.SecurityGroups[0].IpPermissionsEgress' 2>/dev/null)
              if [ -n "$EGRESS" ] && [ "$EGRESS" != "[]" ] && [ "$EGRESS" != "null" ]; then
                aws ec2 revoke-security-group-egress --group-id "$sg" --ip-permissions "$EGRESS" --region ${self.triggers.region} 2>/dev/null || true
              fi
              # Delete SG (force with retry)
              for retry in 1 2 3; do
                if aws ec2 delete-security-group --group-id "$sg" --region ${self.triggers.region} 2>/dev/null; then
                  echo "  ✓ Deleted SG: $sg"
                  break
                else
                  [ $retry -lt 3 ] && sleep 2
                fi
              done
            fi
          done
        else
          echo "  Pass $pass/4: No security groups found"
        fi
        [ $pass -lt 4 ] && sleep 8
      done
      
