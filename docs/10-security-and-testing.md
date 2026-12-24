# Phase 10: Security Audit & Testing / Failure Scenarios

> **Honest Verification Policy:** We **never** mark a live AWS/Kubernetes test as PASSED without running it and verifying real output. Tests requiring Docker, Trivy, Kind, or AWS EKS are explicitly marked `PENDING LIVE ENV`.

---

## 1. Security Controls Implemented Across the Platform

| Security Layer | Control Implemented | Where |
| :--- | :--- | :--- |
| **IAM Least Privilege** | Separate EKS, node, EBS CSI IRSA, and GitHub OIDC roles | [iam/main.tf](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/iam/main.tf) |
| **Zero Static AWS Keys** | GitHub Actions uses OIDC JWT (`id-token: write`) | [ci-cd.yml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/.github/workflows/ci-cd.yml) |
| **Immutable Container Tags** | ECR `image_tag_mutability = "IMMUTABLE"`, `scan_on_push = true` | [ecr/main.tf](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/ecr/main.tf) |
| **Hardened Containers** | Multi-stage, non-root (`10001`/`101`), `readOnlyRootFilesystem`, `cap_drop: ALL` | [docker/](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/docker/backend.Dockerfile) |
| **Image Scanning Gate** | Trivy fails CI on `HIGH,CRITICAL` CVEs (`exit-code: 1`) | [ci-cd.yml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/.github/workflows/ci-cd.yml) |
| **Kubernetes Pod Security** | Namespace enforces `pod-security.kubernetes.io/enforce: restricted` | [namespace.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/helm/platform-app/templates/namespace.yaml) |
| **Kubernetes RBAC & Network** | `automountServiceAccountToken: false`, minimal Role, NetworkPolicy | [rbac.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/helm/platform-app/templates/rbac.yaml) |
| **No Public Dashboards** | Argo CD, Prometheus, Grafana, Alertmanager are `ClusterIP` only | [monitoring/](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/monitoring/prometheus/kube-prometheus-values.yaml) |
| **Encryption at Rest & Transit** | S3 SSE + TLS-only policy, ECR encryption, optional EKS KMS Secrets | [remote-state/main.tf](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/remote-state/main.tf) |
| **No Secrets in Git** | `.gitignore`, `.env.example`, `terraform.tfvars.example`, secret templates | [.gitignore](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/.gitignore) |

---

## 2. All 12 Test & Failure Scenarios Matrix

| # | Scenario | Verification Status | How to Run / Evidence |
| :--- | :--- | :--- | :--- |
| 1 | Normal application startup & CRUD | **PASS (Local)** | `pytest -v` (11/11) + `scripts/verify-app.py` against live local `uvicorn` |
| 2 | Developer pushes new code | **PENDING GITHUB** | Push edit to `application/` on `main` |
| 3 | Automated CI pipeline execution | **PENDING GITHUB** | Runs `.github/workflows/ci-cd.yml` |
| 4 | Docker build & Amazon ECR push | **PENDING DOCKER/AWS** | Run `scripts/ecr-build-push.ps1` or CI after `terraform apply` |
| 5 | Argo CD deployment sync | **PENDING EKS/KIND** | Apply `argocd/applications/cloudops-dev.yaml` |
| 6 | Application health verification | **PASS (Local)** | `/health`, `/ready`, `/api/v1/info`, `/metrics` verified via HTTP |
| 7 | Kubernetes pod failure simulation | **PENDING EKS/KIND** | Run `scripts/test-failure-scenarios.sh` |
| 8 | Automatic pod recovery | **PENDING EKS/KIND** | Verified by `rollout status` in script |
| 9 | CPU-based HPA autoscaling test | **PENDING EKS/KIND** | Enable `ENABLE_STRESS_ENDPOINT=true` briefly & load `/api/v1/stress` |
| 10 | Deployment rollback test | **PENDING EKS/KIND** | `git revert <sha> && git push` or `argocd app rollback` |
| 11 | Failed Trivy security scan test | **PENDING TRIVY/GH** | Trigger `.github/workflows/security-scan-demo.yml` |
| 12 | Monitoring alert (`5xx`) test | **PASS (App 500/Metrics) / PENDING PROMETHEUS** | `/api/v1/error-demo` returns 500 & increments `http_requests_total`; live alert firing needs Prometheus |
