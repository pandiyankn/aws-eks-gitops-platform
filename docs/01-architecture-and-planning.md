# Phase 1: Architecture, Cost Estimation, Tooling & Repository Planning

> **Beginner Teaching Guide** — Every phase follows our 10-point learning framework so you understand *what*, *why*, *where companies use it*, *how it works internally*, *commands*, *options*, *configs*, *expected outputs*, *common errors*, and *interview Q&A*.

---

## 1. What Are We Doing in Phase 1?

In Phase 1 we:
1. Inspect your local workspace and installed DevOps CLI tools.
2. Design the **end-to-end architecture** separating:
   - **Infrastructure Lifecycle** (Terraform → AWS VPC, IAM, EKS, ECR, CloudWatch, S3)
   - **Application CI Lifecycle** (GitHub Actions → Test → Docker Build → Trivy Scan → ECR Push → GitOps Tag Update)
   - **Application CD Lifecycle** (Argo CD → Watches Git → Syncs Helm/Kubernetes → EKS)
   - **Observability Lifecycle** (Prometheus → Scrapes metrics → Grafana dashboards + Alertmanager alerts)
3. Estimate realistic **AWS costs** before provisioning a single cloud resource.
4. Scaffold a **clean, industry-standard monorepo directory layout**.
5. Identify missing local tools and how to install them safely on Windows.

---

## 2. Why Are We Doing This First?

- Jumping straight into writing YAML or Terraform without separating CI, CD, and IaC leads to tangled repos, security leaks (like hardcoded AWS keys), and surprise AWS bills.
- Designing **cost controls** up front (like making the NAT Gateway optional via `enable_nat_gateway`) is a core real-world cloud engineering skill.
- Adding `.gitignore` *before* creating Terraform state files, `.env` files, or kubeconfigs prevents accidental credential leaks to GitHub.

---

## 3. Where Do Companies Use This Architecture?

This exact pattern (**Terraform + GitHub Actions OIDC + Trivy + ECR + Helm + Argo CD + EKS + Prometheus/Grafana**) is the dominant cloud-native platform stack in:
- SaaS startups and scale-ups running microservices on AWS
- FinTech / e-commerce companies requiring **audit trails** (every production change is a Git commit) and **fast rollbacks** (`git revert`)
- Enterprise platform engineering teams managing multiple environments (`dev`, `staging`, `prod`) from reusable Helm charts and Terraform modules

---

## 4. How It Works Internally (Data & Control Flow)

```mermaid
flowchart LR
    subgraph Local["Developer Workstation"]
        Code["Code / Config Change"]
    end

    subgraph GitHub["GitHub Cloud"]
        Repo["Git Repository"]
        Actions["GitHub Actions Runner"]
        OIDC_Provider["GitHub OIDC Token Issuer"]
    end

    subgraph AWS["AWS Cloud (VPC)"]
        STS["AWS STS (AssumeRoleWithWebIdentity)"]
        ECR["Amazon ECR"]
        CW["CloudWatch Logs"]
        S3["S3 + DynamoDB (Optional TF State)"]

        subgraph EKS["Amazon EKS Cluster"]
            Argo["Argo CD Controller"]
            Ingress["ALB / Ingress Controller"]
            FE["Frontend Pods (Nginx)"]
            BE["Backend Pods (FastAPI)"]
            HPA["Horizontal Pod Autoscaler"]
            Prom["Prometheus"]
            Graf["Grafana"]
            AM["Alertmanager"]
        end
    end

    Code -->|git push| Repo
    Repo -->|triggers| Actions
    Actions -->|requests JWT| OIDC_Provider
    OIDC_Provider -->|signed JWT| STS
    STS -->|temp creds 1hr| Actions
    Actions -->|docker push| ECR
    Actions -->|commits new tag| Repo
    Argo -->|polls / webhooks| Repo
    Argo -->|applies Helm chart| EKS
    EKS -->|pulls image| ECR
    Ingress --> FE
    FE -->|/api proxy| BE
    HPA -->|scales| BE
    Prom -->|scrapes /metrics| BE
    Prom -->|evaluates rules| AM
    Graf -->|queries| Prom
    EKS -.->|control plane logs| CW
```

### Two Crucial Internal Concepts to Know Early
1. **Pull-based CD (GitOps) vs. Push-based CD:**
   - Old style (Push): GitHub Actions holds admin credentials to EKS and runs `kubectl apply`. If GitHub Actions is compromised, your cluster is compromised.
   - GitOps style (Pull): GitHub Actions *only* pushes Docker images to ECR and updates the image tag in Git. **Argo CD runs inside EKS**, pulls changes from Git, and reconciles the cluster. Cluster credentials never leave AWS!
2. **Environment Separation Strategy (Important for Monorepo):**
   - In production, companies often use **two repos** (`app-repo` and `gitops-config-repo`) to keep commit history clean and enforce separate approvals.
   - For a portfolio/learning project, we keep both inside **one repository** with strict **path filters** (`paths: ['application/**', 'docker/**']`) and `[skip ci]` on the GitOps commit message so CI never triggers an infinite loop.

