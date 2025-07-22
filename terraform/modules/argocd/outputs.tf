# Outputs for ArgoCD Module

output "namespace" {
  description = "Namespace where ArgoCD is installed"
  value       = "argocd"
}

output "release_name" {
  description = "Helm release name for ArgoCD"
  value       = "argocd"
}

output "version" {
  description = "ArgoCD chart version installed"
  value       = "9.0.6"
}

output "status" {
  description = "ArgoCD installation status"
  value       = "deployed"
  depends_on  = [null_resource.argocd_install]
}
