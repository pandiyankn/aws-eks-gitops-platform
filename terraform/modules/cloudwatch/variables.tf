variable "cluster_name" {
  description = "EKS cluster name used in log group paths."
  type        = string
}

variable "log_retention_days" {
  description = "Number of days to retain CloudWatch logs (7 keeps lab costs minimal)."
  type        = number
  default     = 7
}

variable "kms_key_arn" {
  description = "Optional KMS key ARN for encrypting CloudWatch log groups."
  type        = string
  default     = ""
}

variable "tags" {
  description = "Common tags applied to all resources."
  type        = map(string)
  default     = {}
}
