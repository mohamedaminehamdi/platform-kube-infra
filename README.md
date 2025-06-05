# Platform Kubernetes Infrastructure

Terraform infrastructure for Amazon EKS with GitOps via ArgoCD, automatic TLS certificates, and AWS Secrets Manager integration.

## 🚀 Features

- ✅ **EKS Cluster**: Kubernetes 1.35 with managed node groups
- ✅ **GitOps**: ArgoCD with TLS ingress
- ✅ **Automatic DNS**: ExternalDNS manages Route 53 records automatically
- ✅ **Secrets Management**: AWS Secrets Store CSI Driver with IRSA
- ✅ **TLS Certificates**: Cert-manager with Let's Encrypt (HTTP-01 challenge)
- ✅ **Ingress**: Nginx ingress controller
- ✅ **Remote Backend**: S3 with native locking
- ✅ **CI/CD Ready**: GitHub Actions workflows included
- ✅ **Multi-Environment**: Separate staging/prod configurations
- ✅ **Configurable Domain**: Domain name is a Terraform variable

## 📁 Structure

```bash
platform-kube-infra/
├── .github/workflows/           # GitHub Actions CI/CD
│   ├── terraform-plan.yml       # Runs on PRs
│   ├── terraform-apply.yml      # Runs on merge
│   └── terraform-destroy.yml    # Manual only
│
├── terraform/
│   ├── main.tf                  # VPC, IAM, Security Groups
│   ├── eks.tf                   # EKS cluster and node group
│   ├── argocd.tf                # ArgoCD module
│   ├── cert_manager.tf          # Cert-manager installation
│   ├── ingress.tf               # Nginx ingress controller
│   ├── secrets_store_csi.tf     # CSI driver and cleanup
│   ├── kubernetes_providers.tf  # K8s and Helm providers
│   ├── variables.tf             # Input variables
│   ├── outputs.tf               # Output values
│   │
│   ├── modules/                 # Reusable modules
│   │   ├── vpc/                 # VPC, subnets, routing
│   │   ├── iam-eks/             # IAM roles for EKS
│   │   ├── security-groups/     # Security group rules
│   │   ├── eks-cluster/         # EKS control plane
│   │   ├── eks-node-group/      # Managed node group
│   │   ├── argocd/              # ArgoCD Helm installation
│   │   └── external-dns/        # ExternalDNS for Route 53
│   │
│   ├── bootstrap/               # Backend setup (run once)
│   │   └── main.tf              # Creates S3 bucket
│   │
│   └── envs/                    # Environments
│       └── dev/
│           ├── main.tf          # Dev environment config
│           ├── dev.tfvars       # Dev variables (gitignored)
│           └── dev.tfvars.example
│
└── docs/                        # Documentation
    ├── INFRASTRUCTURE-OVERVIEW.md # Complete architecture overview
    ├── DEPLOYMENT-GUIDE.md      # Step-by-step deployment
    ├── DNS-CONFIGURATION.md     # ExternalDNS and Route 53 setup
    ├── ARGOCD-SETUP.md          # ArgoCD configuration
    ├── EKS-INFRASTRUCTURE.md    # Infrastructure details
    └── CSI-DRIVER-TESTING.md    # CSI driver testing notes
```

## 🚀 Quick Start

### Prerequisites

```bash
# Verify tools
terraform --version    # >= 1.0
aws --version         # AWS CLI v2
kubectl version       # Latest
helm version          # v3+

# Verify AWS credentials
aws sts get-caller-identity
```

### Deploy Infrastructure

```bash
# 1. Configure variables
cd terraform/envs/dev
cp dev.tfvars.example dev.tfvars
# Edit dev.tfvars with your AWS account ID

# 2. Initialize and deploy
terraform init
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars

# 3. Configure kubectl
aws eks update-kubeconfig --region us-west-2 --name platform-kube-dev
```

### Access ArgoCD

```bash
# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d && echo

# Access: https://argocd.example.com
```

## 🌐 Domains

**Default Domain:** `example.com` (configurable via Terraform)

| Service | URL |
|---------|-----|
| Frontend | https://app.example.com |
| Backend API | https://api.example.com |
| Staging Frontend | https://staging-app.example.com |
| Staging API | https://staging-api.example.com |
| ArgoCD | https://argocd.example.com |

DNS records are **automatically managed** by ExternalDNS. See [DNS Configuration](docs/DNS-CONFIGURATION.md) for details.

## 📖 Documentation

- **[Infrastructure Overview](docs/INFRASTRUCTURE-OVERVIEW.md)** - Complete architecture and how everything works
- **[Deployment Guide](docs/DEPLOYMENT-GUIDE.md)** - Step-by-step deployment instructions
- **[DNS Configuration](docs/DNS-CONFIGURATION.md)** - ExternalDNS and Route 53 setup
- **[ArgoCD Setup](docs/ARGOCD-SETUP.md)** - ArgoCD configuration and usage
- **[EKS Infrastructure](docs/EKS-INFRASTRUCTURE.md)** - Infrastructure details and operations
- **[CSI Driver Testing](docs/CSI-DRIVER-TESTING.md)** - Secrets Store CSI driver notes

## 🔧 Common Commands

```bash
# View cluster nodes
kubectl get nodes

# View all ArgoCD applications
kubectl get applications -n argocd

# Check certificates
kubectl get certificate --all-namespaces

# View pod logs
kubectl logs -f deployment/platform-backend -n platform-prod

# Restart deployment
kubectl rollout restart deployment/platform-backend -n platform-prod
```

## 🧹 Cleanup

```bash
cd terraform/envs/dev

# Destroy all resources
terraform destroy -var-file=dev.tfvars

# If cluster is unreachable, skip refresh
terraform destroy -refresh=false -var-file=dev.tfvars
```

## 🔐 Security

- ✅ IRSA (IAM Roles for Service Accounts)
- ✅ Secrets in AWS Secrets Manager (not in Git)
- ✅ TLS certificates via Let's Encrypt
- ✅ Private subnets for workloads
- ✅ Security groups for network isolation

## 📝 CI/CD with GitHub Actions

1. **terraform-plan.yml** - Runs on Pull Requests
2. **terraform-apply.yml** - Manual trigger with approval
3. **terraform-destroy.yml** - Manual only with confirmation

### Required GitHub Secrets

| Secret | Description |
|--------|-------------|
| `AWS_ACCESS_KEY_ID` | IAM user access key |
| `AWS_SECRET_ACCESS_KEY` | IAM user secret key |
| `AWS_ACCOUNT_ID` | AWS account ID |

---

**Ready to deploy!** Follow the [Deployment Guide](docs/DEPLOYMENT-GUIDE.md) to get started. 🚀
