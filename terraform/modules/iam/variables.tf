variable "name_prefix" {
  description = "Prefix applied to IAM role names."
  type        = string
}

variable "enable_ssm_access" {
  description = "Attach SSM policy to worker nodes for keyless session debugging (no SSH port 22)."
  type        = bool
  default     = true
}

variable "enable_github_oidc" {
  description = "Create a least-privilege IAM role assumable by GitHub Actions via OIDC."
  type        = bool
  default     = false
}

variable "create_github_oidc_provider" {
  description = "Set false if your AWS account already has the GitHub OIDC identity provider."
  type        = bool
  default     = true
}

variable "existing_github_oidc_provider_arn" {
  description = "Existing GitHub OIDC provider ARN when create_github_oidc_provider is false."
  type        = string
  default     = ""
}

variable "github_org" {
  description = "GitHub username or organization allowed to assume the CI role."
  type        = string
  default     = ""
}

variable "github_repo" {
  description = "GitHub repository name allowed to assume the CI role."
  type        = string
  default     = ""
}

variable "github_branch" {
  description = "GitHub branch allowed to push images via OIDC (e.g. main)."
  type        = string
  default     = "main"
}

variable "ecr_repository_arns" {
  description = "List of ECR repository ARNs the GitHub Actions role may push to."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Common tags applied to all resources."
  type        = map(string)
  default     = {}
}
