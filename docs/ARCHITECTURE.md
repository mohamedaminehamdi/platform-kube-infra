# AI Platform - Complete Architecture Overview

## Executive Summary

The AI Platform is a production-grade Kubernetes infrastructure deployed on AWS EKS, following GitOps principles with ArgoCD. The architecture spans two interconnected repositories that separate infrastructure provisioning from application configuration.

---

## Repository Structure

```bash
┌─────────────────────────────────────────────────────────────────────────────┐
│                        AI PLATFORM                                          │
├─────────────────────────────────┬───────────────────────────────────────────┤
│      platform-kube-infra        │          platform-k8s-config              │
│     (Infrastructure Layer)      │         (Application Layer)               │
├─────────────────────────────────┼───────────────────────────────────────────┤
│  • Terraform IaC                │  • Kubernetes Manifests (Kustomize)       │
│  • AWS Resources (EKS, VPC)     │  • Deployment Configurations              │
│  • Helm Charts Installation     │  • Service Definitions                    │
│  • IAM Roles & Policies         │  • Ingress Rules                          │
│  • DNS & Certificate Setup      │  • SecretProviderClass Resources          │
└─────────────────────────────────┴───────────────────────────────────────────┘
```

---

## High-Level Architecture Diagram

```bash
                                    ┌─────────────────────────────────────┐
                                    │           INTERNET                  │
                                    └──────────────┬──────────────────────┘
                                                   │
                                    ┌──────────────▼──────────────────────┐
                                    │      AWS Route 53 (example.com)     │
                                    │  • app.example.com                  │
                                    │  • api.example.com                  │
                                    │  • staging-app.example.com          │
                                    │  • staging-api.example.com          │
                                    │  • argocd.example.com               │
                                    └──────────────┬──────────────────────┘
                                                   │ (ExternalDNS auto-manages)
                                    ┌──────────────▼──────────────────────┐
                                    │     AWS Network Load Balancer       │
                                    │     (Created by Ingress-Nginx)      │
                                    └──────────────┬──────────────────────┘
                                                   │
┌──────────────────────────────────────────────────▼──────────────────────────────────────────────────┐
│                                        AWS VPC (10.0.0.0/16)                                        │
│  ┌────────────────────────────────────────────────────────────────────────────────────────────────┐ │
│  │                                    EKS Cluster (K8s 1.35)                                      │ │
│  │  ┌──────────────────────────────────────────────────────────────────────────────────────────┐  │ │
│  │  │                              SYSTEM NAMESPACES                                           │  │ │
│  │  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────────┐  │  │ │
│  │  │  │  ingress-nginx  │  │  cert-manager   │  │  external-dns   │  │    kube-system      │  │  │ │
│  │  │  │  ─────────────  │  │  ─────────────  │  │  ─────────────  │  │  ────────────────   │  │  │ │
│  │  │  │ Nginx Ingress   │  │ TLS Certs via   │  │ Route 53 DNS    │  │ CSI Secrets Store   │  │  │ │
│  │  │  │ Controller      │  │ Let's Encrypt   │  │ Auto-Management │  │ Driver + AWS        │  │  │ │
│  │  │  └─────────────────┘  └─────────────────┘  └─────────────────┘  │ Provider            │  │  │ │
│  │  │                                                                 └─────────────────────┘  │  │ │
│  │  └──────────────────────────────────────────────────────────────────────────────────────────┘  │ │
│  │                                                                                                │ │
│  │  ┌──────────────────────────────────────────────────────────────────────────────────────────┐  │ │
│  │  │                               ARGOCD NAMESPACE                                           │  │ │
│  │  │  ┌────────────────────────────────────────────────────────────────────────────────────┐  │  │ │
│  │  │  │                        ArgoCD (GitOps Controller)                                  │  │  │ │
│  │  │  │   • Watches: github.com/1devspace/platform-k8s-config                              │  │  │ │
│  │  │  │   • Syncs: clusters/staging → platform-staging namespace                           │  │  │ │
│  │  │  │   • Syncs: clusters/prod → platform-prod namespace                                 │  │  │ │
│  │  │  │   • URL: https://argocd.example.com                                                │  │  │ │
│  │  │  └────────────────────────────────────────────────────────────────────────────────────┘  │  │ │
│  │  └──────────────────────────────────────────────────────────────────────────────────────────┘  │ │
│  │                                                                                                │ │
│  │  ┌─────────────────────────────────────┐  ┌─────────────────────────────────────────────────┐  │ │
│  │  │    platform-staging                 │  │           platform-prod                         │  │ │
│  │  │  ┌───────────────────────────────┐  │  │  ┌───────────────────────────────────────────┐  │  │ │
│  │  │  │  Frontend (Next.js)           │  │  │  │  Frontend (Next.js)                       │  │  │ │
│  │  │  │  • staging-app.example.com    │  │  │  │  • app.example.com                        │  │  │ │
│  │  │  │  • 64Mi-128Mi RAM             │  │  │  │  • 256Mi-512Mi RAM                        │  │  │ │
│  │  │  │  • staging-latest tag         │  │  │  │  • prod-latest tag                        │  │  │ │
│  │  │  └───────────────────────────────┘  │  │  └───────────────────────────────────────────┘  │  │ │
│  │  │  ┌───────────────────────────────┐  │  │  ┌───────────────────────────────────────────┐  │  │ │
│  │  │  │  Backend (Node.js)            │  │  │  │  Backend (Node.js)                        │  │  │ │
│  │  │  │  • staging-api.example.com    │  │  │  │  • api.example.com                        │  │  │ │
│  │  │  │  • 128Mi-256Mi RAM            │  │  │  │  • 512Mi-1Gi RAM                          │  │  │ │
│  │  │  │  • staging-latest tag         │  │  │  │  • prod-latest tag                        │  │  │ │
│  │  │  └───────────────────────────────┘  │  │  └───────────────────────────────────────────┘  │  │ │
│  │  └─────────────────────────────────────┘  └─────────────────────────────────────────────────┘  │ │
│  │                                                                                                │ │
│  │  ┌──────────────────────────────────────────────────────────────────────────────────────────┐  │ │
│  │  │                              MANAGED NODE GROUP                                          │  │ │
│  │  │                        • Instance Type: t3.small (configurable)                          │  │ │
│  │  │                        • Capacity: 2-5 nodes (auto-scaling)                              │  │ │
│  │  │                        • Private Subnets Only                                            │  │ │
│  │  └──────────────────────────────────────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────────────────────────────────────┘ │
│                                                                                                     │
│  ┌────────────────────────────┐              ┌────────────────────────────┐                         │
│  │   Public Subnets           │              │   Private Subnets          │                         │
│  │   10.0.1.0/24 (us-west-2a) │              │   10.0.11.0/24 (us-west-2a)│                         │
│  │   10.0.2.0/24 (us-west-2b) │              │   10.0.12.0/24 (us-west-2b)│                         │
│  │   (NAT Gateway, LB)        │              │   (EKS Nodes)              │                         │
│  └────────────────────────────┘              └────────────────────────────┘                         │
└─────────────────────────────────────────────────────────────────────────────────────────────────────┘

                                    ┌─────────────────────────────────────┐
                                    │        AWS SERVICES                 │
                                    │  ┌─────────────────────────────────┐│
                                    │  │  AWS Secrets Manager            ││
                                    │  │  • platform-staging-backend     ││
                                    │  │  • platform-staging-frontend    ││
                                    │  │  • platform/prod/backend        ││
                                    │  │  • platform/prod/frontend       ││
                                    │  └─────────────────────────────────┘│
                                    │  ┌─────────────────────────────────┐│
                                    │  │  AWS ECR                        ││
                                    │  │  • platform-backend             ││
                                    │  │  • platform-frontend            ││
                                    │  └─────────────────────────────────┘│
                                    │  ┌─────────────────────────────────┐│
                                    │  │  S3 (Terraform State)           ││
                                    │  │  • Native State Locking         ││
                                    │  └─────────────────────────────────┘│
                                    └─────────────────────────────────────┘
```

