# Phase 4: Reusable Terraform AWS Infrastructure

> **Beginner Teaching Guide** — This phase builds all AWS infrastructure as modular, reusable Infrastructure as Code (IaC) with strict cost controls, least-privilege IAM, and zero hardcoded credentials.
>
> **Safety Gate:** No `terraform apply` has been run. AWS cost so far remains **\$0.00**. Always review `terraform plan` and cost estimates before applying!

---

## 1. What Are We Doing in Phase 4?

We authored 6 reusable Terraform modules under `terraform/modules/` plus a `dev` root environment under `terraform/environments/dev/`:

| Module | Resources Created | Key Security / Cost Features |
| :--- | :--- | :--- |
| [vpc](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/vpc/main.tf) | VPC, 2 public + 2 private subnets, IGW, route tables, optional NAT Gateway(s) | `enable_nat_gateway` cost switch; EKS ALB discovery tags |
| [cloudwatch](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/cloudwatch/main.tf) | EKS control-plane & application log groups | 7-day retention default + optional KMS encryption |
| [ecr](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/ecr/main.tf) | Backend & frontend ECR repos + lifecycle policies | `IMMUTABLE` tags, `scan_on_push = true`, AES256/KMS, keep last 10 images |
| [iam](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/iam/main.tf) | EKS cluster role, worker node role, optional GitHub OIDC role | SSM instead of SSH; OIDC trust locked to `org/repo/branch` |
| [eks](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/eks/main.tf) | Security groups, EKS cluster (1.31), managed node group, IRSA OIDC, 4 add-ons | No public SSH port 22; `API_AND_CONFIG_MAP`; EBS CSI IRSA role |
| [remote-state](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/terraform/modules/remote-state/main.tf) | Optional S3 bucket + DynamoDB lock table | Versioning, SSE-S3, public access blocked, TLS-only policy, PITR |

---

## 2. Why Are We Doing It This Way?

- **Reusable modules:** Instead of copy-pasting 400 lines per environment (`dev`, `staging`, `prod`), each environment simply calls the same tested modules with different `.tfvars` values.
- **Native AWS resources (not black-box wrappers):** Building directly with `aws_*` resources teaches you *how* EKS networking, IAM trust policies, security groups, and IRSA actually work — huge advantage in fresher DevOps interviews!
- **Optional NAT Gateway & Spot support:** Lets you balance security vs. cost cleanly.

---

## 3. Where Do Companies Use This?

Every mature AWS team manages VPC, IAM, EKS, and ECR via Terraform (or OpenTofu) stored in Git, with pull-request `terraform plan` reviews and remote state stored in S3 + locking.

---

## 4. How It Works Internally

### Terraform Lifecycle
1. `terraform init` — downloads providers (`hashicorp/aws`, `hashicorp/tls`) and registers local modules.
2. `terraform fmt -recursive` — enforces canonical HCL formatting.
3. `terraform validate` — checks syntax, types, and resource references offline.
4. `terraform plan` — compares your `.tf` code against current state & AWS API, showing `+ create`, `~ update`, `- destroy`.
5. `terraform apply` — executes the approved plan (builds the dependency graph in parallel — e.g., VPC + ECR + CloudWatch simultaneously, then EKS after VPC & IAM).
6. `terraform destroy` — tears everything down in reverse dependency order.

### Subtle Production Details Built Into Our Modules
- **`aws_security_group_rule` as separate resources:** Avoids circular dependency errors between the EKS cluster SG and worker nodes SG.
- **`lifecycle { ignore_changes = [scaling_config[0].desired_size] }`:** Prevents Terraform from fighting Cluster Autoscaler when node counts scale dynamically.
- **CloudWatch log group created *before* EKS (`depends_on = [module.cloudwatch]`):** Ensures EKS logs land in our 7-day retention group instead of auto-creating an infinite-retention group.
- **EBS CSI Driver IRSA role:** EKS 1.23+ requires `aws-ebs-csi-driver` with IAM permissions to dynamically provision EBS volumes for Prometheus/Grafana PVCs.

---

## 5. Exact Commands to Execute (When Ready to Use AWS)

First install Terraform and AWS CLI v2 if missing:
```powershell
winget install -e --id Hashicorp.Terraform
winget install -e --id Amazon.AWSCLI
# Restart your terminal, then verify:
terraform version
aws --version
```

Configure AWS authentication safely (**never hardcode keys in files!**):
```powershell
# Recommended: IAM Identity Center (SSO) or named profile
aws configure --profile devops-lab
# Verify who you are authenticated as
aws sts get-caller-identity --profile devops-lab
```

