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

