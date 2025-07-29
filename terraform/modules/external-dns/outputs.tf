# Outputs for ExternalDNS Module

output "external_dns_role_arn" {
  description = "ARN of the IAM role for ExternalDNS"
  value       = var.enabled ? aws_iam_role.external_dns[0].arn : null
}

output "route53_zone_id" {
  description = "Route 53 hosted zone ID"
  value       = var.enabled ? data.aws_route53_zone.main[0].zone_id : null
}

output "route53_zone_name" {
  description = "Route 53 hosted zone name"
  value       = var.enabled ? data.aws_route53_zone.main[0].name : null
}

output "domain_name" {
  description = "Domain name configured for DNS"
  value       = var.domain_name
}
