# 🌐 DNS Configuration Guide

This guide explains the automatic DNS management setup using ExternalDNS and Route 53.

## Overview

The infrastructure uses **ExternalDNS** to automatically manage DNS records in AWS Route 53. When you create Kubernetes Ingress resources with the appropriate annotations, ExternalDNS automatically creates and updates DNS records.

## Domain Configuration

| Setting | Value |
|---------|-------|

| **Primary Domain** | `example.com` |
| **Hosted Zone** | Route 53 (auto-discovered) |
| **DNS Provider** | AWS Route 53 |
| **Record TTL** | 300 seconds |

## Service Subdomains

| Environment | Service | URL |
|-------------|---------|-----|

| Production | Frontend | <https://app.example.com> |
| Production | API | <https://api.example.com> |
| Production | ArgoCD | <https://argocd.example.com> |
| Staging | Frontend | <https://staging-app.example.com> |
| Staging | API | <https://staging-api.example.com> |

## How It Works

### 1. ExternalDNS Deployment

ExternalDNS runs as a deployment in the `external-dns` namespace:

```bash
kubectl get pods -n external-dns
```

### 2. IAM Role (IRSA)

ExternalDNS uses IAM Roles for Service Accounts (IRSA) to access Route 53:

```bash
# View the service account annotation
kubectl get sa external-dns -n external-dns -o yaml
```

### 3. Automatic Record Creation

When an Ingress is created with these annotations:

```yaml
annotations:
  external-dns.alpha.kubernetes.io/hostname: "app.example.com"
  external-dns.alpha.kubernetes.io/ttl: "300"
```

ExternalDNS automatically:

1. Detects the Ingress resource
2. Reads the hostname annotation
3. Creates/updates the A or CNAME record in Route 53

## Terraform Variables

Configure DNS in `terraform/envs/dev/dev.tfvars`:

```hcl
# Domain Configuration
domain_name         = "example.com"
route53_zone_id     = ""  # Auto-discovered from domain_name
enable_external_dns = true

# Subdomain mapping
dns_subdomains = {
  argocd   = "argocd"
  frontend = "app"
  api      = "api"
}
```

## Changing the Domain

To use a different domain:

1. **Update Terraform variables:**

```hcl
# In dev.tfvars or prod.tfvars
domain_name = "yournewdomain.com"

dns_subdomains = {
  argocd   = "argocd"
  frontend = "app"
  api      = "api"
}
```

2. **Update Kubernetes Ingress patches:**

Edit the ingress files in `platform-k8s-config/apps/*/overlays/*/ingress-patch.yaml`:

```yaml
annotations:
  external-dns.alpha.kubernetes.io/hostname: "api.yournewdomain.com"
  cert-manager.io/cluster-issuer: "letsencrypt-prod"
spec:
  tls:
  - hosts:
    - api.yournewdomain.com
    secretName: api-tls
  rules:
  - host: api.yournewdomain.com
```

3. **Update Terraform domain variable:**

The ClusterIssuer is managed by Terraform in `platform-kube-infra`. Update the domain in your tfvars:

```hcl
# In terraform/envs/dev/dev.tfvars
domain_name = "yournewdomain.com"
```

