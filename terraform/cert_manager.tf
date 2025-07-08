##############################
# Cert-Manager - Automatic TLS Certificate Management
##############################

# IAM Policy for cert-manager to manage Route 53 DNS records (DNS-01 challenge)
resource "aws_iam_policy" "cert_manager_route53" {
  count = var.enable_external_dns ? 1 : 0

  name        = "${var.project_name}-${var.environment}-cert-manager-route53"
  description = "IAM policy for cert-manager to manage Route 53 records for DNS-01 challenge"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["route53:GetChange"]
        Resource = "arn:aws:route53:::change/*"
      },
      {
        Effect = "Allow"
        Action = [
          "route53:ChangeResourceRecordSets",
          "route53:ListResourceRecordSets"
        ]
        Resource = "arn:aws:route53:::hostedzone/*"
      },
      {
        Effect   = "Allow"
        Action   = ["route53:ListHostedZonesByName", "route53:ListHostedZones"]
        Resource = "*"
      }
    ]
  })

  tags = var.tags
}

# IAM Role for cert-manager with IRSA (IAM Roles for Service Accounts)
resource "aws_iam_role" "cert_manager" {
  count = var.enable_external_dns ? 1 : 0

  name = "${var.project_name}-${var.environment}-cert-manager-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.eks.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${replace(module.eks_cluster.cluster_oidc_issuer, "https://", "")}:sub" = "system:serviceaccount:cert-manager:cert-manager"
            "${replace(module.eks_cluster.cluster_oidc_issuer, "https://", "")}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = var.tags
}

