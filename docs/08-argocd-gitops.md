# Phase 8: Argo CD GitOps Configuration

> **Beginner Teaching Guide** — Argo CD continuously watches our Git repository and keeps Amazon EKS strictly synchronized with declared Helm charts (pull-based GitOps).

---

## 1. Files Created
- [cloudops-project.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/argocd/projects/cloudops-project.yaml) — `AppProject` restricting allowed Git repos, namespaces, and cluster-level resources
- [cloudops-dev.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/argocd/applications/cloudops-dev.yaml) — **automated sync** (`prune: true`, `selfHeal: true`, exponential retry)
- [cloudops-prod.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/argocd/applications/cloudops-prod.yaml) — **manual sync** for production change approval
- [monitoring-stack.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/argocd/applications/monitoring-stack.yaml) — multi-source Argo CD Application deploying `kube-prometheus-stack`
- [install-argocd.sh](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/scripts/install-argocd.sh) — secure ClusterIP-only installation helper

## 2. How GitOps Drift Detection & Rollback Work
- **Drift test:** Run `kubectl -n cloudops-dev scale deploy platform-app-frontend --replicas=5`. Within seconds/minutes, Argo CD marks the app `OutOfSync`, and because `selfHeal: true`, resets it back to `1` (declared in Git)!
- **Rollback:**
  1. **GitOps-pure rollback (recommended):** `git revert <bad-commit> && git push` → Argo CD syncs the previous image tag automatically.
  2. **Emergency Argo CD CLI rollback:** `argocd app rollback cloudops-dev <history-id>` (remember to revert Git too, or `selfHeal` will re-apply the bad commit!).

## 3. Replace Placeholder Repo URLs First!
Before applying to a real cluster, replace `https://github.com/YOUR_ORG/YOUR_REPO.git` in `argocd/projects/` and `argocd/applications/` with your real GitHub repository URL.

## 4. Security Rule
Argo CD UI stays `ClusterIP` only — **never** expose it publicly without SSO + TLS + IP restrictions. Access it via:
```powershell
kubectl -n argocd port-forward svc/argocd-server 8443:443
```

## 5. Interview Q&A
**Q: What is the difference between `prune` and `selfHeal` in Argo CD?**
> `prune: true` deletes Kubernetes resources that were removed from Git. `selfHeal: true` automatically reverts manual live changes made in the cluster (via `kubectl edit`/`scale`) back to Git's desired state.
