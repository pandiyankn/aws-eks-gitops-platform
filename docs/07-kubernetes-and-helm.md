# Phase 7: Kubernetes Manifests & Reusable Helm Chart

> **Beginner Teaching Guide** — This phase defines how our microservices run inside Amazon EKS (or local Kind) using both **raw Kustomize manifests** (great for learning) and a **reusable Helm chart** (used by Argo CD in Phase 8).

---

## 1. What Are We Doing in Phase 7?
- **Helm Chart ([helm/platform-app/](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/helm/platform-app/Chart.yaml)):** Templates for Namespace (`pod-security: restricted`), ServiceAccount (`automountServiceAccountToken: false`), least-privilege RBAC Role/RoleBinding, ConfigMap (including live `config.js` mount), Backend & Frontend Deployments/Services, HPA, PDB, NetworkPolicy, optional ALB Ingress, and optional Prometheus `ServiceMonitor`.
- **Environment Overrides:** [values-dev.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/helm/platform-app/values-dev.yaml) and [values-prod.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/helm/platform-app/values-prod.yaml).
- **Raw Kubernetes / Kustomize ([kubernetes/](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/kubernetes/base/kustomization.yaml)):** Base manifests + `dev`/`prod` overlays + [secret-example.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/kubernetes/base/secret-example.yaml) explaining External Secrets Operator / Sealed Secrets (never commit plaintext secrets!).

## 2. Why Requests, Limits, Probes & Pod Security Matter
- **Requests (`100m CPU, 128Mi`):** Guaranteed resources the scheduler reserves AND the denominator HPA uses for CPU %. Without CPU requests, **HPA cannot calculate utilization!**
- **Limits (`300m CPU, 256Mi`):** Upper cap stopping a runaway container from starving the node.
- **Pod Security `restricted`:** Non-root (`10001`/`101`), `readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]`, `seccompProfile: RuntimeDefault`.

## 3. Exact Commands (When `kubectl` / `helm` Are Installed)
```powershell
# Validate Helm chart offline
helm lint helm/platform-app -f helm/platform-app/values-dev.yaml
helm template cloudops-dev helm/platform-app -f helm/platform-app/values-dev.yaml

# Manual install (outside Argo CD, e.g., quick local Kind test)
helm upgrade --install cloudops-dev helm/platform-app -f helm/platform-app/values-dev.yaml --namespace cloudops-dev --create-namespace

# Verify resources & port-forward safely
kubectl -n cloudops-dev get pods,svc,hpa,pdb,networkpolicy
kubectl -n cloudops-dev port-forward svc/platform-app-frontend 8080:8080

# Rollback manually if needed
helm history cloudops-dev -n cloudops-dev
helm rollback cloudops-dev 1 -n cloudops-dev
```

## 4. Interview Q&A
**Q: Why is `replicas:` omitted from `backend-deployment.yaml` when `autoscaling.enabled` is true?**
> If both a Deployment and an HPA try to control `replicas`, Argo CD / Helm will fight the HPA on every sync and reset scaled pods back down!
