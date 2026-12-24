#!/usr/bin/env bash
# ==============================================================================
# Build, optionally scan with Trivy, tag (immutable), and push images to ECR.
# Uses AWS CLI profile / IAM role / OIDC session (never hardcoded credentials).
#
# Usage:
#   ./scripts/ecr-build-push.sh [TAG] [AWS_REGION] [PROJECT_NAME] [AWS_PROFILE]
# Example:
#   ./scripts/ecr-build-push.sh v1.0.0 us-east-1 cloudops-gitops devops-lab
# ==============================================================================
set -euo pipefail

TAG="${1:-$(git rev-parse --short=7 HEAD 2>/dev/null || echo '1.0.0-manual')}"
AWS_REGION="${2:-${AWS_REGION:-us-east-1}}"
PROJECT_NAME="${3:-cloudops-gitops}"
AWS_PROFILE_ARG="${4:-${AWS_PROFILE:-}}"
SKIP_TRIVY="${SKIP_TRIVY:-false}"

AWS_CMD=(aws --region "${AWS_REGION}")
if [[ -n "${AWS_PROFILE_ARG}" ]]; then
  AWS_CMD+=(--profile "${AWS_PROFILE_ARG}")
fi

echo "==> Verifying required CLIs..."
for tool in aws docker; do
  command -v "${tool}" >/dev/null 2>&1 || { echo "ERROR: ${tool} not installed."; exit 1; }
done

echo "==> Discovering AWS account ID via STS..."
AWS_ACCOUNT_ID="$("${AWS_CMD[@]}" sts get-caller-identity --query Account --output text)"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
BACKEND_IMAGE="${ECR_REGISTRY}/${PROJECT_NAME}/backend:${TAG}"
FRONTEND_IMAGE="${ECR_REGISTRY}/${PROJECT_NAME}/frontend:${TAG}"

echo "==> Building images with immutable tag: ${TAG}"
docker build \
  -f docker/backend.Dockerfile \
  --build-arg "APP_VERSION=${TAG}" \
  -t "${BACKEND_IMAGE}" \
  application/backend

docker build \
  -f docker/frontend.Dockerfile \
  --build-arg "APP_VERSION=${TAG}" \
  -t "${FRONTEND_IMAGE}" \
  .

if [[ "${SKIP_TRIVY}" != "true" ]]; then
  if command -v trivy >/dev/null 2>&1; then
    echo "==> Scanning images with Trivy (failing on HIGH,CRITICAL)..."
    trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed "${BACKEND_IMAGE}"
    trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed "${FRONTEND_IMAGE}"
  else
    echo "WARNING: trivy CLI not found. Install Trivy before pushing to production!"
  fi
fi

echo "==> Authenticating Docker to Amazon ECR (${ECR_REGISTRY})..."
"${AWS_CMD[@]}" ecr get-login-password | docker login --username AWS --password-stdin "${ECR_REGISTRY}"

echo "==> Pushing images..."
docker push "${BACKEND_IMAGE}"
docker push "${FRONTEND_IMAGE}"

echo "==> Done! Pushed immutable images:"
echo "    Backend : ${BACKEND_IMAGE}"
echo "    Frontend: ${FRONTEND_IMAGE}"
