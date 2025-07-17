##############################
# ExternalDNS - Automatic DNS Management
##############################

# Deploy ExternalDNS for automatic Route 53 record management
module "external_dns" {
  source = "./modules/external-dns"

  enabled      = var.enable_external_dns
  cluster_name = "${var.project_name}-${var.environment}"
  domain_name  = var.domain_name
  zone_id      = var.route53_zone_id
  aws_region   = var.aws_region

  # OIDC provider for IRSA
  oidc_provider_arn = aws_iam_openid_connect_provider.eks.arn
  oidc_provider_url = module.eks_cluster.cluster_oidc_issuer

  # Cluster dependency
  cluster_ready = module.eks_node_group.node_group_id

  tags = var.tags

  depends_on = [
    module.eks_cluster,
    module.eks_node_group,
    aws_iam_openid_connect_provider.eks
  ]
}

# Local values for DNS configuration
locals {
  # Full domain names for services
  argocd_domain   = "${var.dns_subdomains.argocd}.${var.domain_name}"
  frontend_domain = "${var.dns_subdomains.frontend}.${var.domain_name}"
  api_domain      = "${var.dns_subdomains.api}.${var.domain_name}"

  # Domain configuration for other modules
  dns_config = {
    domain_name     = var.domain_name
    argocd_domain   = local.argocd_domain
    frontend_domain = local.frontend_domain
    api_domain      = local.api_domain
  }
}
