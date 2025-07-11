##############################
# Cert-Manager - Automatic TLS Certificate Management
##############################

# IAM Policy for cert-manager to manage Route 53 DNS records (DNS-01 challenge)
resource "aws_iam_policy" "cert_manager_route53" {
  count = var.enable_external_dns ? 1 : 0

  name        = "${var.project_name}-${var.environment}-cert-manager-route53"
  description = "IAM policy for cert-manager to manage Route 53 records for DNS-01 challenge"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["route53:GetChange"]
        Resource = "arn:aws:route53:::change/*"
      },
      {
        Effect = "Allow"
        Action = [
          "route53:ChangeResourceRecordSets",
          "route53:ListResourceRecordSets"
        ]
        Resource = "arn:aws:route53:::hostedzone/*"
      },
      {
        Effect   = "Allow"
        Action   = ["route53:ListHostedZonesByName", "route53:ListHostedZones"]
        Resource = "*"
      }
    ]
  })

  tags = var.tags
}

# IAM Role for cert-manager with IRSA (IAM Roles for Service Accounts)
resource "aws_iam_role" "cert_manager" {
  count = var.enable_external_dns ? 1 : 0

  name = "${var.project_name}-${var.environment}-cert-manager-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.eks.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${replace(module.eks_cluster.cluster_oidc_issuer, "https://", "")}:sub" = "system:serviceaccount:cert-manager:cert-manager"
            "${replace(module.eks_cluster.cluster_oidc_issuer, "https://", "")}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = var.tags
}

# Attach policy to role
resource "aws_iam_role_policy_attachment" "cert_manager_route53" {
  count = var.enable_external_dns ? 1 : 0

  policy_arn = aws_iam_policy.cert_manager_route53[0].arn
  role       = aws_iam_role.cert_manager[0].name
}

# Local for cert-manager role ARN
locals {
  cert_manager_role_arn = var.enable_external_dns ? aws_iam_role.cert_manager[0].arn : ""
}

# Install cert-manager via Helm (using local-exec to avoid provider chicken-and-egg)
resource "null_resource" "cert_manager_install" {
  triggers = {
    cluster_id = module.eks_cluster.cluster_id
    region     = var.aws_region
    version    = "v1.14.4"
    role_arn   = local.cert_manager_role_arn
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""

      # Configure kubectl
      aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks_cluster.cluster_id}

      # Add Helm repo
      helm repo add jetstack https://charts.jetstack.io
      helm repo update jetstack

      # Install cert-manager
      helm upgrade --install cert-manager jetstack/cert-manager \
        --version v1.14.4 \
        --namespace cert-manager --create-namespace \
        --set installCRDs=true \
        --set "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn=${local.cert_manager_role_arn}" \
        --set webhook.timeoutSeconds=30 \
        --wait --timeout 10m

      echo "✅ cert-manager installed successfully"
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_id} 2>/dev/null || exit 0
      helm uninstall cert-manager -n cert-manager 2>/dev/null || true
      exit 0
    EOT
  }

  depends_on = [
    module.eks_node_group,
    aws_iam_role_policy_attachment.cert_manager_route53,
    null_resource.nginx_ingress_controller
  ]
}

# Create ClusterIssuer for Let's Encrypt after cert-manager is ready
resource "null_resource" "letsencrypt_cluster_issuer" {
  triggers = {
    cluster_id   = module.eks_cluster.cluster_id
    region       = var.aws_region
    domain       = var.domain_name
    cert_manager = null_resource.cert_manager_install.id
  }

  depends_on = [null_resource.cert_manager_install]

  provisioner "local-exec" {
    command = <<-EOT
      set -e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      export AWS_PAGER=""
      
      # Configure kubectl
      aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks_cluster.cluster_id}
      
      echo "Waiting for cert-manager webhook to be ready..."
      kubectl wait --namespace cert-manager \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/component=webhook \
        --timeout=120s
      
      # Additional wait for webhook to be fully operational
      sleep 10
      
      echo "Creating Let's Encrypt ClusterIssuers..."
      
      # Create production ClusterIssuer with HTTP-01 challenge
      cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: admin@${var.domain_name}
    privateKeySecretRef:
      name: letsencrypt-prod-key
    solvers:
    - http01:
        ingress:
          ingressClassName: nginx
EOF

      # Create staging ClusterIssuer for testing (higher rate limits)
      cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-staging
spec:
  acme:
    server: https://acme-staging-v02.api.letsencrypt.org/directory
    email: admin@${var.domain_name}
    privateKeySecretRef:
      name: letsencrypt-staging-key
    solvers:
    - http01:
        ingress:
          ingressClassName: nginx
EOF

      echo "Waiting for ClusterIssuers to be ready..."
      sleep 5
      
      # Verify ClusterIssuers
      kubectl get clusterissuer
      
      echo "✅ ClusterIssuers created successfully!"
    EOT
  }

  # Clean up on destroy
  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_id} 2>/dev/null || exit 0
      kubectl delete clusterissuer letsencrypt-prod letsencrypt-staging --ignore-not-found=true || true
      exit 0
    EOT
  }
}

# Outputs
output "cert_manager_installed" {
  description = "Cert-manager installation status"
  value       = "cert-manager v1.14.4 with Let's Encrypt ClusterIssuer"
  depends_on  = [null_resource.letsencrypt_cluster_issuer]
}

output "cert_manager_role_arn" {
  description = "IAM role ARN for cert-manager (Route 53 access)"
  value       = local.cert_manager_role_arn
}
