# 🏗️ Infrastructure Overview - Complete Deployment Guide

This document explains how the entire infrastructure works and what happens when you run `terraform apply`.

## 📋 Table of Contents

1. [Quick Start](#-quick-start)
2. [Architecture Overview](#-architecture-overview)
3. [Component Dependencies](#-component-dependencies)
4. [What Gets Deployed](#-what-gets-deployed)
5. [DNS Configuration](#-dns-configuration)
6. [TLS Certificates](#-tls-certificates)
7. [Post-Deployment](#-post-deployment)
8. [Troubleshooting](#-troubleshooting)

---

## 🚀 Quick Start

```bash
# 1. Navigate to environment
cd terraform/envs/dev

# 2. Configure your AWS account ID
cp dev.tfvars.example dev.tfvars
# Edit dev.tfvars and set aws_account_id

# 3. Deploy everything (15-20 minutes)
terraform init
terraform apply -var-file=dev.tfvars

# 4. Get ArgoCD password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d && echo
```

After `terraform apply` completes, everything is ready:

- ✅ EKS cluster running
- ✅ ArgoCD accessible with valid TLS certificate
- ✅ DNS records created automatically
- ✅ Ready for GitOps deployments

---

## 🏛️ Architecture Overview

```bash
┌─────────────────────────────────────────────────────────────────────────┐
│                              AWS Cloud                                  │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │                          VPC (10.0.0.0/16)                        │  │
│  │  ┌────────────────────┐       ┌─────────────────────┐             │  │
│  │  │   Public Subnets   │       │   Private Subnets   │             │  │
│  │  │   10.0.1.0/24      │       │   10.0.11.0/24      │             │  │
│  │  │   10.0.2.0/24      │       │   10.0.12.0/24      │             │  │
│  │  │                    │       │                     │             │  │
│  │  │  ┌─────────────┐   │       │  ┌─────────────┐    │             │  │
│  │  │  │ NAT Gateway │   │       │  │ EKS Nodes   │    │             │  │
│  │  │  └─────────────┘   │       │  │ (t3.medium)  │    │             │  │
│  │  │                    │       │  └─────────────┘    │             │  │
│  │  │  ┌─────────────┐   │       │                     │             │  │
│  │  │  │ Load        │◄──┼───────┼──► Ingress-Nginx    │             │  │
│  │  │  │ Balancer    │   │       │                     │             │  │
│  │  │  └─────────────┘   │       │                     │             │  │
│  │  └────────────────────┘       └─────────────────────┘             │  │
│  └───────────────────────────────────────────────────────────────────┘  │
│                                                                         │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                   │
│  │   Route 53   │  │ Secrets      │  │    IAM       │                   │
│  │   (DNS)      │  │ Manager      │  │   (IRSA)     │                   │
│  └──────────────┘  └──────────────┘  └──────────────┘                   │
└─────────────────────────────────────────────────────────────────────────┘

                              Internet
                                 │
                                 ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                         Kubernetes Cluster                              │
│                                                                         │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐          │
│  │   argocd        │  │   cert-manager  │  │   external-dns  │          │
│  │   namespace     │  │   namespace     │  │   namespace     │          │
│  │                 │  │                 │  │                 │          │
│  │  • ArgoCD       │  │  • Controller   │  │  • ExternalDNS  │          │
│  │  • Ingress      │  │  • Webhook      │  │    (Route 53)   │          │
│  │  • TLS Cert     │  │  • ClusterIssuer│  │                 │          │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘          │
│                                                                         │
│  ┌─────────────────┐  ┌─────────────────┐                               │
│  │   ingress-nginx │  │   kube-system   │                               │
│  │   namespace     │  │   namespace     │                               │
│  │                 │  │                 │                               │
│  │  • Controller   │  │  • CoreDNS      │                               │
│  │  • LoadBalancer │  │  • CSI Driver   │                               │
│  └─────────────────┘  │  • AWS Node     │                               │
│                       └─────────────────┘                               │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## 🔗 Component Dependencies

Terraform deploys components in this order:

```bash
1. VPC & Networking
   ├── Subnets (public & private)
   ├── NAT Gateway
   ├── Internet Gateway
   └── Route Tables

2. IAM Roles
   ├── EKS Cluster Role
   ├── Node Group Role
   └── OIDC Provider (for IRSA)

3. Security Groups
   └── Cluster & Node communication rules

4. EKS Cluster
   └── Control Plane

5. EKS Node Group
   └── Worker Nodes (t3.medium × 3)

6. Kubernetes Components (in order):
   │
   ├── 6a. Ingress-Nginx Controller
   │       └── Creates AWS Load Balancer
   │
   ├── 6b. ExternalDNS
   │       └── IAM role for Route 53 access
   │       └── Watches Ingress resources
   │
   ├── 6c. Cert-Manager
   │       └── IAM role for Route 53 (DNS-01)
   │       └── Creates ClusterIssuers
   │       │   ├── letsencrypt-prod
   │       │   └── letsencrypt-staging
   │
   └── 6d. ArgoCD
           └── Creates Ingress with TLS
           └── ExternalDNS creates DNS record
           └── Cert-Manager issues certificate
           └── Waits for certificate ready
```

---

## 📦 What Gets Deployed

### AWS Resources

| Resource | Description | Count |
|----------|-------------|-------|

| VPC | Isolated network | 1 |
| Subnets | 2 public, 2 private | 4 |
| NAT Gateway | Internet access for private subnets | 1 |
| Elastic IP | For NAT Gateway | 1 |
| Load Balancer | Created by Ingress-Nginx | 1 |
| EKS Cluster | Kubernetes control plane | 1 |
| Node Group | t3.medium instances | 3 |
| IAM Roles | Cluster, Nodes, IRSA roles | 6 |
| OIDC Provider | For service account authentication | 1 |

### Kubernetes Components

| Component | Namespace | Purpose |
|-----------|-----------|---------|

| Ingress-Nginx | `ingress-nginx` | Load balancer & routing |
| ExternalDNS | `external-dns` | Automatic DNS management |
| Cert-Manager | `cert-manager` | TLS certificate automation |
| Secrets Store CSI | `kube-system` | AWS Secrets Manager integration |
| ArgoCD | `argocd` | GitOps controller |

---

## 🌐 DNS Configuration

### How It Works

1. **Terraform** deploys ExternalDNS with IAM role for Route 53
2. **ArgoCD Ingress** is created with annotation:

   ```yaml
   external-dns.alpha.kubernetes.io/hostname: "argocd.example.com"
   ```

3. **ExternalDNS** detects this and creates DNS record in Route 53
4. **DNS record** points to the Load Balancer

### Domain Structure

| Subdomain | Full Domain | Purpose |
|-----------|-------------|---------|

| `argocd` | `argocd.example.com` | ArgoCD UI |
| `app` | `app.example.com` | Frontend App |
| `api` | `api.example.com` | Backend API |

### Configuration Variables

```hcl
# terraform/envs/dev/dev.tfvars
domain_name = "example.com"

dns_subdomains = {
  argocd   = "argocd"
  frontend = "app"
  api      = "api"
}
```

---

## 🔒 TLS Certificates

1. **Cert-Manager** watches for Ingress resources with annotation:

   ```yaml
   cert-manager.io/cluster-issuer: "letsencrypt-prod"
   ```

2. **Certificate Request** is created automatically

3. **HTTP-01 Challenge**:
   - Cert-Manager creates a temporary pod and ingress
   - Let's Encrypt validates domain ownership
   - Certificate is issued and stored as Kubernetes Secret

4. **Ingress-Nginx** uses the certificate for HTTPS

### ClusterIssuers

Two ClusterIssuers are created automatically:

| Issuer | Use Case | Rate Limits |
|--------|----------|-------------|

| `letsencrypt-prod` | Production | 50 certs/week |
| `letsencrypt-staging` | Testing | Higher limits, fake certs |

### Certificate Lifecycle

```bash
┌─────────────────────────────────────────────────────────────────┐
│                    Certificate Lifecycle                        │
│                                                                 │
│  Ingress Created → Certificate Request → ACME Challenge         │
│        │                  │                    │                │
│        ▼                  ▼                    ▼                │
│  cert-manager       Let's Encrypt        HTTP-01 Challenge      │
│  detects need       validates            (temporary pod)        │
│        │                  │                    │                │
│        └──────────────────┴────────────────────┘                │
│                           │                                     │
│                           ▼                                     │
│                  Certificate Issued                             │
│                  (stored as Secret)                             │
│                           │                                     │
│                           ▼                                     │
│              Auto-renewal at 30 days before expiry              │
└─────────────────────────────────────────────────────────────────┘
```

---

## ✅ Post-Deployment

### 1. Access ArgoCD

```bash
# Get the admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d && echo

# Access the UI
open https://argocd.example.com

# Login: admin / <password from above>
```

### 2. Verify Certificate

```bash
# Check certificate status
kubectl get certificate -n argocd

# Should show:
# NAME                READY   SECRET              AGE
# argocd-server-tls   True    argocd-server-tls   5m
```

### 3. Verify DNS

```bash
# Test DNS resolution
dig argocd.example.com

# Test HTTPS
curl -sI https://argocd.example.com | head -5
# Should show: HTTP/2 200
```

### 4. Connect Your App Repository

In ArgoCD UI:

1. Go to **Settings** → **Repositories**
2. Add your `platform-k8s-config` repository
3. Create an Application pointing to `clusters/staging`

Or via CLI:

```bash
kubectl apply -f - <<EOF
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: root
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/1devspace/platform-k8s-config
    targetRevision: main
    path: clusters/staging
  destination:
    server: https://kubernetes.default.svc
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
EOF
```

---

## 🔧 Troubleshooting

### Certificate Not Ready

```bash
# Check certificate status
kubectl describe certificate -n argocd

# Check cert-manager logs
kubectl logs -n cert-manager -l app=cert-manager

# Check challenges
kubectl get challenge -n argocd
kubectl describe challenge -n argocd
```

**Common Issues:**

- DNS not propagated yet (wait 2-5 minutes)
- Too many certificates requested (rate limit - use staging)
- HTTP-01 challenge failing (check ingress-nginx is working)

### DNS Not Resolving

```bash
# Check ExternalDNS logs
kubectl logs -n external-dns -l app.kubernetes.io/name=external-dns

# Check if TXT ownership records exist
aws route53 list-resource-record-sets --hosted-zone-id <ZONE_ID>
```

### ArgoCD 502 Bad Gateway

```bash
# Check ArgoCD server pod
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-server

# Check ingress configuration
kubectl get ingress -n argocd -o yaml

# Verify backend-protocol is HTTP (not HTTPS)
kubectl get ingress argocd-server -n argocd \
  -o jsonpath='{.metadata.annotations.nginx\.ingress\.kubernetes\.io/backend-protocol}'
# Should output: HTTP
```

### Nodes at Max Pods

t3.medium instances have a limit of 17 pods per node. If pods are pending:

```bash
# Check pod distribution
kubectl get pods -A -o wide --no-headers | awk '{print $8}' | sort | uniq -c

# Check for pending pods
kubectl get pods -A | grep Pending

# Options:
# 1. Scale down unused deployments
# 2. Upgrade to larger instance type (t3.large = 35 pods)
# 3. Add more nodes
```

---

## 📊 Cost Estimate

| Resource | Monthly Cost |
|----------|--------------|

| EKS Control Plane | ~$73 |
| 3× t3.medium nodes | ~$90 |
| NAT Gateway | ~$32 |
| Load Balancer | ~$16 |
| Data Transfer | Variable |
| **Total** | **~$210-250** |

---

## 🧹 Cleanup

```bash
cd terraform/envs/dev

# Destroy all resources (10-15 minutes)
terraform destroy -var-file=dev.tfvars

# If cluster is unreachable
terraform destroy -refresh=false -var-file=dev.tfvars
```

---

## 📚 Related Documentation

- [DNS Configuration](./DNS-CONFIGURATION.md) - Detailed DNS setup
- [ArgoCD Setup](./ARGOCD-SETUP.md) - ArgoCD configuration
- [EKS Infrastructure](./EKS-INFRASTRUCTURE.md) - Infrastructure details
- [Deployment Guide](./DEPLOYMENT-GUIDE.md) - Step-by-step deployment

---
