#!/usr/bin/env bash
# Installs Argo CD securely (ClusterIP only — never publicly exposed!).
# Access UI via `kubectl -n argocd port-forward svc/argocd-server 8443:443`.
set -euo pipefail

ARGOCD_VERSION="${ARGOCD_VERSION:-v2.13.2}"

echo "==> Creating argocd namespace..."
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -

echo "==> Installing Argo CD ${ARGOCD_VERSION}..."
kubectl apply -n argocd -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"

echo "==> Waiting for argocd-server rollout..."
kubectl -n argocd rollout status deployment/argocd-server --timeout=180s

echo "==> Applying restricted AppProject and Applications..."
kubectl apply -f argocd/projects/cloudops-project.yaml
kubectl apply -f argocd/applications/cloudops-dev.yaml
kubectl apply -f argocd/applications/cloudops-prod.yaml

echo "==> Retrieve initial admin password (rotate/disable admin after SSO setup!):"
echo "    kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo"
echo "==> Access UI locally:"
echo "    kubectl -n argocd port-forward svc/argocd-server 8443:443"
