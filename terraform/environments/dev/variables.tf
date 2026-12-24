variable "aws_region" {
  description = "AWS region to deploy resources (e.g., us-east-1 lowest cost, or ap-south-1 Mumbai)."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "Optional AWS CLI named profile (leave empty to use environment/SSO/IAM role)."
  type        = string
  default     = ""
}

variable "project_name" {
  description = "Project identifier prefix."
  type        = string
  default     = "cloudops-gitops"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "VPC CIDR block."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability Zones matching the selected AWS region."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDR blocks."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDR blocks."
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.20.0/24"]
}

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway for private worker nodes (~$33/mo each). False saves cost in short labs."
  type        = bool
  default     = false
}

variable "single_nat_gateway" {
  description = "Use 1 shared NAT Gateway when enabled (cost-optimized). Set false for Multi-AZ HA."
  type        = bool
  default     = true
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version."
  type        = string
  default     = "1.31"
}

variable "node_instance_types" {
  description = "EC2 instance types for EKS worker nodes."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_capacity_type" {
  description = "ON_DEMAND or SPOT."
  type        = string
  default     = "ON_DEMAND"
}

variable "node_desired_size" {
  description = "Desired EKS worker node count."
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum EKS worker node count."
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum EKS worker node count."
  type        = number
  default     = 4
}

variable "public_access_cidrs" {
  description = "CIDR allowlist for the EKS public API endpoint. Set to [\"YOUR_IP/32\"] in real use."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days."
  type        = number
  default     = 7
}

variable "ecr_force_delete" {
  description = "Allow deleting non-empty ECR repos during lab teardown."
  type        = bool
  default     = true
}

variable "enable_github_oidc" {
  description = "Enable GitHub Actions OIDC IAM role for keyless ECR pushes."
  type        = bool
  default     = false
}

variable "github_org" {
  description = "GitHub username or organization name (required when enable_github_oidc = true)."
  type        = string
  default     = ""
}

variable "github_repo" {
  description = "GitHub repository name (required when enable_github_oidc = true)."
  type        = string
  default     = ""
}

variable "github_branch" {
  description = "GitHub branch allowed to assume the OIDC role."
  type        = string
  default     = "main"
}
