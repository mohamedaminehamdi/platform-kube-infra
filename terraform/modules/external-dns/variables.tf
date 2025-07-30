# Variables for ExternalDNS Module

variable "enabled" {
  description = "Enable ExternalDNS deployment"
  type        = bool
  default     = true
}

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "cluster_ready" {
  description = "Dependency to ensure cluster is ready"
  type        = any
  default     = null
}

variable "domain_name" {
  description = "Primary domain name for DNS management"
  type        = string
}

variable "zone_id" {
  description = "Route 53 hosted zone ID (leave empty to auto-discover)"
  type        = string
  default     = ""
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the OIDC provider for IRSA"
  type        = string
}

variable "oidc_provider_url" {
  description = "URL of the OIDC provider for IRSA"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
