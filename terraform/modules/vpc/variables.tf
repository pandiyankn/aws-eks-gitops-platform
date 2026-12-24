variable "name_prefix" {
  description = "Prefix applied to VPC resource names."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name used for Kubernetes subnet discovery tags."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "List of Availability Zones (minimum 2 required for EKS)."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) >= 2
    error_message = "Amazon EKS requires subnets in at least 2 Availability Zones."
  }
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (length must match availability_zones)."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (length must match availability_zones)."
  type        = list(string)
}

variable "enable_nat_gateway" {
  description = "Set true to provision NAT Gateway(s) for private worker nodes (~$33/mo each). Set false for lowest-cost labs."
  type        = bool
  default     = false
}

variable "single_nat_gateway" {
  description = "When enable_nat_gateway is true, share 1 NAT Gateway across AZs to save cost (set false for HA prod)."
  type        = bool
  default     = true
}

variable "map_public_ip_on_launch" {
  description = "Assign public IPs to instances launched in public subnets (only needed if nodes run in public subnets without NAT)."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Common tags applied to all resources."
  type        = map(string)
  default     = {}
}