Prepare & validate Terraform (FREE — makes no cloud changes):
```powershell
cd terraform/environments/dev
Copy-Item terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars (set aws_profile, aws_region, public_access_cidrs to YOUR_IP/32)

terraform init
terraform fmt -check -recursive ../../
terraform validate
terraform plan -out=dev.tfplan
```

*(Only after reviewing `dev.tfplan` AND cost estimate — `~\$0.21/hr` without NAT GW or `~\$0.26/hr` with 1 NAT GW):*
```powershell
# PROVISION (INCURS AWS CHARGES)
terraform apply dev.tfplan

# Configure kubectl using the Terraform output helper
aws eks update-kubeconfig --region us-east-1 --name cloudops-gitops-dev-eks
kubectl get nodes
```

> **Note for `ap-south-1` (Mumbai):** Change both `aws_region = "ap-south-1"` **and** `availability_zones = ["ap-south-1a", "ap-south-1b"]` inside `terraform.tfvars`.

---

## 6. Important Command Options Explained

| Command / Flag | Meaning |
| :--- | :--- |
| `terraform fmt -check -recursive` | Verifies formatting across all modules without modifying files (great for CI) |
| `terraform plan -out=dev.tfplan` | Saves the exact reviewed execution plan so `apply` runs *only* what you reviewed |
| `aws sts get-caller-identity` | Confirms active AWS account, IAM user/role ARN without exposing secrets |
| `aws eks update-kubeconfig` | Writes EKS cluster endpoint + IAM exec auth helper into `~/.kube/config` |

---

## 7. Expected Outputs (After `terraform apply`)

- `vpc_id` → `vpc-0abc...`
- `eks_cluster_name` → `cloudops-gitops-dev-eks`
- `ecr_repository_urls` → map with `cloudops-gitops/backend` and `cloudops-gitops/frontend` URIs
- `github_actions_role_arn` → IAM role ARN (when `enable_github_oidc = true`)
- `configure_kubectl_command` → ready-to-run `aws eks update-kubeconfig ...` command

---

## 8. Common Beginner Errors & Solutions

| Error | Cause | Solution |
| :--- | :--- | :--- |
| `InvalidParameterException: Unsupported Availability Zone` | `availability_zones` doesn't match `aws_region` | Match AZs (e.g., `ap-south-1a`, `ap-south-1b` for Mumbai) |
| `EntityAlreadyExists: OpenID Connect provider` | Account already has GitHub OIDC provider | Set `create_github_oidc_provider = false` and pass `existing_github_oidc_provider_arn` |
| `terraform destroy` stuck on VPC | Orphaned ALB/ENIs created by Kubernetes Ingress | Delete Kubernetes Ingress/LoadBalancer Services first, wait ~2 min, then destroy |
| `Unauthorized` when running `kubectl get nodes` | Wrong AWS profile active | Set `$env:AWS_PROFILE="devops-lab"` before running `kubectl` |

---

## 9. Interview Questions & Answers (Phase 4)

**Q1: How does Terraform remote state locking prevent corruption in a team?**
> *Answer:* State files track the mapping between HCL code and real AWS resources. Storing state in S3 (encrypted, versioned) gives a single source of truth, while DynamoDB (or S3 native lockfile in newer Terraform) acquires an exclusive lock during `plan`/`apply` so two engineers can't overwrite each other's changes simultaneously.

**Q2: What is IRSA (IAM Roles for Service Accounts) in EKS?**
> *Answer:* Instead of attaching broad IAM permissions to the entire EC2 worker node (which every pod on that node could abuse via IMDS), IRSA links a Kubernetes `ServiceAccount` to a specific least-privilege IAM role via the EKS cluster's OIDC provider. Only pods using that ServiceAccount (e.g., `ebs-csi-controller-sa`) get those AWS permissions.

**Q3: Why do we use `IMMUTABLE` tags in Amazon ECR?**
> *Answer:* With `MUTABLE` tags, pushing a broken image with an existing tag (`1.0.0`) silently overwrites a known-good artifact, breaking reproducibility and rollbacks. `IMMUTABLE` rejects tag overwrites so every version tag always points to the exact same image digest.

**Q4: Why do we put `kubernetes.io/role/elb = "1"` on public subnets and `kubernetes.io/role/internal-elb = "1"` on private subnets?**
> *Answer:* The AWS Load Balancer Controller inspects those tags to decide automatically where to place internet-facing ALBs (public subnets) versus internal ALBs (private subnets).

**Q5: Why use `ignore_changes = [scaling_config[0].desired_size]` on an EKS node group?**
> *Answer:* When Cluster Autoscaler or Karpenter changes the live node count under traffic spikes, Terraform shouldn't treat that as drift and scale nodes back down during the next unrelated `terraform apply`.
