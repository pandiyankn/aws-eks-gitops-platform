// Default runtime config. Empty API_BASE_URL uses same-origin `/api` proxy (Nginx in Docker/K8s).
// Override this file via a Kubernetes ConfigMap when backend lives on another origin.
window.__APP_CONFIG__ = {
  API_BASE_URL: ""
};
