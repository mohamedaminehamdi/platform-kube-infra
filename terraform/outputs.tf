# VPC Outputs
output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "IDs of private subnets"
  value       = module.vpc.private_subnet_ids
}

output "public_subnet_ids" {
  description = "IDs of public subnets"
  value       = module.vpc.public_subnet_ids
}

# EKS Cluster Outputs
output "eks_cluster_id" {
  description = "EKS cluster ID"
  value       = module.eks_cluster.cluster_id
}

output "eks_cluster_endpoint" {
  description = "Endpoint for EKS control plane"
  value       = module.eks_cluster.cluster_endpoint
}

output "eks_cluster_certificate_authority_data" {
  description = "Base64 encoded certificate data"
  value       = module.eks_cluster.cluster_certificate_authority_data
  sensitive   = true
}

output "eks_cluster_version" {
  description = "Kubernetes version"
  value       = module.eks_cluster.cluster_version
}

# Node Group Outputs
output "node_group_id" {
  description = "EKS node group ID"
  value       = module.eks_node_group.node_group_id
}

output "node_group_status" {
  description = "Status of the EKS node group"
  value       = module.eks_node_group.node_group_status
}

# Configure kubectl command
output "configure_kubectl" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${var.project_name}-${var.environment}"
}

# Secrets Store CSI Driver Outputs
output "backend_csi_role_arn" {
  description = "IAM role ARN for the backend service account to access Secrets Manager"
  value       = aws_iam_role.backend_csi.arn
}

output "frontend_csi_role_arn" {
  description = "IAM role ARN for the frontend service account to access Secrets Manager"
  value       = aws_iam_role.frontend_csi.arn
}

output "backend_csi_role_arn_prod" {
  description = "IAM role ARN for the production backend service account"
  value       = aws_iam_role.backend_csi_prod.arn
}

output "frontend_csi_role_arn_prod" {
  description = "IAM role ARN for the production frontend service account"
  value       = aws_iam_role.frontend_csi_prod.arn
}

output "backend_csi_role_arn_staging" {
  description = "IAM role ARN for the staging backend service account"
  value       = aws_iam_role.backend_csi_staging.arn
}

output "frontend_csi_role_arn_staging" {
  description = "IAM role ARN for the staging frontend service account"
  value       = aws_iam_role.frontend_csi_staging.arn
}

# DNS Outputs
output "domain_name" {
  description = "Primary domain name"
  value       = var.domain_name
}

output "frontend_url" {
  description = "Frontend application URL"
  value       = "https://${local.frontend_domain}"
}

output "api_url" {
  description = "API endpoint URL"
  value       = "https://${local.api_domain}"
}

output "route53_zone_id" {
  description = "Route 53 hosted zone ID"
  value       = module.external_dns.route53_zone_id
}

output "external_dns_role_arn" {
  description = "IAM role ARN for ExternalDNS"
  value       = module.external_dns.external_dns_role_arn
}
