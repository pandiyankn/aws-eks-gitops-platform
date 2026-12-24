# ==============================================================================
# Hardened unprivileged Nginx Dockerfile for CloudOps Frontend
# Build context: repository root (so both docker/nginx.conf.template and
#                application/frontend/public are available cleanly).
# Example:
#   docker build -f docker/frontend.Dockerfile --build-arg APP_VERSION=1.0.0 -t cloudops-frontend:1.0.0 .
# ==============================================================================

FROM nginxinc/nginx-unprivileged:1.27-alpine

ARG APP_VERSION=1.0.0

LABEL org.opencontainers.image.title="cloudops-frontend" \
      org.opencontainers.image.description="Unprivileged Nginx UI for AWS EKS GitOps CI/CD Platform" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.source="https://github.com/pandiyankn/aws-eks-gitops-platform"

# Limit envsubst strictly to our custom variable so Nginx vars ($host, $uri) stay untouched
ENV BACKEND_UPSTREAM="http://backend:8000" \
    NGINX_ENVSUBST_FILTER="BACKEND_UPSTREAM"

USER root

RUN apk upgrade --no-cache \
    && rm -rf /usr/share/nginx/html/*

COPY docker/nginx.conf.template /etc/nginx/templates/default.conf.template
COPY --chown=101:101 application/frontend/public/ /usr/share/nginx/html/

# Drop back to non-root Nginx user (UID 101)
USER 101:101

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -qO- http://127.0.0.1:8080/health >/dev/null || exit 1
