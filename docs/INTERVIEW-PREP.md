# 2027 AWS DevOps Fresher Interview Preparation Guide

Use this sheet to explain your project confidently in AWS Cloud Engineer / DevOps Engineer interviews!

---

## 1. 60-Second Project Pitch (Memorize & Adapt)

> "I built an end-to-end **AWS EKS GitOps-based CI/CD platform**. It starts with a containerized two-tier microservices app — a FastAPI backend exposing `/health`, `/ready`, `/metrics`, and structured JSON logs, behind an unprivileged Nginx frontend. All AWS infrastructure — VPC with optional NAT Gateway for cost control, least-privilege IAM, EKS with IRSA and EBS CSI driver, encrypted immutable ECR repos, CloudWatch logs, and optional S3/DynamoDB remote state — is provisioned with reusable Terraform modules. On code push, GitHub Actions runs linting and unit tests, builds multi-stage non-root Docker images, gates deployments with Trivy scanning, authenticates to AWS using **OIDC short-lived tokens** (zero static keys), pushes to ECR, and updates Helm values with `[skip ci]`. Inside EKS, **Argo CD** pulls changes, auto-syncs `dev` with drift self-healing, requires manual approval for `prod`, and runs alongside Prometheus, Grafana, and Alertmanager with 7 actionable alerts."

---

## 2. High-Frequency Technical Interview Q&As

### Architecture & GitOps
1. **Pull-based GitOps vs. Push-based CI/CD?** Pull-based (Argo CD) keeps cluster credentials inside EKS, detects manual drift automatically, provides a full Git audit trail, and rolls back cleanly with `git revert`.
2. **Why `values-dev.yaml` auto-sync vs. `values-prod.yaml` manual sync?** Dev prioritizes velocity (`prune + selfHeal`), while prod enforces human approval/change control before syncing.
3. **How do you stop GitOps bot commits from causing infinite CI loops?** Path filters excluding `helm/**` on `push` + `[skip ci]` in the commit message.

### AWS & Terraform
4. **How does Terraform remote state locking work?** S3 stores encrypted versioned state; DynamoDB acquires an exclusive lock during runs so parallel applies don't corrupt state.
5. **What is IRSA?** IAM Roles for Service Accounts links a K8s `ServiceAccount` to a scoped IAM role via the cluster's OIDC provider, avoiding broad node-level IAM permissions.
6. **Why make the NAT Gateway optional?** Production private nodes need NAT for outbound pulls without inbound exposure, but each NAT costs ~\$33/month. Toggling it with `enable_nat_gateway` balances security and lab budgets.
7. **Why delete Ingress before `terraform destroy`?** ALBs created by K8s controllers live outside Terraform state and hold ENIs inside the VPC, causing `DependencyViolation` errors.

### Docker & Security
8. **Why multi-stage builds + non-root UID?** Shrinks image size/CVE count and limits blast radius if the app is compromised.
9. **Why GitHub OIDC over `AWS_ACCESS_KEY_ID` secrets?** Short-lived JWT → 1-hour STS credentials scoped strictly to `org/repo/branch` and specific ECR ARNs. No permanent keys to leak or rotate.
10. **Why `IMMUTABLE` ECR tags?** Guarantees every version tag maps to one exact digest so rollbacks are trustworthy.

### Kubernetes, Helm & Observability
11. **Liveness vs. Readiness probes?** Failing liveness restarts the container; failing readiness stops routing traffic to the pod without restarting it.
12. **Why omit `replicas:` in Deployment when HPA is enabled?** Avoids Argo CD/Helm fighting the HPA and scaling pods back down.
13. **Why normalize Prometheus route labels?** Prevents high-cardinality memory exhaustion from dynamic IDs like `/tasks/{task_id}`.
14. **Explain RED metrics.** **R**ate (requests/sec), **E**rrors (5xx ratio), **D**uration (p50/p95 latency) — all implemented in our FastAPI app and Grafana dashboard.
15. **What if a pod hits `OOMKilled`?** Memory exceeded `limits.memory`. Check Grafana memory working set panel, fix leaks or tune `requests`/`limits`, and review `CloudOpsHighMemoryUsage` alert.
