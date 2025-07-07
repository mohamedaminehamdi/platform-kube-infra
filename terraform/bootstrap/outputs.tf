# Bootstrap Outputs

output "s3_bucket_name" {
  value = aws_s3_bucket.terraform_state.id
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.terraform_state.arn
}

output "next_steps" {
  value = <<-EOT
  
  ✅ Backend created successfully!
  
  S3 Bucket: ${aws_s3_bucket.terraform_state.id}
  Region: ${var.aws_region}
  Locking: S3 native (use_lockfile = true)
  
  Next steps:
  1. cd ../envs/dev
  2. terraform init
  3. terraform apply -var-file=dev.tfvars
  
  EOT
}
