terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  # Remote Backend with S3 Native Locking (Modern)
  backend "s3" {
    bucket       = "platform-kube-terraform-state"
    key          = "env/prod/terraform.tfstate"
    region       = "us-west-2"
    encrypt      = true
    use_lockfile = true # S3 native locking (recommended)

    # Legacy DynamoDB locking (deprecated - will be removed)
    # dynamodb_table = "platform-kube-terraform-locks"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.tags
  }
}
