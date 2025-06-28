# EKS Infrastructure - Platform Kube

This directory contains Terraform configuration for deploying Amazon EKS (Elastic Kubernetes Service) cluster with GitOps tooling.

## 🏗️ Architecture Overview

### What's Included

- **VPC**: Custom VPC with public and private subnets across 2 availability zones
- **EKS Cluster**: Kubernetes 1.35 control plane
- **Node Group**: Managed node group with t3.medium instances (autoscaling 2-5)
- **IAM Roles**: Necessary roles and policies for cluster, nodes, and IRSA
- **Security Groups**: Configured for cluster-to-node communication
- **NAT Gateway**: Single NAT gateway for private subnet internet access
- **OIDC Provider**: For IAM Roles for Service Accounts (IRSA)
- **ArgoCD**: GitOps controller with TLS ingress
- **Cert-Manager**: Automatic SSL certificate management
- **Ingress-Nginx**: Ingress controller for external access
- **Secrets Store CSI Driver**: AWS Secrets Manager integration

## 📁 Module Structure

```bash
terraform/
├── main.tf                    # VPC, IAM, Security Groups
├── eks.tf                     # EKS cluster and node group
├── argocd.tf                  # ArgoCD module
├── cert_manager.tf            # Cert-manager installation
├── ingress.tf                 # Nginx ingress controller
├── secrets_store_csi.tf       # CSI driver and cleanup
├── kubernetes_providers.tf    # K8s and Helm providers
├── variables.tf               # Input variables
├── outputs.tf                 # Output values
├── modules/
│   ├── vpc/                   # VPC, subnets, routing
│   ├── iam-eks/               # IAM roles for EKS
│   ├── security-groups/       # Security group rules
│   ├── eks-cluster/           # EKS control plane
│   ├── eks-node-group/        # Managed node group
│   ├── argocd/                # ArgoCD Helm installation
│   └── external-dns/          # ExternalDNS for Route 53
└── envs/
    └── dev/
        ├── main.tf            # Dev environment config
        ├── dev.tfvars         # Dev variables
        └── provider.tf        # Provider configuration
```

## 🚀 Getting Started

### Prerequisites

1. **AWS CLI** installed and configured
2. **Terraform** 1.10.0 or later
3. **kubectl** installed
4. **helm** installed (v3+)
5. AWS account with appropriate permissions

### Step 1: Configure Variables

Edit `envs/dev/dev.tfvars` and update:

```hcl
aws_account_id = "YOUR_AWS_ACCOUNT_ID"
```

### Step 2: Initialize Terraform

```bash
cd terraform/envs/dev
terraform init
```

### Step 3: Plan Infrastructure

```bash
terraform plan -var-file=dev.tfvars
```

### Step 4: Apply Configuration

```bash
terraform apply -var-file=dev.tfvars
```

**Note**: This will take approximately 15-20 minutes to create the EKS cluster and all components.

### Step 5: Configure kubectl

After successful deployment, configure kubectl:

```bash
aws eks update-kubeconfig --region us-west-2 --name platform-kube-dev
```

### Step 6: Verify Cluster

```bash
# Check nodes
kubectl get nodes

# Check cluster info
kubectl cluster-info

# Check all namespaces
kubectl get ns

# Check ArgoCD
kubectl get pods -n argocd

# Check cert-manager
kubectl get pods -n cert-manager

# Check ingress
kubectl get pods -n ingress-nginx
```

## 📊 Infrastructure Details

### VPC Configuration

- **CIDR**: 10.0.0.0/16
- **Public Subnets**: 10.0.1.0/24, 10.0.2.0/24
- **Private Subnets**: 10.0.11.0/24, 10.0.12.0/24
- **Availability Zones**: us-west-2a, us-west-2b

### EKS Cluster

- **Kubernetes Version**: 1.35
- **Endpoint Access**: Public and Private
- **Node Group**: 2-5 t3.medium instances (3 desired)
- **Disk Size**: 20 GB per node

