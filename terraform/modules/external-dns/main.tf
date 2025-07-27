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

