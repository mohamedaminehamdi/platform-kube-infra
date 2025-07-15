# Production Environment
# Currently empty - no infrastructure deployed
# Uncomment the module below when ready to deploy production

# module "stack" {
#   source = "../../"
#
#   project_name   = var.project_name
#   environment    = var.environment
#   aws_region     = var.aws_region
#   aws_account_id = var.aws_account_id
#   tags           = var.tags
#
#   # DNS Configuration
#   domain_name         = var.domain_name
#   route53_zone_id     = var.route53_zone_id
#   enable_external_dns = var.enable_external_dns
#   dns_subdomains      = var.dns_subdomains
# }
