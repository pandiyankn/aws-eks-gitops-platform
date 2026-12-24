output "eks_log_group_name" {
  description = "CloudWatch log group name for EKS control plane logs."
  value       = aws_cloudwatch_log_group.eks_cluster.name
}

output "eks_log_group_arn" {
  description = "CloudWatch log group ARN for EKS control plane logs."
  value       = aws_cloudwatch_log_group.eks_cluster.arn
}

output "application_log_group_name" {
  description = "CloudWatch log group name for application logs."
  value       = aws_cloudwatch_log_group.applications.name
}
