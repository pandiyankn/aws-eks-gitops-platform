# Phase 9: Prometheus, Grafana & Alertmanager

> **Beginner Teaching Guide** — This phase configures full-stack observability (RED metrics + Kubernetes health + practical alerting) with zero public dashboard exposure.

---

## 1. Files Created
- [kube-prometheus-values.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/monitoring/prometheus/kube-prometheus-values.yaml) — resource-tuned Helm values (7d retention, `gp3` PVC, `ClusterIP` only)
- [prometheus-rules.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/monitoring/prometheus/prometheus-rules.yaml) — 7 production alerts (`CloudOpsBackendDown`, `CloudOpsHighErrorRate5xx`, `CloudOpsHighLatencyP95`, `CloudOpsPodCrashLooping`, `CloudOpsHighCPUUsage`, `CloudOpsHighMemoryUsage`, `CloudOpsNodeNotReady`)
- [alertmanager-config.yaml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/monitoring/alertmanager/alertmanager-config.yaml) — Alertmanager routing template (zero hardcoded webhooks!)
- [cloudops-platform-dashboard.json](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/monitoring/grafana/dashboards/cloudops-platform-dashboard.json) — 10-panel Grafana dashboard covering availability, RPS, 5xx errors, latency (p50/p95), node health, CPU, memory, pod phases, and app tasks

## 2. Exact Commands (On EKS or Kind)
```powershell
# Install rules & Grafana dashboard ConfigMap
kubectl apply -f monitoring/prometheus/prometheus-rules.yaml
kubectl -n monitoring create configmap cloudops-grafana-dashboard --from-file=monitoring/grafana/dashboards/cloudops-platform-dashboard.json --dry-run=client -o yaml | kubectl apply -f -
kubectl -n monitoring label configmap cloudops-grafana-dashboard grafana_dashboard=1 --overwrite

# Secure local access (never expose Grafana/Prometheus publicly!)
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090
kubectl -n monitoring port-forward svc/kube-prometheus-stack-alertmanager 9093:9093
```

## 3. Triggering a Real Alert Test
Hit `/api/v1/error-demo` repeatedly while watching Prometheus → Alerts → `CloudOpsHighErrorRate5xx` transition from `Inactive` → `Pending` → `Firing`!

## 4. Note for Local Kind Clusters
In Kind, the default StorageClass is `standard` (not `gp3`), so override `--set prometheus.prometheusSpec.storageSpec.volumeClaimTemplate.spec.storageClassName=standard` when testing locally.
