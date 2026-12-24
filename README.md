# End-to-End AWS EKS GitOps-Based CI/CD Automation Platform

A complete, production-inspired, beginner-friendly AWS DevOps platform demonstrating **Infrastructure as Code (Terraform)**, **Containerization (Docker & Amazon ECR)**, **CI/CD Automation (GitHub Actions with OIDC)**, **Orchestration (Kubernetes & Helm)**, **GitOps Delivery (Argo CD)**, **Observability (Prometheus, Grafana, Alertmanager)**, and **DevSecOps (Trivy, least-privilege IAM, non-root containers, Kubernetes RBAC, Pod Security `restricted`)**.

---

## Architecture Overview

```mermaid
flowchart TD
    Dev["Developer Push / PR"] --> GH["GitHub Repository"]
    GH --> GHA["GitHub Actions CI Pipeline"]
    GHA --> Test["Lint + Unit Tests (pytest)"]
    Test --> Build["Docker Multi-Stage Build"]
    Build --> Trivy["Trivy Vulnerability Scan"]
    Trivy -->|Pass| OIDC["GitHub OIDC -> AWS IAM Role"]
    OIDC --> ECR["Amazon ECR (Immutable)"]
    ECR --> Bump["Update Helm Image Tag [skip ci]"]
    Bump --> GH
    GH -->|GitOps Sync| Argo["Argo CD on EKS"]
    Argo --> EKS["Amazon EKS Cluster"]
    EKS --> FE["Frontend Service (Unprivileged Nginx)"]
    EKS --> BE["Backend API (FastAPI)"]
    EKS --> Mon["Prometheus + Grafana + Alertmanager"]
    TF["Terraform IaC Modules"] -.->|Provisions| AWS["AWS: VPC, IAM, EKS, ECR, CloudWatch, S3"]
    AWS -.-> EKS
    AWS -.-> ECR
```

---

## Documentation Index (Step-by-Step Beginner Guides)

| Phase | Guide | Status |
| :--- | :--- | :--- |
| 1 | [Architecture, Costs & Repo Planning](docs/01-architecture-and-planning.md) | Done |
| 2 | [Sample Microservices App (FastAPI + UI + Tests)](docs/02-sample-application.md) | Done |
| 3 | [Docker & Hardened Containers](docs/03-docker-containerization.md) | Done |
| 4 | [Terraform AWS Infrastructure](docs/04-terraform-aws-infrastructure.md) | Done |
| 5 | [Amazon ECR Integration](docs/05-ecr-integration.md) | Done |
| 6 | [GitHub Actions CI/CD with OIDC & Trivy](docs/06-github-actions-cicd.md) | Done |
| 7 | [Kubernetes Manifests & Helm Chart](docs/07-kubernetes-and-helm.md) | Done |
| 8 | [Argo CD GitOps](docs/08-argocd-gitops.md) | Done |
| 9 | [Prometheus, Grafana & Alertmanager](docs/09-monitoring-observability.md) | Done |
| 10 | [Security Audit & 12 Test Scenarios](docs/10-security-and-testing.md) | Done |
| 11 | [Troubleshooting](docs/TROUBLESHOOTING.md) · [Cleanup Guide](docs/CLEANUP-GUIDE.md) · [Interview Prep](docs/INTERVIEW-PREP.md) | Done |

---

## Quick Local Start (Zero AWS Cost)

```powershell
# 1. Run backend lint + unit tests
cd application/backend
.\.venv\Scripts\Activate.ps1
ruff check app tests
pytest -v

# 2. Run API locally and execute end-to-end smoke test
uvicorn app.main:app --port 8000
# In another terminal:
python scripts/verify-app.py http://127.0.0.1:8000
```

## Quick Cost Awareness (AWS `us-east-1` Estimate)

| Profile | Hourly Cost | 3-Hour Lab | 24×7 Monthly |
| :--- | ---: | ---: | ---: |
| Local Only (Docker / Kind) | \$0.00/hr | \$0.00 | \$0.00 |
| EKS Lab (`enable_nat_gateway = false`, 2× `t3.medium`, 1 ALB) | ~\$0.21/hr | ~\$0.63 | ~\$155–\$160/mo |
| Private Nodes (1 NAT GW, 2× `t3.medium`, 1 ALB) | ~\$0.26/hr | ~\$0.78 | ~\$190–\$195/mo |
| Multi-AZ HA (2 NAT GWs, 2× `t3.medium`, 1 ALB) | ~\$0.30/hr | ~\$0.90 | ~\$225–\$240/mo |

---

## Before Pushing to Your GitHub Repository

1. Replace placeholder strings:
   - `YOUR_ORG/YOUR_REPO` in `argocd/`, `docker/*.Dockerfile`
   - `YOUR_ACCOUNT_ID` in `helm/platform-app/values*.yaml` and `kubernetes/base/*.yaml`
   - `YOUR_GITHUB_USERNAME_OR_ORG` / `YOUR_REPO_NAME` in your local `terraform.tfvars` (never commit `.tfvars`!)
2. Add GitHub Actions **Variables** (`AWS_REGION`, `AWS_ROLE_ARN`, `ECR_PROJECT_NAME`).
3. Always run `scripts/destroy.sh` (see [docs/CLEANUP-GUIDE.md](docs/CLEANUP-GUIDE.md)) after AWS practice labs.
