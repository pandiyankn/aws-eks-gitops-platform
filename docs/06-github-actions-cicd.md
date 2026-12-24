# Phase 6: GitHub Actions CI/CD with OIDC & Trivy

> **Beginner Teaching Guide** — This phase automates testing, container building, Trivy security scanning, keyless AWS authentication via **OIDC**, ECR image pushing, and GitOps image-tag updates!

---

## 1. What Are We Doing in Phase 6?
We created three GitHub Actions workflows:
- [ci-cd.yml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/.github/workflows/ci-cd.yml) — full CI → Trivy → OIDC → ECR → GitOps commit pipeline
- [terraform-plan.yml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/.github/workflows/terraform-plan.yml) — runs `terraform fmt -check` & `terraform validate` on PRs
- [security-scan-demo.yml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/.github/workflows/security-scan-demo.yml) — manual failure-gate demo (Test Scenario #11)

## 2. How GitHub OIDC Works Internally (Zero Static Keys!)
1. The `build-scan-push` job requests a signed JWT from GitHub (`id-token: write`).
2. `aws-actions/configure-aws-credentials@v4` sends that JWT to AWS STS (`AssumeRoleWithWebIdentity`).
3. AWS checks our IAM trust policy (`terraform/modules/iam/main.tf`): does `aud == sts.amazonaws.com` AND `sub == repo:<ORG>/<REPO>:ref:refs/heads/main`?
4. If yes, AWS issues **1-hour temporary credentials** scoped *only* to pushing to our two ECR repos.

## 3. Setup Required in GitHub (Before First Cloud Run)
Go to **GitHub Repo → Settings → Secrets and variables → Actions → Variables** and add:
- `AWS_REGION` → `us-east-1` (or `ap-south-1`)
- `AWS_ROLE_ARN` → Terraform output `github_actions_role_arn`
- `ECR_PROJECT_NAME` → `cloudops-gitops`

*Notice: ZERO long-lived secrets in GitHub Secrets!*

## 4. Preventing Infinite CI Loops
When `update-gitops` commits the new tag to `helm/platform-app/values-dev.yaml`, two guards prevent an infinite loop:
1. Path filters (`paths: ['application/**', 'docker/**']`) exclude `helm/` on `push`.
2. The bot commit includes `[skip ci]` in the commit message.

## 5. Common Errors & Solutions
- `Not authorized to perform sts:AssumeRoleWithWebIdentity`: `github_org`, `github_repo`, or branch name in `terraform.tfvars` doesn't exactly match your GitHub repo (case-sensitive!).
- `Trivy scan exited with code 1`: A `HIGH` or `CRITICAL` fixable CVE was found — upgrade base image (`python:3.13-slim` / `nginx-unprivileged`) or pinned package in `requirements.txt`.

## 6. Interview Q&A
**Q: Why use GitHub Actions `permissions: contents: read` at the top level?**
> Principle of least privilege! A compromised action in `test-and-lint` cannot push commits or mint OIDC tokens because write/id-token permissions are granted *only* to the specific jobs that require them.