---

## 5. Detailed AWS Cost Estimate (`us-east-1`, On-Demand)

> **Important:** Prices are approximate estimates for `us-east-1` (N. Virginia). Regions like `ap-south-1` (Mumbai) are typically ~5–15% higher for EC2/NAT/ALB. Always verify live prices with the AWS Pricing Calculator before running `terraform apply`.

| AWS Resource | Configuration | Est. Hourly | Est. 3-Hour Lab | Est. Monthly (730 hrs) | Cost Optimization Lever |
| :--- | :--- | ---: | ---: | ---: | :--- |
| **Amazon EKS Control Plane** | 1 cluster (Kubernetes 1.31+) | \$0.100 | \$0.30 | \$73.00 | Destroy when not practicing |
| **EC2 Worker Nodes** | 2 × `t3.medium` (2 vCPU, 4 GiB) | \$0.083 | \$0.25 | \$60.74 | Use `capacity_type = "SPOT"` (~60–70% cheaper) |
| **EBS Storage (`gp3`)** | ~80 GiB total (nodes + monitoring PVCs) | \$0.009 | \$0.03 | \$6.40 | Keep retention short & PVC sizes minimal |
| **NAT Gateway** *(optional)* | 1 NAT GW (single-AZ) | \$0.045 | \$0.14 | \$32.85 | Set `enable_nat_gateway = false` for \$0 lab |
| **NAT Gateway Data Processing** | ~10 GB light lab traffic | ~\$0.001 | <\$0.01 | ~\$0.45 | Avoid large uncached pulls |
| **Application Load Balancer** | 1 ALB + minimal LCUs | ~\$0.025 | ~\$0.08 | ~\$18–\$22 | Delete Ingress before `terraform destroy` |
| **Amazon ECR** | ~2 GB images (lifecycle pruned) | <\$0.001 | <\$0.01 | ~\$0.20–\$0.50 | Keep only last 10 tagged images |
| **CloudWatch Logs** | 7-day retention, control plane logs | ~\$0.003 | ~\$0.01 | ~\$1.00–\$5.00 | Set short retention; disable unused log types |
| **S3 + DynamoDB** *(optional)* | Terraform remote state & lock table | <\$0.001 | <\$0.01 | <\$0.50 | Use local state for initial learning |
| **VPC / Subnets / IGW / IAM / OIDC** | Core networking & identity | \$0.000 | \$0.00 | \$0.00 | Always free |

### Summary Totals
- **Option A — Zero-Cost Local Mode (Docker + Kind):** **\$0.00** (Runs entire app, Helm, Argo CD, Prometheus, Grafana locally!)
- **Option B — AWS Cost-Optimized Lab (`enable_nat_gateway = false`):** **~\$0.21/hr** (**~\$0.63** per 3-hour session | ~\$155–\$160/mo if left on 24×7)
- **Option C — AWS Private Worker Nodes (`enable_nat_gateway = true`, 1 NAT GW):** **~\$0.26/hr** (**~\$0.78** per 3-hour session | ~\$190–\$195/mo 24×7)
- **Option D — AWS Production-Style Multi-AZ HA (2 NAT GWs):** **~\$0.30/hr** (**~\$0.90** per 3-hour session | ~\$225–\$240/mo 24×7)

> **Security vs. Cost Trade-Off for NAT Gateway:**
> In real production, worker nodes sit in **private subnets** with no public IPs and reach ECR/DockerHub through a NAT Gateway (one per AZ for HA). For short beginner labs, `enable_nat_gateway = false` saves ~\$33–\$66/month while still enforcing strict Security Groups.

---

## 6. Commands Executed & Local Environment Audit

### Audit Command Run
```powershell
Get-ChildItem -Force "c:\Users\Abubucker Siddique\Downloads\devops project 2027"
foreach ($t in @("git","python","python3","pip","node","npm","docker","terraform","aws","kubectl","helm","trivy","argocd","kind","minikube","k3d","jq")) {
    Get-Command $t -ErrorAction SilentlyContinue
}
```

### Important Options Explained
- `-Force`: Shows hidden files and folders (like `.git`, `.github`, `.env`).
- `Get-Command $t -ErrorAction SilentlyContinue`: Checks whether a CLI tool exists in your `PATH` without stopping the script when a tool is missing.

### Tools Needed on Windows (Install When Ready)
Run these in **PowerShell** (you can install them phase by phase, not all at once):

