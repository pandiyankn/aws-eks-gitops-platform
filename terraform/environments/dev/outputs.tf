output "vpc_id" {
  description = "VPC ID."
  value       = module.vpc.vpc_id
}

output "eks_cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "EKS Kubernetes API server endpoint."
  value       = module.eks.cluster_endpoint
}

output "eks_oidc_issuer_url" {
  description = "EKS OIDC issuer URL (for IRSA)."
  value       = module.eks.cluster_oidc_issuer_url
}

output "ecr_repository_urls" {
  description = "Map of ECR repository URLs."
  value       = module.ecr.repository_urls
}

output "github_actions_role_arn" {
  description = "Set this value as GitHub repository variable AWS_ROLE_ARN for OIDC auth."
  value       = module.iam.github_actions_role_arn
}

output "configure_kubectl_command" {
  description = "Run this command to configure kubectl for your new EKS cluster."
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}
