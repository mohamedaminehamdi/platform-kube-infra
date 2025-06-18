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

- ArgoCD namespace, release name, and version outputs

## Deployment Flow

### Step 1: Apply Terraform (Bootstrap)

```bash
cd terraform/envs/dev
terraform init
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

This will:

1. Create EKS cluster and node groups
2. Install cert-manager and ingress-nginx
3. Install ArgoCD via Helm with TLS ingress
4. Output connection details

### Step 2: Configure kubectl

```bash
# Use the output from Terraform
aws eks update-kubeconfig --region us-west-2 --name platform-kube-dev

# Verify connection
kubectl get nodes
```

### Step 3: Access ArgoCD

ArgoCD is exposed via ingress with TLS at:

<https://argocd.example.com>

Get the initial admin password:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d && echo
```

**DNS Configuration:**

ExternalDNS automatically creates the DNS record in Route 53. No manual configuration needed!

To verify:

```bash
# Check ExternalDNS logs
kubectl logs -n external-dns -l app.kubernetes.io/name=external-dns

# Verify DNS resolution
dig argocd.example.com
```

### Step 4: Configure ArgoCD to use platform-k8s-config

After logging into ArgoCD UI:

1. Go to **Settings** → **Repositories**
2. Add your `platform-k8s-config` repository
3. Create Applications pointing to manifests in that repo

Or use kubectl:

```bash
# Create an Application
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
    path: clusters/prod
  destination:
    server: https://kubernetes.default.svc
    namespace: argocd
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
EOF
```

## Best Practices

### 1. **Source of Truth Separation**

- **Terraform**: Manages AWS infrastructure + ArgoCD bootstrap
- **ArgoCD**: Manages Kubernetes applications from `platform-k8s-config`
- Never manage the same resource in both places

### 2. **Credentials Management**

- Never commit kubeconfig to git
- Use CI/CD secrets for automated deployments
- Rotate ArgoCD admin password after first login

### 3. **Customizing ArgoCD**

The domain is now configurable via Terraform variables in `terraform/envs/dev/dev.tfvars`:

```hcl
# Domain Configuration
domain_name = "example.com"

dns_subdomains = {
  argocd   = "argocd"    # argocd.example.com
  frontend = "app"       # app.example.com
  api      = "api"       # api.example.com
}
```

For advanced ArgoCD customization, edit `terraform/modules/argocd/argocd-values.yaml.tpl`:

```yaml
server:
  service:
    type: ClusterIP  # Using ingress
  ingress:
    enabled: true
    hostname: ${domain_name}
    annotations:
      cert-manager.io/cluster-issuer: "${cluster_issuer}"
      external-dns.alpha.kubernetes.io/hostname: "${domain_name}"
    tls: true

# Enable HA for production
redis-ha:
  enabled: true

controller:
  replicas: 2

repoServer:
  replicas: 2
```

### 4. **Updating ArgoCD**

```bash
cd terraform/envs/dev
# Update version in modules/argocd/main.tf
terraform plan -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

## Common Issues

### Issue: ArgoCD pods not starting

**Solution**: Ensure node group has sufficient resources

```bash
kubectl get nodes
kubectl describe nodes
```

### Issue: Can't access ArgoCD via HTTPS

**Solution**: Check certificate is issued

```bash
kubectl get certificate -n argocd
kubectl describe certificate argocd-tls -n argocd
```

### Issue: Terraform apply fails on ArgoCD module

**Solution**: Ensure cluster, cert-manager, and ingress are fully ready

```bash
kubectl get nodes
kubectl get pods -n kube-system
kubectl get pods -n cert-manager
kubectl get pods -n ingress-nginx
# All should be Running before ArgoCD installation
```

## Next Steps

1. **Set up GitOps**: Connect ArgoCD to `platform-k8s-config`
2. **Create Applications**: Define apps in ArgoCD pointing to your manifests
3. **Enable Automation**: Configure auto-sync and self-heal
4. **Add Monitoring**: Integrate with Prometheus/Grafana
5. **Configure SSO**: Set up OAuth/OIDC for team access

## Resources

- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [ArgoCD Best Practices](https://argo-cd.readthedocs.io/en/stable/user-guide/best_practices/)
- [Helm Chart Values](https://github.com/argoproj/argo-helm/tree/main/charts/argo-cd)
