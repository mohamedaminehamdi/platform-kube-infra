# 🚀 Quick Start Guide: Deploy in 30 Minutes

This guide will help you deploy the complete Platform infrastructure from scratch.

## ⚡ Prerequisites Check

Before starting, verify you have the required tools:

```bash
# Check installed versions
terraform --version    # Need >= 1.0
aws --version         # Need AWS CLI v2
kubectl version       # Need latest
helm version          # Need v3+

# Verify AWS credentials
aws sts get-caller-identity
```

---

## 📝 Step-by-Step Deployment

### **STEP 1: Create Secrets in AWS Secrets Manager** ⏱️ 10 minutes

Create the secrets that your applications will use. You need to create secrets for **both** environments (staging and prod) and **both** services (backend and frontend).

#### Backend Secret (Staging)

```bash
aws secretsmanager create-secret \
  --name platform-staging-backend \
  --description "Backend secrets for staging environment" \
  --secret-string '{
    "API_URL": "https://staging-api.example.com",
    "BASE_URL": "https://staging-app.example.com",
    "CLERK_ISSUER": "https://your-clerk-subdomain.clerk.accounts.dev",
    "CLERK_JWT_KEY": "your-clerk-jwt-key",
    "CLERK_SECRET_KEY": "your-clerk-secret-key",
    "DIFY_API_KEY": "your-dify-api-key",
    "DIFY_BASE_URL": "https://dify.example.com",
    "DIFY_BENCHMARK_API_KEY": "your-benchmark-key",
    "EMAIL_HOST": "smtp.gmail.com",
    "EMAIL_PASSWORD": "your-email-password",
    "EMAIL_SENDER": "noreply@example.com",
    "EMAIL_USER": "you@gmail.com",
    "FRONTEND_LOGIN_URL": "https://staging-app.example.com/login",
    "MONGODB_URI": "mongodb+srv://user:pass@cluster.mongodb.net/staging",
    "OPENAI_API_KEY": "sk-your-openai-key",
    "PORT": "3001",
    "SLACK_WEBHOOK_URL": "https://hooks.slack.com/services/YOUR/WEBHOOK/URL",
    "SONAR_TOKEN": "your-sonar-token"
  }' \
  --region us-west-2
```

#### Backend Secret (Prod)

```bash
aws secretsmanager create-secret \
  --name platform-prod-backend \
  --description "Backend secrets for prod environment" \
  --secret-string '{
    "API_URL": "https://api.example.com",
    "BASE_URL": "https://app.example.com",
    "CLERK_ISSUER": "https://your-clerk-subdomain.clerk.accounts.dev",
    "CLERK_JWT_KEY": "your-clerk-jwt-key",
    "CLERK_SECRET_KEY": "your-clerk-secret-key",
    "DIFY_API_KEY": "your-dify-api-key",
    "DIFY_BASE_URL": "https://dify.example.com",
    "DIFY_BENCHMARK_API_KEY": "your-benchmark-key",
    "EMAIL_HOST": "smtp.gmail.com",
    "EMAIL_PASSWORD": "your-email-password",
    "EMAIL_SENDER": "noreply@example.com",
    "EMAIL_USER": "you@gmail.com",
    "FRONTEND_LOGIN_URL": "https://app.example.com/login",
    "MONGODB_URI": "mongodb+srv://user:pass@cluster.mongodb.net/prod",
    "OPENAI_API_KEY": "sk-your-openai-key",
    "PORT": "3001",
    "SLACK_WEBHOOK_URL": "https://hooks.slack.com/services/YOUR/WEBHOOK/URL",
    "SONAR_TOKEN": "your-sonar-token"
  }' \
  --region us-west-2
```

#### Frontend Secrets (Staging & Prod)

