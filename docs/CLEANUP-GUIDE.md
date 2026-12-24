# AWS Cleanup & Zero-Surprise-Bill Guide

Leaving EKS, NAT Gateways, and ALBs running costs **~\$5–\$7/day** (~\$155–\$225/month). Follow this exact order after every AWS lab session!

## Option 1: Automated Ordered Script (Bash / Git Bash)
```bash
./scripts/destroy.sh
```

## Option 2: Manual Ordered Steps
1. **Delete Kubernetes Ingresses & LoadBalancers first** (so AWS Load Balancer Controller cleans up ALBs & ENIs):
   ```powershell
   kubectl delete application cloudops-dev cloudops-prod kube-prometheus-stack -n argocd --ignore-not-found
   kubectl delete ingress --all -A --ignore-not-found
   kubectl delete svc --field-selector spec.type=LoadBalancer -A --ignore-not-found
   Start-Sleep -Seconds 60
   ```
2. **Destroy Terraform Infrastructure:**
   ```powershell
   cd terraform/environments/dev
   terraform destroy
   ```
3. **Destroy Optional Remote State Bucket (only when permanently retiring the project):**
   Empty S3 bucket versions first, then destroy `remote-state`.
4. **Manual AWS Console Sanity Check (2 minutes):**
   - **EKS → Clusters:** Confirm `0` active clusters
   - **EC2 → Load Balancers:** Confirm `0` leftover ALBs/NLBs
   - **VPC → NAT Gateways:** Confirm `0` active NAT Gateways (+ release unused Elastic IPs!)
   - **EC2 → Volumes:** Confirm `0` orphaned `available` EBS volumes
   - **Billing → Budgets:** Set a **\$10–\$20 monthly AWS Budget Alert** so you always get emailed early!
