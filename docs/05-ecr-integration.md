# Phase 5: Amazon ECR Integration

> **Beginner Teaching Guide** — This phase connects local/CI Docker builds to **Amazon Elastic Container Registry (ECR)** using short-lived tokens, immutable tags, lifecycle policies, and optional Trivy pre-push scans.

---

## 1. What Are We Doing in Phase 5?
We created cross-platform ECR helper scripts:
- [ecr-build-push.sh](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/scripts/ecr-build-push.sh) (Linux / macOS / Git Bash)
- [ecr-build-push.ps1](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/scripts/ecr-build-push.ps1) (Windows PowerShell)

Both scripts dynamically discover your AWS Account ID via `aws sts get-caller-identity`, authenticate with a **12-hour temporary ECR token**, build tagged images (`APP_VERSION`), scan with Trivy, and push to immutable repositories provisioned by Terraform (`terraform/modules/ecr`).

## 2. Why Do Companies Use Amazon ECR?
- Private, encrypted, IAM-controlled image storage inside AWS (zero egress charges from EKS nodes in the same region).
- Built-in vulnerability scanning (`scan_on_push = true`), immutable tags, and lifecycle cleanup rules keep storage costs near zero.

## 3. How Authentication Works Internally
`aws ecr get-login-password` calls AWS STS/ECR to generate a **short-lived authorization token** (valid 12 hours) piped via `--password-stdin` to `docker login`. Nothing is stored in shell history or source code!

## 4. Exact Commands (When AWS & Docker Are Ready)
```powershell
# Push with explicit SemVer tag
.\scripts\ecr-build-push.ps1 -Tag "v1.0.0" -AwsRegion "us-east-1" -AwsProfile "devops-lab"

# Inspect pushed images and scan findings
aws ecr describe-images --repository-name cloudops-gitops/backend --region us-east-1 --profile devops-lab
aws ecr describe-image-scan-findings --repository-name cloudops-gitops/backend --image-id imageTag=v1.0.0 --region us-east-1 --profile devops-lab
```

## 5. Common Errors & Solutions
- `ImageTagAlreadyExistsException`: Expected protection! Our repos use `IMMUTABLE` tags — bump the version tag (`v1.0.1` or new Git SHA).
- `no basic auth credentials`: ECR token expired after 12 hours — re-run `aws ecr get-login-password | docker login ...`.
- `repository does not exist`: Run Phase 4 `terraform apply` first so the ECR repos are created.

## 6. Interview Q&A
**Q: Why pipe `aws ecr get-login-password` into `--password-stdin` instead of `-p`?**
> Using `-p <token>` exposes the token in process lists (`ps aux`) and shell command history. `--password-stdin` keeps it strictly in memory via stdin.
