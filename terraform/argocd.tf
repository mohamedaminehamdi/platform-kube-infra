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

# Wait for ArgoCD certificate to be issued
resource "null_resource" "argocd_certificate_wait" {
  triggers = {
    argocd_release = module.argocd.release_name
    domain         = local.argocd_domain
  }

  depends_on = [module.argocd]

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""
      
      echo "Waiting for ArgoCD certificate to be issued..."
      echo "Domain: ${local.argocd_domain}"
      
      # Wait for certificate to be ready (max 5 minutes)
      for i in $(seq 1 30); do
        CERT_STATUS=$(kubectl get certificate -n argocd -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].status}' 2>/dev/null || echo "False")
        if [ "$CERT_STATUS" = "True" ]; then
          echo "✅ ArgoCD TLS certificate is ready!"
          kubectl get certificate -n argocd
          exit 0
        fi
        echo "  Waiting for certificate... ($i/30)"
        sleep 10
      done
      
      echo "⚠️  Certificate not ready after 5 minutes, but ArgoCD is accessible"
      kubectl get certificate -n argocd || true
      exit 0
    EOT
  }
}

# Outputs
output "argocd_url" {
  description = "ArgoCD UI URL"
  value       = "https://${local.argocd_domain}"
  depends_on  = [null_resource.argocd_certificate_wait]
}

output "argocd_password_command" {
  description = "Command to get ArgoCD admin password"
  value       = "kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d && echo"
}

output "argocd_namespace" {
  description = "ArgoCD namespace"
  value       = module.argocd.namespace
}