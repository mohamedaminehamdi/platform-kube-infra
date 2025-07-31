output "cluster_role_arn" {
  description = "ARN of EKS cluster IAM role"
  value       = aws_iam_role.cluster.arn
}

output "cluster_role_name" {
  description = "Name of EKS cluster IAM role"
  value       = aws_iam_role.cluster.name
}

output "node_group_role_arn" {
  description = "ARN of EKS node group IAM role"
  value       = aws_iam_role.node_group.arn
}

output "node_group_role_name" {
  description = "Name of EKS node group IAM role"
  value       = aws_iam_role.node_group.name
}

