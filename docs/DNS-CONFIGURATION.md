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

