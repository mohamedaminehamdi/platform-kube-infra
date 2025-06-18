# AWS Secrets Store CSI Driver - Testing Notes

> **Note**: This document contains testing notes and troubleshooting steps used during initial setup. Some information may be outdated as the configuration has evolved.

## ✅ Successfully Tested Components

### 1. CSI Driver Installation

- **Base CSI Driver**: Installed and running (v1.4.0)
- **AWS Provider**: Installed and running
- **Location**: `kube-system` namespace

### 2. IRSA (IAM Roles for Service Accounts)

- **OIDC Provider**: Configured and working
- **IAM Role**: `platform-kube-dev-backend-csi-role`
- **Service Account**: `platform-backend-sa`
- **Permissions**: Access to AWS Secrets Manager

### 3. AWS Secrets Manager Integration

- **Secret Name**: `platform/prod/backend`
- **Region**: `us-west-2`

### 4. SecretProviderClass Configuration

- **Name**: `platform-backend-secret-provider`
- **Provider**: AWS
- **Region**: `us-west-2`

