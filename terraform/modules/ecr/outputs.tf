output "repository_urls" {
  description = "Map of ECR repository name to registry URI."
  value       = { for name, repo in aws_ecr_repository.this : name => repo.repository_url }
}

output "repository_arns" {
  description = "Map of ECR repository name to ARN."
  value       = { for name, repo in aws_ecr_repository.this : name => repo.arn }
}