---

## Repository Interconnection

```bash
┌─────────────────────────────────────────────────────────────────────────────────────────┐
│                              GitOps Workflow                                            │
└─────────────────────────────────────────────────────────────────────────────────────────┘

  ┌──────────────────────┐                              ┌──────────────────────┐
  │  platform-kube-infra │                              │  platform-k8s-config │
  │  (Terraform)         │                              │  (Kustomize)         │
  └──────────┬───────────┘                              └──────────┬───────────┘
             │                                                     │
             │ 1. Creates EKS Cluster                              │
             │ 2. Installs ArgoCD                                  │
             │ 3. Creates IAM Roles (IRSA)                         │
             │ 4. Installs CSI Driver                              │
             │ 5. Sets up DNS & Certs                              │
             ▼                                                     │
  ┌──────────────────────┐                                         │
  │   AWS Infrastructure │                                         │
  │   • EKS Cluster      │                                         │
  │   • VPC/Networking   │                                         │
  │   • IAM Roles        │──────────────┐                          │
  └──────────────────────┘              │                          │
                                        │                          │
                                        ▼                          │
                          ┌─────────────────────────┐              │
                          │  ArgoCD (in EKS)        │◄─────────────┘
                          │                         │   Watches & Syncs
                          │  Watches GitHub repo:   │   K8s manifests
                          │  platform-k8s-config    │
                          └───────────┬─────────────┘
                                      │
                                      │ Deploys manifests
                                      ▼
                          ┌─────────────────────────┐
                          │  Application Workloads  │
                          │  • Frontend Pods        │
                          │  • Backend Pods         │
                          │  • Ingress Rules        │
                          │  • SecretProviderClass  │
                          └─────────────────────────┘
```

