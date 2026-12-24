#!/usr/bin/env bash
# ==============================================================================
# Safe Ordered Teardown Script (prevents orphaned ALBs & VPC DependencyViolation)
# WARNING: Destroys Kubernetes apps and Terraform-managed AWS resources!
# ==============================================================================
set -euo pipefail

ENV_DIR="terraform/environments/dev"

read -r -p "This will DELETE EKS apps, monitoring, and AWS infra in ${ENV_DIR}. Type DESTROY to continue: " CONFIRM
if [[ "${CONFIRM}" != "DESTROY" ]]; then
  echo "Aborted."
  exit 0
fi

echo "==> Step 1: Remove Kubernetes Ingress & Argo CD apps (frees AWS ALBs/ENIs first)..."
kubectl delete application cloudops-dev cloudops-prod kube-prometheus-stack -n argocd --ignore-not-found || true
kubectl delete ingress --all -A --ignore-not-found || true
kubectl delete svc --field-selector spec.type=LoadBalancer -A --ignore-not-found || true

echo "==> Waiting 60 seconds for AWS Load Balancer Controller to terminate any ALBs..."
sleep 60

echo "==> Step 2: Run terraform destroy..."
cd "${ENV_DIR}"
terraform destroy

echo "==> Cleanup complete! Double-check AWS Console (EKS, EC2->Load Balancers, VPC->NAT Gateways, EBS Volumes)."