```powershell
# Phase 3: Docker Desktop (requires WSL 2 / virtualization enabled)
winget install -e --id Docker.DockerDesktop

# Phase 4: Terraform + AWS CLI v2
winget install -e --id Hashicorp.Terraform
winget install -e --id Amazon.AWSCLI

# Phase 6: Trivy security scanner
winget install -e --id AquaSecurity.Trivy

# Phase 7: kubectl + Helm (+ optional kind for free local Kubernetes!)
winget install -e --id Kubernetes.kubectl
winget install -e --id Helm.Helm
winget install -e --id Kubernetes.kind

# Phase 8: Argo CD CLI (+ jq helper for JSON parsing)
winget install -e --id Argoproj.ArgoCD
winget install -e --id jqlang.jq
```

> After installing via `winget`, **close and reopen your terminal** so Windows refreshes the `PATH` environment variable.

---

## 7. Configuration Files Created in Phase 1

- **`.gitignore`**: Blocks secrets (`.env`, `*.pem`, kubeconfigs), Terraform state (`*.tfstate`, `*.tfvars`), Python caches, and scan artifacts from ever entering Git. Notice `!*.tfvars.example` and `!.env.example` use `!` to *allow* safe example templates.
- **`README.md`**: Executive overview, Mermaid architecture diagram, repo layout, phase tracker, cost table, and safety rules.
- **Directory `.gitkeep` placeholders**: Git does not track empty directories; `.gitkeep` preserves the architecture skeleton until each phase fills it with real code.

---

## 8. Expected Outputs

- Workspace directory contains `application/`, `terraform/`, `docker/`, `kubernetes/`, `helm/`, `argocd/`, `.github/workflows/`, `monitoring/`, `scripts/`, `docs/`, `.gitignore`, and `README.md`.
- No cloud resources have been created yet (AWS bill = **\$0.00**).

---

## 9. Common Beginner Errors & Solutions

| Error | Cause | Solution |
| :--- | :--- | :--- |
| `terraform : The term 'terraform' is not recognized` | Tool not installed or terminal not restarted after install | Install with `winget` and open a new PowerShell window |
| `docker: error during connect` | Docker Desktop installed, but daemon isn't running | Launch Docker Desktop from Start Menu and wait until Engine shows *Running* |
| AWS bill surprise after lab | Left EKS cluster or orphaned ALB running overnight | Delete Ingress objects first, then run `terraform destroy`, and verify in AWS Console (EKS, EC2 → Load Balancers, VPC → NAT Gateways) |
| Infinite GitHub Actions loop | CI workflow commits updated Helm image tag, triggering CI again | Use path filters (`paths: ['application/**']`) AND include `[skip ci]` in the bot commit message |

---

## 10. Interview Questions & Answers (Phase 1)

**Q1: Why use GitOps (Argo CD) instead of running `kubectl apply` directly inside GitHub Actions?**
> *Answer:* Running `kubectl apply` from CI is a **push-based** model requiring long-lived or broad cluster-admin permissions inside the CI platform, and it cannot detect manual drift inside the cluster. With **pull-based GitOps**, Argo CD runs inside EKS, continuously compares live cluster state against Git, automatically heals drift, keeps a full Git audit log of every deployment, and enables instant rollbacks via `git revert` or Argo CD history.

**Q2: Why do we use GitHub OIDC instead of storing `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` in GitHub Secrets?**
> *Answer:* Long-lived IAM access keys never expire automatically, are hard to rotate, and cause severe breaches if leaked. GitHub OIDC lets GitHub Actions request a short-lived signed JWT token restricted to a specific repository and branch. AWS STS exchanges it for temporary credentials (typically valid for 1 hour) scoped strictly to least-privilege IAM actions (like pushing to specific ECR repos).

**Q3: Why is the NAT Gateway optional in Terraform, and what is the trade-off?**
> *Answer:* A NAT Gateway allows instances in **private subnets** to initiate outbound connections (e.g., pulling container images, downloading OS updates) without accepting inbound internet traffic, which is essential for production security. However, each NAT Gateway costs ~\$33/month plus data transfer. Making it optional via a boolean variable (`enable_nat_gateway`) lets engineers keep production secure while cutting lab/dev costs dramatically.

**Q4: Why shouldn't you commit `terraform.tfstate` or `.tfvars` files to Git?**
> *Answer:* Terraform state often stores **sensitive values in plaintext** (passwords, keys, internal network topology, resource ARNs), and concurrent commits cause state corruption. State belongs in an encrypted remote backend (S3 with server-side encryption, versioning, and locking via DynamoDB or S3 native lockfile). `.tfvars` can contain environment-specific secrets, so only `.tfvars.example` templates are committed.

**Q5: What happens if you run `terraform destroy` on an EKS VPC while Kubernetes LoadBalancer Services or Ingresses still exist?**
> *Answer:* Kubernetes controllers (like AWS Load Balancer Controller) dynamically create ALBs/NLBs and security groups **outside Terraform's state**. Those resources hold network interfaces (ENIs) inside the VPC, causing `terraform destroy` to hang and fail with `DependencyViolation` errors. You must delete Kubernetes Services/Ingresses first (and wait for the ALBs to terminate) before destroying the VPC.