---

## Component Details

### 1. Infrastructure Layer (platform-kube-infra)

#### Terraform Modules

| Module | Purpose | Key Resources |
|--------|---------|---------------|

| `vpc` | Network infrastructure | VPC, Subnets, NAT Gateway, Internet Gateway, Route Tables |
| `iam-eks` | IAM for EKS | Cluster Role, Node Role, OIDC Provider |
| `security-groups` | Network security | Cluster SG, Node SG |
| `eks-cluster` | EKS control plane | EKS Cluster (K8s 1.35) |
| `eks-node-group` | Worker nodes | Managed Node Group (t3.small) |
| `argocd` | GitOps controller | ArgoCD Helm Release |
| `external-dns` | DNS automation | ExternalDNS for Route 53 |

#### Terraform Files

| File | Purpose |
|------|---------|

| `main.tf` | VPC, IAM, Security Groups modules |
| `eks.tf` | EKS Cluster and Node Group |
| `argocd.tf` | ArgoCD installation with TLS |
| `cert_manager.tf` | Cert-manager + Let's Encrypt ClusterIssuers |
| `ingress.tf` | Nginx Ingress Controller |
| `external_dns.tf` | ExternalDNS module |
| `secrets_store_csi.tf` | CSI Driver + IRSA roles for secrets |
| `kubernetes_providers.tf` | K8s/Helm provider data sources |

#### IAM Roles Created (IRSA)

| Role | Service Account | Namespace | Purpose |
|------|-----------------|-----------|---------|

| `*-backend-csi-role` | `platform-backend-sa` | staging/prod | Access backend secrets |
| `*-frontend-csi-role` | `platform-frontend-sa` | staging/prod | Access frontend secrets |
| `*-cert-manager-role` | `cert-manager` | cert-manager | Route 53 for DNS-01 |
| `*-external-dns-role` | `external-dns` | external-dns | Route 53 record management |

### 2. Application Layer (platform-k8s-config)

#### Directory Structure

```bash
platform-k8s-config/
├── apps/
│   ├── backend/
│   │   ├── base/                    # Deployment, Service, Ingress
│   │   └── overlays/
│   │       ├── staging/             # Staging patches
│   │       └── prod/                # Production patches
│   └── frontend/
│       ├── base/
│       └── overlays/
│           ├── staging/
│           └── prod/
├── infrastructure/
│   ├── base/                        # Namespaces, NetworkPolicy
│   ├── cert-manager/                # TLS configuration docs
│   └── overlays/
│       ├── staging/
│       └── prod/
├── clusters/
│   ├── staging/kustomization.yaml   # ArgoCD entry point (staging)
│   └── prod/kustomization.yaml      # ArgoCD entry point (prod)
└── security/
    └── pod-security.yaml            # PodSecurity, LimitRange
```

