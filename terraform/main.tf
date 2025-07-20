# Main Infrastructure Configuration

# VPC Module
module "vpc" {
  source               = "./modules/vpc"
  cluster_name         = "${var.project_name}-${var.environment}"
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  aws_region           = var.aws_region

  tags = var.tags
}

# IAM Roles for EKS
module "iam_eks" {
  source = "./modules/iam-eks"

  cluster_name = "${var.project_name}-${var.environment}"

  tags = var.tags
}

# Security Groups
module "security_groups" {
  source = "./modules/security-groups"

  cluster_name = "${var.project_name}-${var.environment}"
  vpc_id       = module.vpc.vpc_id

  tags = var.tags
}
