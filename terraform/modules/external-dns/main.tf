# ExternalDNS Module - Automatic DNS management with Route 53

# Data source to get Route 53 hosted zone (auto-discover if zone_id not provided)
data "aws_route53_zone" "main" {
  count = var.enabled ? 1 : 0

  name         = var.zone_id == "" ? var.domain_name : null
  zone_id      = var.zone_id != "" ? var.zone_id : null
  private_zone = false
}

# IAM Policy for ExternalDNS to manage Route 53
resource "aws_iam_policy" "external_dns" {
  count = var.enabled ? 1 : 0

  name        = "${var.cluster_name}-external-dns-policy"
  description = "IAM policy for ExternalDNS to manage Route 53 records"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "route53:ChangeResourceRecordSets"
        ]
        Resource = [
          "arn:aws:route53:::hostedzone/${data.aws_route53_zone.main[0].zone_id}"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "route53:ListHostedZones",
          "route53:ListResourceRecordSets",
          "route53:ListTagsForResource"
        ]
        Resource = ["*"]
      }
    ]
  })

  tags = var.tags
}

# IAM Role for ExternalDNS with IRSA (IAM Roles for Service Accounts)
resource "aws_iam_role" "external_dns" {
  count = var.enabled ? 1 : 0

  name = "${var.cluster_name}-external-dns-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = var.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${replace(var.oidc_provider_url, "https://", "")}:sub" = "system:serviceaccount:external-dns:external-dns"
            "${replace(var.oidc_provider_url, "https://", "")}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = var.tags
}

# Attach policy to role
resource "aws_iam_role_policy_attachment" "external_dns" {
  count = var.enabled ? 1 : 0

  policy_arn = aws_iam_policy.external_dns[0].arn
  role       = aws_iam_role.external_dns[0].name
}

# ExternalDNS installation via Helm (using local-exec to avoid provider chicken-and-egg)
resource "null_resource" "external_dns_install" {
  count = var.enabled ? 1 : 0

  triggers = {
    cluster_name = var.cluster_name
    region       = var.aws_region
    version      = "1.14.5"
    domain_name  = var.domain_name
    role_arn     = aws_iam_role.external_dns[0].arn
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""

      # Configure kubectl
      aws eks update-kubeconfig --region ${var.aws_region} --name ${var.cluster_name}

      # Add Helm repo
      helm repo add external-dns https://kubernetes-sigs.github.io/external-dns
      helm repo update external-dns

      # Install ExternalDNS
      helm upgrade --install external-dns external-dns/external-dns \
        --version 1.14.5 \
        --namespace external-dns --create-namespace \
        --set provider=aws \
        --set "aws.region=${var.aws_region}" \
        --set "aws.zoneType=public" \
        --set "domainFilters[0]=${var.domain_name}" \
        --set policy=sync \
        --set "txtOwnerId=${var.cluster_name}" \
        --set serviceAccount.create=true \
        --set serviceAccount.name=external-dns \
        --set "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn=${aws_iam_role.external_dns[0].arn}" \
        --set "sources[0]=ingress" \
        --set "sources[1]=service" \
        --set registry=txt \
        --set interval=1m \
        --set logLevel=info \
        --set resources.requests.cpu=50m \
        --set resources.requests.memory=64Mi \
        --set resources.limits.cpu=100m \
        --set resources.limits.memory=128Mi \
        --wait --timeout 5m

      echo "✅ ExternalDNS installed successfully"
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_name} 2>/dev/null || exit 0
      helm uninstall external-dns -n external-dns 2>/dev/null || true
      exit 0
    EOT
  }

  depends_on = [var.cluster_ready]
}