#### Kubernetes Resources per Environment

| Resource Type | Staging | Production |
|---------------|---------|------------|

| Namespace | `platform-staging` | `platform-prod` |
| Frontend Deployment | 1 replica, 64-128Mi | 1 replica, 256-512Mi |
| Backend Deployment | 1 replica, 128-256Mi | 1 replica, 512Mi-1Gi |
| Ingress (Frontend) | `staging-app.example.com` | `app.example.com` |
| Ingress (Backend) | `staging-api.example.com` | `api.example.com` |
| ServiceAccount | IRSA-annotated | IRSA-annotated |
| SecretProviderClass | `platform-staging-*` | `platform/prod/*` |
| NetworkPolicy | Namespace isolation | Namespace isolation |

---

## Data Flow

### Request Flow (User → Application)

```bash
1. User requests https://app.example.com
                    │
2. DNS Resolution   ▼
   Route 53 → A Record → NLB IP
                    │
3. Load Balancer    ▼
   NLB → Ingress Controller (ingress-nginx)
                    │
4. TLS Termination  ▼
   Nginx uses cert from cert-manager (Let's Encrypt)
                    │
5. Ingress Routing  ▼
   Match host: app.example.com → frontend service
                    │
6. Service          ▼
   ClusterIP → Pod endpoint
                    │
7. Pod              ▼
   Frontend container responds
```

### Secrets Flow (AWS → Pod)

```bash
1. Pod starts with ServiceAccount
                    │
2. IRSA             ▼
   ServiceAccount assumes IAM Role via OIDC
                    │
3. CSI Driver       ▼
   Secrets Store CSI Driver mounts volume
                    │
4. AWS Provider     ▼
   Fetches secrets from AWS Secrets Manager
                    │
5. Volume Mount     ▼
   Secrets available at /mnt/secrets-store
                    │
6. K8s Secret       ▼
   CSI syncs to Kubernetes Secret
                    │
7. envFrom          ▼
   Pod loads env vars from K8s Secret
```

### GitOps Flow (Code → Deployment)

```bash
1. Developer pushes to platform-k8s-config
                    │
2. ArgoCD detects   ▼
   Webhook or polling detects new commit
                    │
3. Diff calculated  ▼
   ArgoCD compares desired vs live state
                    │
4. Sync             ▼
   kubectl apply -k clusters/[env]/
                    │
5. Deployment       ▼
   Kubernetes rolls out new pods
                    │
6. Health checks    ▼
   Probes verify pod health
```

---

## Security Architecture

### Network Security

```bash
┌─────────────────────────────────────────────────────────────────┐
│                         VPC Security                            │
├─────────────────────────────────────────────────────────────────┤
│  • Private subnets for workloads (no direct internet access)    │
│  • NAT Gateway for outbound traffic                             │
│  • Security Groups for cluster/node isolation                   │
│  • NetworkPolicies for pod-to-pod traffic control               │
└─────────────────────────────────────────────────────────────────┘
```

### Identity & Access

```bash
┌─────────────────────────────────────────────────────────────────┐
│                      IAM Security (IRSA)                        │
├─────────────────────────────────────────────────────────────────┤
│  • OIDC Provider links K8s ServiceAccounts to IAM Roles         │
│  • Least-privilege policies for each service                    │
│  • No AWS credentials stored in pods                            │
│  • Automatic credential rotation                                │
└─────────────────────────────────────────────────────────────────┘
```

### Secrets Management

```bash
┌─────────────────────────────────────────────────────────────────┐
│                    Secrets Security                             │
├─────────────────────────────────────────────────────────────────┤
│  • Secrets stored in AWS Secrets Manager (encrypted at rest)    │
│  • CSI Driver mounts secrets as volumes (not in etcd)           │
│  • Synced to K8s Secrets for envFrom compatibility              │
│  • No secrets in Git repositories                               │
└─────────────────────────────────────────────────────────────────┘
```

### Pod Security

