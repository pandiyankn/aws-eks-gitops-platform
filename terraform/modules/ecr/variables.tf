variable "repository_names" {
  description = "List of ECR repository names to create."
  type        = list(string)
}

variable "image_tag_mutability" {
  description = "IMMUTABLE prevents overwriting pushed version tags (recommended)."
  type        = string
  default     = "IMMUTABLE"

  validation {
    condition     = contains(["MUTABLE", "IMMUTABLE"], var.image_tag_mutability)
    error_message = "image_tag_mutability must be MUTABLE or IMMUTABLE."
  }
}

variable "max_image_count" {
  description = "Maximum number of images retained per repository."
  type        = number
  default     = 10
}

variable "force_delete" {
  description = "Allow destroying non-empty ECR repos during lab cleanup (keep false in prod)."
  type        = bool
  default     = false
}

variable "kms_key_arn" {
  description = "Optional KMS key ARN for ECR encryption (defaults to AES256)."
  type        = string
  default     = ""
}

variable "tags" {
  description = "Common tags applied to all resources."
  type        = map(string)
  default     = {}
}