```bash
# Staging frontend secret
aws secretsmanager create-secret \
  --name platform-staging-frontend \
  --description "Frontend secrets for staging environment" \
  --secret-string '{
    "AWS_REGION": "us-west-2",
    "AWS_S3_BUCKET_NAME": "your-s3-bucket",
    "CLERK_SECRET_KEY": "your-clerk-secret-key",
    "HOST_API": "https://staging-api.example.com",
    "NEXT_PUBLIC_API_URL": "https://staging-api.example.com/api",
    "NEXT_PUBLIC_CLERK_AFTER_SIGN_IN_URL": "/dashboard",
    "NEXT_PUBLIC_CLERK_AFTER_SIGN_OUT_URL": "/",
    "NEXT_PUBLIC_CLERK_AFTER_SIGN_UP_URL": "/dashboard",
    "NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY": "pk_test_your-key"
  }' \
  --region us-west-2

# Prod frontend secret
aws secretsmanager create-secret \
  --name platform-prod-frontend \
  --description "Frontend secrets for prod environment" \
  --secret-string '{
    "AWS_REGION": "us-west-2",
    "AWS_S3_BUCKET_NAME": "your-s3-bucket",
    "CLERK_SECRET_KEY": "your-clerk-secret-key",
    "HOST_API": "https://api.example.com",
    "NEXT_PUBLIC_API_URL": "https://api.example.com/api",
    "NEXT_PUBLIC_CLERK_AFTER_SIGN_IN_URL": "/dashboard",
    "NEXT_PUBLIC_CLERK_AFTER_SIGN_OUT_URL": "/",
    "NEXT_PUBLIC_CLERK_AFTER_SIGN_UP_URL": "/dashboard",
    "NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY": "pk_live_your-key"
  }' \
  --region us-west-2
```

**Verify the secrets were created:**

```bash
aws secretsmanager list-secrets --region us-west-2 --query "SecretList[?contains(Name, 'platform-')].Name"
```

---

### **STEP 2: Deploy Infrastructure with Terraform** ⏱️ 15-20 minutes

```bash
# Navigate to the Terraform directory
cd platform-kube-infra/terraform/envs/dev

# Initialize Terraform (downloads providers and modules)
terraform init

# Preview what will be created
terraform plan -var-file=dev.tfvars

# Deploy everything (this takes 15-20 minutes)
terraform apply -var-file=dev.tfvars

# Type 'yes' when prompted
```

**Expected Output:**

```bash
Apply complete! Resources: 30+ added, 0 changed, 0 destroyed.

Outputs:

backend_csi_role_arn = "arn:aws:iam::ACCOUNT_ID:role/platform-kube-dev-backend-csi-role"
configure_kubectl = "aws eks update-kubeconfig --region us-west-2 --name platform-kube-dev"
eks_cluster_endpoint = "https://XXXXX.gr7.us-west-2.eks.amazonaws.com"
eks_cluster_id = "platform-kube-dev"
node_group_status = "ACTIVE"
```

---

### **STEP 3: Configure kubectl** ⏱️ 1 minute

Connect your kubectl to the newly created EKS cluster:

```bash
# Use the command from Terraform output
aws eks update-kubeconfig --region us-west-2 --name platform-kube-dev

# Verify connection
kubectl get nodes
```

**Verify core components:**

```bash
# Check CSI driver pods
kubectl get pods -n kube-system | grep csi

# Check ArgoCD pods
kubectl get pods -n argocd

# Check cert-manager pods
kubectl get pods -n cert-manager

# Check ingress pods
kubectl get pods -n ingress-nginx
```

---

### **STEP 4: DNS Configuration (Automatic)** ⏱️ 2 minutes

**ExternalDNS automatically manages Route 53 records!** When you deploy ingresses, DNS records are created automatically.

**Configured Domain:** `example.com`

| Subdomain | URL | Purpose |
|-----------|-----|---------|

| `app` | <https://app.example.com> | Frontend Application |
| `api` | <https://api.example.com> | Backend API |
| `argocd` | <https://argocd.example.com> | ArgoCD Dashboard |

**Verify ExternalDNS is working:**

```bash
# Check ExternalDNS logs
kubectl logs -n external-dns -l app.kubernetes.io/name=external-dns

# Verify DNS records in Route 53
aws route53 list-resource-record-sets \
  --hosted-zone-id $(terraform output -raw route53_zone_id) \
  --query "ResourceRecordSets[?Type=='A' || Type=='CNAME']"
```

**Manual DNS Setup (if ExternalDNS is disabled):**

If you disabled ExternalDNS (`enable_external_dns = false`), manually add CNAME records:

```bash
# Get the ingress load balancer hostname
kubectl get svc -n ingress-nginx ingress-nginx-controller \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
```

| Type | Name | Value |
|------|------|-------|

| CNAME | app | `<load-balancer-hostname>` |
| CNAME | api | `<load-balancer-hostname>` |
| CNAME | argocd | `<load-balancer-hostname>` |

---

### **STEP 5: Get ArgoCD Access** ⏱️ 2 minutes

Retrieve the ArgoCD admin password:

```bash
# Get ArgoCD admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d && echo

# Save this password - you'll need it to login!
```

**Access ArgoCD UI:**

Open in browser: <https://argocd.example.com>

- Username: `admin`
- Password: (from command above)

