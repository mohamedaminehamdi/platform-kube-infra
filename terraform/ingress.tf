# Nginx Ingress Controller
resource "null_resource" "nginx_ingress_controller" {
  triggers = {
    cluster_id = module.eks_cluster.cluster_id
    region     = var.aws_region
  }

  depends_on = [module.eks_node_group]

  provisioner "local-exec" {
    command = <<EOT
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      # Configure kubectl
      aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks_cluster.cluster_id}
      
      # Install nginx-ingress-controller
      kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.8.1/deploy/static/provider/aws/deploy.yaml
      
      echo "Waiting for ingress controller to be ready..."
      kubectl wait --namespace ingress-nginx \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/component=controller \
        --timeout=120s || true
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<EOT
      set +e
      export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
      echo "Cleaning up nginx-ingress-controller..."
      
      # Update kubeconfig first
      aws eks update-kubeconfig --region ${self.triggers.region} --name ${self.triggers.cluster_id} 2>/dev/null || {
        echo "  ⚠️  Cluster not accessible, skipping ingress cleanup"
        exit 0
      }
      
      kubectl delete -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.8.1/deploy/static/provider/aws/deploy.yaml --ignore-not-found=true || true
      exit 0
    EOT
  }
}

# Output instruction to get load balancer hostname
# Note: Using a data source here causes issues during destroy
# Use kubectl to get the hostname after deployment:
# kubectl get svc -n ingress-nginx ingress-nginx-controller -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'

output "ingress_load_balancer_command" {
  description = "Command to get the ingress load balancer hostname"
  value       = "kubectl get svc -n ingress-nginx ingress-nginx-controller -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
  depends_on  = [null_resource.nginx_ingress_controller]
}
