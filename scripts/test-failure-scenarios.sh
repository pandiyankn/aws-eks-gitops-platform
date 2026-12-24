#!/usr/bin/env bash
# ==============================================================================
# Live Kubernetes Failure-Scenario Test Runner (Phase 10 Scenarios #7-#12)
# Run ONLY against a lab/dev cluster you control (Kind or EKS dev).
#
# Usage:
#   ./scripts/test-failure-scenarios.sh [NAMESPACE]
# ==============================================================================
set -euo pipefail

NAMESPACE="${1:-cloudops-dev}"

echo "==> Checking cluster connectivity..."
kubectl -n "${NAMESPACE}" get pods,svc,hpa

echo ""
echo "==> [Scenario 7 & 8] Pod Failure Simulation & Automatic Recovery"
POD="$(kubectl -n "${NAMESPACE}" get pods -l app.kubernetes.io/name=backend -o jsonpath='{.items[0].metadata.name}')"
echo "Deleting backend pod: ${POD}"
kubectl -n "${NAMESPACE}" delete pod "${POD}" --grace-period=0
echo "Waiting for Deployment controller to restore desired availability..."
kubectl -n "${NAMESPACE}" rollout status deployment/platform-app-backend --timeout=90s
kubectl -n "${NAMESPACE}" get pods -l app.kubernetes.io/name=backend

echo ""
echo "==> [Scenario 9] CPU Autoscaling Check (manual step if ENABLE_STRESS_ENDPOINT=true)"
echo "To trigger HPA scaling in a lab:"
echo "  1) Enable ENABLE_STRESS_ENDPOINT=true in helm/platform-app/values-dev.yaml (revert after test!)"
echo "  2) Port-forward: kubectl -n ${NAMESPACE} port-forward svc/platform-app-backend 8000:8000"
echo "  3) Run load: for i in \$(seq 1 20); do curl -s -X POST 'http://127.0.0.1:8000/api/v1/stress?seconds=8' & done; wait"
echo "  4) Watch HPA: kubectl -n ${NAMESPACE} get hpa -w"

echo ""
echo "==> [Scenario 10] Rollback Procedure"
echo "GitOps-pure rollback: git revert <bad-commit> && git push origin main"
echo "Or emergency CLI:     argocd app history cloudops-dev && argocd app rollback cloudops-dev <ID>"

echo ""
echo "==> [Scenario 11] Failed Security Scan Test"
echo "Run GitHub Actions -> 'Security Scan Failure Demo' (or locally: trivy image --exit-code 1 --severity HIGH,CRITICAL python:3.9.0)"

echo ""
echo "==> [Scenario 12] Monitoring Alert Test (generates 5xx traffic to /api/v1/error-demo)"
echo "Port-forward backend to 8000, then run:"
echo "  for i in \$(seq 1 30); do curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8000/api/v1/error-demo; done"
echo "Check Prometheus Alerts UI (http://127.0.0.1:9090/alerts) for CloudOpsHighErrorRate5xx!"
