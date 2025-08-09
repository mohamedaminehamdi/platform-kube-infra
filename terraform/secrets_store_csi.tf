##############################
# Secrets Store CSI Driver
##############################

# OIDC Provider for IRSA
# Note: If OIDC provider already exists, import it first:
# terraform import aws_iam_openid_connect_provider.eks <provider-arn>
data "tls_certificate" "eks" {
  url = module.eks_cluster.cluster_oidc_issuer
}

resource "aws_iam_openid_connect_provider" "eks" {
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.eks.certificates[0].sha1_fingerprint]
  url             = module.eks_cluster.cluster_oidc_issuer

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-oidc-provider"
  })
}

# Pre-destroy hook: Remove Helm releases before cluster is destroyed
# This prevents refresh errors during terraform destroy
resource "null_resource" "helm_cleanup" {
  triggers = {
    cluster_id = module.eks_cluster.cluster_id
    region     = var.aws_region
  }

  lifecycle {
    create_before_destroy = false
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""
      
      # Refresh AWS credentials if using SSO
      if command -v aws sso login &> /dev/null; then
        aws sts get-caller-identity &>/dev/null || aws sso login || true
      fi
      
      echo "════════════════════════════════════════════════════════════════"
      echo "  HELM CLEANUP: Removing Helm releases before cluster destruction..."
      echo "  Cluster: ${self.triggers.cluster_id}"
      echo "  Region: ${self.triggers.region}"
      echo "  Time: $(date)"
      echo "════════════════════════════════════════════════════════════════"
      
      # Update kubeconfig
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_id} 2>/dev/null || {
        echo "  ⚠️  Cluster not accessible, skipping Helm cleanup"
        exit 0
      }
      
      # Remove Helm releases
      echo "[1/2] Removing secrets-store-csi-driver..."
      helm uninstall secrets-store-csi-driver -n kube-system 2>/dev/null || echo "  ⚠️  secrets-store-csi-driver not found or already removed"
      
      echo "[2/2] Removing argocd..."
      helm uninstall argocd -n argocd 2>/dev/null || echo "  ⚠️  argocd not found or already removed"
      
      echo "════════════════════════════════════════════════════════════════"
      echo "  ✅ HELM CLEANUP COMPLETE"
      echo "  Completed at: $(date)"
      echo "════════════════════════════════════════════════════════════════"
      exit 0
    EOT
  }

  depends_on = [module.eks_cluster]
}

# Secrets Store CSI Driver - Base Driver (using local-exec to avoid provider chicken-and-egg)
resource "null_resource" "secrets_store_csi_driver_install" {
  triggers = {
    cluster_id = module.eks_cluster.cluster_id
    region     = var.aws_region
    version    = "1.4.0"
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""

      # Configure kubectl
      aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks_cluster.cluster_id}

      # Add Helm repo
      helm repo add secrets-store-csi-driver https://kubernetes-sigs.github.io/secrets-store-csi-driver/charts
      helm repo update secrets-store-csi-driver

      # Install CSI driver
      helm upgrade --install secrets-store-csi-driver secrets-store-csi-driver/secrets-store-csi-driver \
        --version 1.4.0 \
        --namespace kube-system \
        --set syncSecret.enabled=true \
        --set syncSecret.secretCreation=merge \
        --wait --timeout 10m

