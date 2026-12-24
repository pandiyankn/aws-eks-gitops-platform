# Troubleshooting Guide

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| `ruff` or `pytest` not found | Virtual environment not activated | Run `.\application\backend\.venv\Scripts\Activate.ps1` |
| `docker compose up` fails: `Permission denied` on `/etc/nginx/conf.d` | Read-only filesystem with root-owned tmpfs | Keep `:uid=101,gid=101,mode=0755` in `docker/docker-compose.yml` |
| `terraform init` / `plan` fails: invalid AZ | `availability_zones` doesn't match `aws_region` | Use `["ap-south-1a","ap-south-1b"]` for `ap-south-1` |
| `EntityAlreadyExists: OpenID Connect provider` | GitHub OIDC provider already exists in AWS account | Set `create_github_oidc_provider = false` + pass existing ARN |
| GitHub Actions `sts:AssumeRoleWithWebIdentity` denied | Repo org/name/branch mismatch in IAM trust policy | Match exact case-sensitive `github_org`, `github_repo`, `github_branch` |
| ECR push fails: `ImageTagAlreadyExistsException` | Repo uses `IMMUTABLE` tags | Use a new unique tag (e.g., new Git SHA or bump SemVer) |
| Kubernetes Pod `CrashLoopBackOff` | App error or probe failing | Run `kubectl -n cloudops-dev logs <pod> --previous` and `describe pod <pod>` |
| Kubernetes Pod `Pending` | Insufficient node CPU/RAM or unbound PVC | `kubectl describe pod <pod>` → check `Events` (add EBS CSI driver or lower requests) |
| HPA shows `<unknown>/60%` | Missing `metrics-server` or missing CPU `requests` | Install `metrics-server` in EKS/Kind; confirm `resources.requests.cpu` is set |
| Argo CD stuck `OutOfSync` | Wrong Git repo URL or `selfHeal` fighting manual edit | Fix `repoURL` in `argocd/` manifests or revert/commit change in Git |
| `terraform destroy` hangs on VPC | Orphaned ALB/ENIs created by K8s Ingress | Delete Ingress/LoadBalancer Services first or run `scripts/destroy.sh` |
| Prometheus PVC `Pending` on Kind | Kind uses `standard`, not `gp3` StorageClass | Override `storageClassName=standard` on Kind |
