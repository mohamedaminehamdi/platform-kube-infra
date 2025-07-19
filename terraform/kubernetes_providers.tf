# EKS Cluster Data Sources
# These are used by resources that need cluster information AFTER the cluster is created
# The data sources have depends_on to ensure they only run after the cluster exists

data "aws_eks_cluster" "this" {
  name       = module.eks_cluster.cluster_id
  depends_on = [module.eks_cluster]
}

data "aws_eks_cluster_auth" "this" {
  name       = module.eks_cluster.cluster_id
  depends_on = [module.eks_cluster]
}

# These locals provide cluster connection info for resources that need it
locals {
  cluster_endpoint = data.aws_eks_cluster.this.endpoint
  cluster_ca_cert  = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)
  cluster_token    = data.aws_eks_cluster_auth.this.token
}
