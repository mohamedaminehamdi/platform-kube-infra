# Variables for ArgoCD Module

variable "cluster_ready" {
  description = "Dependency to ensure cluster is ready before ArgoCD installation"
  type        = any
  default     = null
}

variable "cluster_name" {
  description = "Name of the EKS cluster (used for aws eks update-kubeconfig)"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "domain_name" {
  description = "Domain name for ArgoCD ingress"
  type        = string
  default     = "argocd.example.com"
}

variable "enable_ingress" {
  description = "Enable ingress for ArgoCD"
  type        = bool
  default     = true
}

variable "cluster_issuer" {
  description = "Cert-manager cluster issuer name"
  type        = string
  default     = "letsencrypt-prod"
}