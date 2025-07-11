##############################
# EKS Control Plane & Workers
##############################

# EKS Cluster
module "eks_cluster" {
  source = "./modules/eks-cluster"

  cluster_name              = "${var.project_name}-${var.environment}"
  kubernetes_version        = var.kubernetes_version
  cluster_role_arn          = module.iam_eks.cluster_role_arn
  private_subnet_ids        = module.vpc.private_subnet_ids
  public_subnet_ids         = module.vpc.public_subnet_ids
  cluster_security_group_id = module.security_groups.cluster_security_group_id
  endpoint_private_access   = var.endpoint_private_access
  endpoint_public_access    = var.endpoint_public_access

  tags = var.tags

  depends_on = [module.iam_eks]
}

# Managed Node Group
module "eks_node_group" {
  source = "./modules/eks-node-group"

  cluster_name    = module.eks_cluster.cluster_id
  node_group_name = "general"
  node_role_arn   = module.iam_eks.node_group_role_arn
  subnet_ids      = module.vpc.private_subnet_ids

  instance_types = var.node_group_instance_types
  capacity_type  = var.node_group_capacity_type
  disk_size      = var.node_group_disk_size

  desired_size = var.node_group_desired_size
  max_size     = var.node_group_max_size
  min_size     = var.node_group_min_size

  labels = {
    role = "general"
  }

  tags = var.tags

  depends_on = [module.eks_cluster]
}

