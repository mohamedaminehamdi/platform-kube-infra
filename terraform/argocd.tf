##############################
# ArgoCD - GitOps Controller
##############################

module "argocd" {
  source = "./modules/argocd"

  # Cluster connection
  cluster_ready = module.eks_node_group.node_group_id
  cluster_name  = "${var.project_name}-${var.environment}"
  aws_region    = var.aws_region

  # Domain configuration
  domain_name    = local.argocd_domain
  enable_ingress = true
  cluster_issuer = "letsencrypt-prod"

  # Ensure all dependencies are ready before ArgoCD
  # Order: EKS → Ingress → Cert-Manager → ClusterIssuer → ExternalDNS → ArgoCD
  depends_on = [
    null_resource.helm_cleanup,
    null_resource.letsencrypt_cluster_issuer, # Wait for ClusterIssuer
    null_resource.nginx_ingress_controller,
    module.external_dns
  ]
}

