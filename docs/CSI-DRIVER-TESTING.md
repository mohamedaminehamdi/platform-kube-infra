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

### 5. Secret Mounting

All secrets successfully mounted to `/mnt/secrets-store/`:

- API_URL, BASE_URL, CLERK_ISSUER, CLERK_JWT_KEY, CLERK_SECRET_KEY
- DIFY_API_KEY, DIFY_BASE_URL, DIFY_BENCHMARK_API_KEY
- EMAIL_HOST, EMAIL_PASSWORD, EMAIL_SENDER, EMAIL_USER
- FRONTEND_LOGIN_URL, MONGODB_URI, OPENAI_API_KEY
- PORT, SLACK_WEBHOOK_URL, SONAR_TOKEN

### 6. Kubernetes Secret Synchronization

Kubernetes secret automatically created via CSI driver sync feature.

---

## 🔧 Common Issues and Fixes

### Issue 1: Missing AWS Region in SecretProviderClass

**Problem**: SecretProviderClass didn't specify the AWS region.

**Fix**: Add `region` parameter to the SecretProviderClass:

```yaml
spec:
  provider: aws
  parameters:
    region: us-west-2  # Required!
    objects: |
      ...
```

### Issue 2: "Not authorized to perform sts:AssumeRoleWithWebIdentity"

**Solution**:

- Verify service account annotation has correct IAM role ARN
- Check IAM role trust policy includes correct OIDC provider
- Ensure service account namespace matches trust policy condition

### Issue 3: "Failed to fetch secret from all regions"

**Solution**:

- Add `region` parameter to SecretProviderClass
- Verify secret exists in the specified region
- Check IAM policy allows access to the secret ARN pattern

---

## 📋 Quick Testing Checklist

### Verify CSI Driver Components

```bash
# Check CSI driver DaemonSet
kubectl get daemonset -n kube-system secrets-store-csi-driver

# Check AWS provider DaemonSet
kubectl get daemonset -n kube-system csi-secrets-store-provider-aws

# View logs
kubectl logs -n kube-system -l app=secrets-store-csi-driver --tail=50
```

### Verify IRSA Setup

```bash
# Check service account annotation
kubectl get serviceaccount platform-backend-sa -n platform-prod -o yaml

# Test role assumption
kubectl run test-irsa --rm -it --image=amazon/aws-cli \
  --serviceaccount=platform-backend-sa \
  -n platform-prod \
  -- sts get-caller-identity
```

### Verify Secret Access

```bash
# Test secret retrieval
kubectl run test-irsa --rm -it --image=amazon/aws-cli \
  --serviceaccount=platform-backend-sa \
  -n platform-prod \
  -- secretsmanager get-secret-value \
     --secret-id platform/prod/backend \
     --region us-west-2 \
     --query 'SecretString' \
     --output text
```

---

## 🔍 Troubleshooting Commands

### Check CSI Driver Status

```bash
# Get all CSI-related pods
kubectl get pods -n kube-system | grep -E '(csi|secret)'

# Check CSI driver logs
kubectl logs -n kube-system -l app=secrets-store-csi-driver --tail=100

# Check AWS provider logs
kubectl logs -n kube-system -l app=csi-secrets-store-provider-aws --tail=100
```

### Check Pod Status

```bash
# Describe pod to see events
kubectl describe pod <pod-name> -n platform-prod

# Get recent events
kubectl get events -n platform-prod --sort-by='.lastTimestamp' | tail -20
```

---

## 📊 Test Results Summary

| Component | Status | Notes |
|-----------|--------|-------|

| CSI Driver Base | ✅ Working | Installed via Helm |
| AWS Provider | ✅ Working | Installed via kubectl |
| OIDC Provider | ✅ Working | Configured for IRSA |
| IAM Role | ✅ Working | Created by Terraform |
| IAM Policy | ✅ Working | Allows GetSecretValue and DescribeSecret |
| Service Account | ✅ Working | Correctly annotated with IAM role ARN |
| SecretProviderClass | ✅ Working | Region parameter required |
| Secret Mounting | ✅ Working | All secrets mounted to filesystem |
| Secret Sync | ✅ Working | Kubernetes secret auto-created |
| Env Injection | ✅ Working | Environment variables available in pod |

---

## ✅ Conclusion

The AWS Secrets Store CSI Driver is **fully functional** and successfully:

- Mounts secrets from AWS Secrets Manager to pod filesystems
- Creates Kubernetes Secrets automatically
- Injects environment variables into containers
- Works with IRSA for secure credential management
