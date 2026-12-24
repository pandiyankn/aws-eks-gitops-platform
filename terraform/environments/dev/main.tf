# ==============================================================================
# Root Terraform Configuration — Dev Environment
# Wires reusable VPC, CloudWatch, ECR, IAM, and EKS modules together.
# WARNING: Do NOT run `terraform apply` until you review estimated AWS costs.
# ==============================================================================

locals {
  name_prefix  = "${var.project_name}-${var.environment}"
  cluster_name = "${local.name_prefix}-eks"

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

module "cloudwatch" {
  source = "../../modules/cloudwatch"

  cluster_name       = local.cluster_name
  log_retention_days = var.log_retention_days
  tags               = local.common_tags
}

module "vpc" {
  source = "../../modules/vpc"

  name_prefix             = local.name_prefix
  cluster_name            = local.cluster_name
  vpc_cidr                = var.vpc_cidr
  availability_zones      = var.availability_zones
  public_subnet_cidrs     = var.public_subnet_cidrs
  private_subnet_cidrs    = var.private_subnet_cidrs
  enable_nat_gateway      = var.enable_nat_gateway
  single_nat_gateway      = var.single_nat_gateway
  map_public_ip_on_launch = !var.enable_nat_gateway
  tags                    = local.common_tags
}

module "ecr" {
  source = "../../modules/ecr"

  repository_names = [
    "${var.project_name}/backend",
    "${var.project_name}/frontend"
  ]
  image_tag_mutability = "IMMUTABLE"
  max_image_count      = 10
  force_delete         = var.ecr_force_delete
  tags                 = local.common_tags
}

module "iam" {
  source = "../../modules/iam"

  name_prefix         = local.name_prefix
  enable_ssm_access   = true
  enable_github_oidc  = var.enable_github_oidc
  github_org          = var.github_org
  github_repo         = var.github_repo
  github_branch       = var.github_branch
  ecr_repository_arns = values(module.ecr.repository_arns)
  tags                = local.common_tags
}

module "eks" {
  source = "../../modules/eks"

  cluster_name       = local.cluster_name
  kubernetes_version = var.kubernetes_version
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids

  # Use private subnets whenever NAT Gateway is enabled (recommended security posture).
  # Fall back to public subnets only in lowest-cost labs with enable_nat_gateway = false.
  node_subnet_ids = var.enable_nat_gateway ? module.vpc.private_subnet_ids : module.vpc.public_subnet_ids

  cluster_role_arn    = module.iam.eks_cluster_role_arn
  nodes_role_arn      = module.iam.eks_nodes_role_arn
  node_instance_types = var.node_instance_types
  node_capacity_type  = var.node_capacity_type
  node_desired_size   = var.node_desired_size
  node_min_size       = var.node_min_size
  node_max_size       = var.node_max_size
  public_access_cidrs = var.public_access_cidrs
  tags                = local.common_tags

  depends_on = [module.cloudwatch]
}