```bash
┌─────────────────────────────────────────────────────────────────┐
│                      Pod Security                               │
├─────────────────────────────────────────────────────────────────┤
│  • runAsNonRoot: true                                           │
│  • runAsUser: 1000                                              │
│  • readOnlyRootFilesystem: true (prod)                          │
│  • allowPrivilegeEscalation: false                              │
│  • capabilities.drop: ALL                                       │
└─────────────────────────────────────────────────────────────────┘
```

---

## Domain & Certificate Configuration

| Service | Domain | TLS Secret | ClusterIssuer |
|---------|--------|------------|---------------|

| Frontend (Prod) | `app.example.com` | `app-tls` | `letsencrypt-prod` |
| Backend (Prod) | `api.example.com` | `api-tls` | `letsencrypt-prod` |
| Frontend (Staging) | `staging-app.example.com` | `staging-app-tls` | `letsencrypt-prod` |
| Backend (Staging) | `staging-api.example.com` | `staging-api-tls` | `letsencrypt-prod` |
| ArgoCD | `argocd.example.com` | `argocd-tls` | `letsencrypt-prod` |

---

## ECR Image Configuration

| Repository | URL | Tags |
|------------|-----|------|

| Backend | `123456789012.dkr.ecr.us-west-2.amazonaws.com/platform-backend` | `staging-latest`, `prod-latest` |
| Frontend | `123456789012.dkr.ecr.us-west-2.amazonaws.com/platform-frontend` | `staging-latest`, `prod-latest` |

---

## AWS Secrets Manager Structure

| Secret Name | Environment | Keys |
|-------------|-------------|------|

| `platform-staging-backend` | Staging | `MONGODB_URI`, `CLERK_SECRET_KEY`, `DIFY_API_KEY`, etc. |
| `platform-staging-frontend` | Staging | `NEXT_PUBLIC_API_URL`, `CLERK_SECRET_KEY`, etc. |
| `platform/prod/backend` | Production | Same structure as staging |
| `platform/prod/frontend` | Production | Same structure as staging |

---

## Deployment Commands

### Infrastructure (Terraform)

```bash
# Initialize and deploy
cd platform-kube-infra/terraform/envs/dev
terraform init
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars

# Configure kubectl
aws eks update-kubeconfig --region us-west-2 --name platform-kube-dev
```

### Applications (ArgoCD)

```bash
# Access ArgoCD
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d

# Manual deployment (alternative)
kubectl apply -k clusters/staging/
kubectl apply -k clusters/prod/
```

---

## Monitoring Points

| Component | Check Command |
|-----------|---------------|

| Nodes | `kubectl get nodes` |
| Pods | `kubectl get pods -A` |
| Ingress | `kubectl get ingress -A` |
| Certificates | `kubectl get certificate -A` |
| Secrets | `kubectl get secrets -n platform-prod` |
| ArgoCD Apps | `kubectl get applications -n argocd` |
| ExternalDNS | `kubectl logs -n external-dns -l app.kubernetes.io/name=external-dns` |

---

## Cost Considerations

| Resource | Type | Estimated Cost |
|----------|------|----------------|

| EKS Cluster | Control Plane | ~$73/month |
| EC2 Nodes | t3.small x 2-5 | ~$30-75/month |
| NAT Gateway | Per AZ | ~$32/month |
| Load Balancer | NLB | ~$16/month |
| Route 53 | Hosted Zone | ~$0.50/month |
| Secrets Manager | Per secret | ~$0.40/month |

**Estimated Total: ~$150-200/month** (development configuration)

---

## Summary

The AI Platform architecture provides:

1. **Separation of Concerns**: Infrastructure (Terraform) vs Application (Kustomize)
2. **GitOps Workflow**: ArgoCD ensures declarative, version-controlled deployments
3. **Security-First Design**: IRSA, CSI secrets, pod security contexts
4. **Automatic Certificate Management**: Let's Encrypt via cert-manager
5. **Automatic DNS Management**: ExternalDNS syncs Route 53
6. **Environment Isolation**: Separate namespaces with NetworkPolicies
7. **Scalability**: Managed node groups with auto-scaling capability
