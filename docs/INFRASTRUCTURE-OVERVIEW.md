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

