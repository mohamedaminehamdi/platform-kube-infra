# Production Environment Variables

variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
}

variable "aws_account_id" {
  description = "AWS Account ID"
  type        = string
  sensitive   = true
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
}

# DNS Variables
variable "domain_name" {
  description = "Primary domain name for the cluster"
  type        = string
  default     = "example.com"
}

variable "route53_zone_id" {
  description = "Route 53 hosted zone ID (leave empty to auto-discover)"
  type        = string
  default     = ""
}

variable "enable_external_dns" {
  description = "Enable ExternalDNS for automatic DNS management"
  type        = bool
  default     = true
}

variable "dns_subdomains" {
  description = "Subdomains configuration for services"
  type = object({
    argocd   = string
    frontend = string
    api      = string
  })
  default = {
    argocd   = "argocd"
    frontend = "app"
    api      = "api"
  }
}
