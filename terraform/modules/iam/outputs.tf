output "eks_cluster_role_arn" {
  description = "ARN of the EKS cluster control-plane IAM role."
  value       = aws_iam_role.eks_cluster.arn
}

output "eks_nodes_role_arn" {
  description = "ARN of the EKS worker nodes IAM role."
  value       = aws_iam_role.eks_nodes.arn
}

output "github_actions_role_arn" {
  description = "ARN of the GitHub Actions OIDC ECR push role (null when disabled)."
  value       = var.enable_github_oidc ? aws_iam_role.github_actions_ecr[0].arn : null
}
