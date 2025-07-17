# Development Environment

module "stack" {
  source = "../../"

  project_name   = var.project_name
  environment    = var.environment
  aws_region     = var.aws_region
  aws_account_id = var.aws_account_id
  tags           = var.tags

  # DNS Configuration
  domain_name         = var.domain_name
  route53_zone_id     = var.route53_zone_id
  enable_external_dns = var.enable_external_dns
  dns_subdomains      = var.dns_subdomains

  # Node Group Configuration
  node_group_instance_types = var.node_group_instance_types
  node_group_desired_size   = var.node_group_desired_size
  node_group_max_size       = var.node_group_max_size
  node_group_min_size       = var.node_group_min_size

  providers = {
    aws = aws
  }
}
