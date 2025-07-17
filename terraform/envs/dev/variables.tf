# Development Environment Variables

variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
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

# Node Group Variables
variable "node_group_instance_types" {
  description = "Instance types for node group"
  type        = list(string)
  default     = ["t3.small"]
}

variable "node_group_desired_size" {
  description = "Desired number of nodes"
  type        = number
  default     = 2
}

variable "node_group_max_size" {
  description = "Maximum number of nodes"
  type        = number
  default     = 3
}

variable "node_group_min_size" {
  description = "Minimum number of nodes"
  type        = number
  default     = 1
}
