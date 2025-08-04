output "cluster_security_group_id" {
  description = "ID of cluster security group"
  value       = aws_security_group.cluster.id
}

output "node_security_group_id" {
  description = "ID of node security group"
  value       = aws_security_group.node.id
}