---

### **STEP 6: Connect ArgoCD to Your Git Repository** ⏱️ 3 minutes

```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: root
  namespace: argocd
  finalizers:
    - resources-finalizer.argocd.argoproj.io
spec:
  project: default
  source:
    repoURL: https://github.com/1devspace/platform-k8s-config
    targetRevision: main
    path: clusters/staging
  destination:
    server: https://kubernetes.default.svc
    namespace: argocd
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
      allowEmpty: false
    syncOptions:
      - CreateNamespace=true
EOF
```

---

### **STEP 7: Wait for Applications to Deploy** ⏱️ 5 minutes

Watch ArgoCD automatically deploy your applications:

```bash
# Watch application sync status
kubectl get applications -n argocd -w

# Check pods in production namespace
kubectl get pods -n platform-prod
```

---

### **STEP 8: Verify Everything Works** ⏱️ 2 minutes

```bash
# Check deployments
kubectl get deployments -n platform-prod

# Check services
kubectl get svc -n platform-prod

# Check ingress
kubectl get ingress -n platform-prod

# Check certificates
kubectl get certificate -n platform-prod
```

Test the endpoints:

- Frontend: <https://staging-app.example.com>
- Backend API: <https://staging-api.example.com/health>

---

## 🎉 Deployment Complete

Your infrastructure is now running with:

- ✅ **EKS Cluster** with worker nodes
- ✅ **ArgoCD** managing GitOps deployments (<https://argocd.example.com>)
- ✅ **ExternalDNS** automatically managing Route 53 records
- ✅ **CSI Driver** mounting secrets from AWS Secrets Manager
- ✅ **Cert-Manager** issuing TLS certificates automatically
- ✅ **Ingress-Nginx** routing traffic to services
- ✅ **Backend & Frontend** applications deployed
- ✅ **HTTPS** enabled on all endpoints

---

## 🔥 Quick Commands Reference

```bash
# View all resources in your namespace
kubectl get all -n platform-prod

# View all ArgoCD applications
kubectl get applications -n argocd

# Get ArgoCD admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d && echo

# Restart backend deployment
kubectl rollout restart deployment/platform-backend -n platform-prod

# View backend logs
kubectl logs -f deployment/platform-backend -n platform-prod

# Check certificates
kubectl get certificate --all-namespaces

# Force ArgoCD to sync
kubectl patch application root -n argocd --type merge \
  -p '{"metadata": {"annotations": {"argocd.argoproj.io/refresh": "normal"}}}'
```

---

## 🧹 Cleanup / Teardown

When you're done and want to delete everything:

### Step 1: Delete Kubernetes resources first

```bash
# Delete all applications from ArgoCD
kubectl delete application root -n argocd

# Wait for all resources to be cleaned up
kubectl get all -n platform-prod

# Delete the namespace (if needed)
kubectl delete namespace platform-prod
```

### Step 2: Wait for AWS resources to be deleted

```bash
# IMPORTANT: Wait for LoadBalancers to be deleted
kubectl get svc --all-namespaces -o wide | grep LoadBalancer

# Wait until all LoadBalancers are gone (this is crucial!)
```

### Step 3: Destroy Terraform infrastructure

```bash
cd platform-kube-infra/terraform/envs/dev

# Destroy everything
terraform destroy -var-file=dev.tfvars

# Type 'yes' when prompted
# This will take 10-15 minutes
```

---

## 🐛 Troubleshooting

### Issue: Pods stuck in "ContainerCreating"

```bash
# Check what's wrong
kubectl describe pod <pod-name> -n platform-prod

# Check CSI driver logs
kubectl logs -n kube-system -l app=secrets-store-csi-driver --tail=100
```

### Issue: Certificates not issuing

```bash
# Check certificate status
kubectl describe certificate -n platform-prod

# Check cert-manager logs
kubectl logs -n cert-manager -l app=cert-manager --tail=100
```

### Issue: ArgoCD won't sync

```bash
# Check application status
kubectl describe application root -n argocd

# Force sync manually
kubectl patch application root -n argocd --type merge \
  -p '{"operation": {"initiatedBy": {"username": "admin"}, "sync": {}}}'
```

---

## 📚 Additional Resources

- **EKS Documentation**: <https://docs.aws.amazon.com/eks/>
- **ArgoCD Documentation**: <https://argo-cd.readthedocs.io/>
- **Secrets Store CSI Driver**: <https://secrets-store-csi-driver.sigs.k8s.io/>
- **Cert-Manager**: <https://cert-manager.io/docs/>
