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
      
