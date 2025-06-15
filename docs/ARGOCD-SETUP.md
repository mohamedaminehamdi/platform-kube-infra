# ArgoCD Setup Guide

This guide explains how ArgoCD is integrated into your Terraform infrastructure.

## Architecture

```bash
Terraform (Bootstrap) → ArgoCD Installation → ArgoCD manages everything else
                            ↓
                    platform-k8s-config repo
```

## What's Included

### 1. Provider Configuration (`terraform/kubernetes_providers.tf`)

- `kubernetes` provider (connects to EKS via AWS CLI exec plugin)
- `helm` provider (installs charts via Kubernetes)

### 2. ArgoCD Module (`terraform/modules/argocd/`)

- `main.tf`: Installs ArgoCD via Helm chart v9.0.6
- `variables.tf`: Dependency and domain variables
- `outputs.tf`: Exposes namespace, release name, and version
- `argocd-values.yaml.tpl`: Template with dynamic domain configuration

### 3. Main Configuration (`terraform/argocd.tf`)

- ArgoCD module with proper dependencies
- Ensures cert-manager and ingress-nginx are ready before installation
- Configured for TLS with automatic certificate provisioning

### 4. Outputs (`terraform/outputs.tf`)

