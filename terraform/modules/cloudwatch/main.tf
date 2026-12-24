# ==============================================================================
# Reusable CloudWatch Logs Module
# Pre-creates EKS control-plane and application log groups with strict retention
# so log storage costs never grow unbounded.
# ==============================================================================

resource "aws_cloudwatch_log_group" "eks_cluster" {
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn != "" ? var.kms_key_arn : null

  tags = merge(var.tags, {
    Name = "${var.cluster_name}-eks-logs"
  })
}

resource "aws_cloudwatch_log_group" "applications" {
  name              = "/aws/eks/${var.cluster_name}/applications"
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn != "" ? var.kms_key_arn : null

  tags = merge(var.tags, {
    Name = "${var.cluster_name}-app-logs"
  })
}
