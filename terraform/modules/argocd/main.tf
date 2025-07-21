# ArgoCD Installation via Helm (using local-exec to avoid provider chicken-and-egg)

resource "null_resource" "argocd_install" {
  triggers = {
    cluster_name   = var.cluster_name
    region         = var.aws_region
    version        = "9.0.6"
    domain_name    = var.domain_name
    enable_ingress = var.enable_ingress
    cluster_issuer = var.cluster_issuer
    values_hash    = sha256(templatefile("${path.module}/argocd-values.yaml.tpl", {
      domain_name    = var.domain_name
      enable_ingress = var.enable_ingress
      cluster_issuer = var.cluster_issuer
    }))
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""

      # Configure kubectl
      aws eks update-kubeconfig --region ${var.aws_region} --name ${var.cluster_name}

      # Write values file
      cat > /tmp/argocd-values-${var.cluster_name}.yaml <<'VALUESEOF'
${templatefile("${path.module}/argocd-values.yaml.tpl", {
  domain_name    = var.domain_name
  enable_ingress = var.enable_ingress
  cluster_issuer = var.cluster_issuer
})}
VALUESEOF

      # Add Helm repo
      helm repo add argo https://argoproj.github.io/argo-helm
      helm repo update argo

      # Install ArgoCD
      helm upgrade --install argocd argo/argo-cd \
        --version 9.0.6 \
        --namespace argocd --create-namespace \
        -f /tmp/argocd-values-${var.cluster_name}.yaml \
        --wait --timeout 10m

      # Cleanup temp values file
      rm -f /tmp/argocd-values-${var.cluster_name}.yaml

      echo "✅ ArgoCD installed successfully"
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_name} 2>/dev/null || exit 0
      helm uninstall argocd -n argocd 2>/dev/null || true
      exit 0
    EOT
  }

  depends_on = [var.cluster_ready]
}


