# ==============================================================================
# Multi-stage Dockerfile for CloudOps FastAPI Backend
# Build context: application/backend
# Example:
#   docker build -f docker/backend.Dockerfile --build-arg APP_VERSION=1.0.0 -t cloudops-backend:1.0.0 application/backend
# ==============================================================================

# --- Stage 1: Builder (installs dependencies into an isolated venv) ---
FROM python:3.13-slim AS builder

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /build

RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

COPY requirements.txt .
RUN pip install --upgrade pip && pip install -r requirements.txt

# --- Stage 2: Minimal hardened runtime image ---
FROM python:3.13-slim AS runtime

ARG APP_VERSION=1.0.0

LABEL org.opencontainers.image.title="cloudops-backend" \
      org.opencontainers.image.description="FastAPI microservice for AWS EKS GitOps CI/CD Platform" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.source="https://github.com/pandiyankn/aws-eks-gitops-platform"

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH" \
    APP_NAME="cloudops-backend" \
    APP_VERSION="${APP_VERSION}" \
    ENVIRONMENT="production" \
    LOG_LEVEL="INFO" \
    PORT="8000" \
    ENABLE_STRESS_ENDPOINT="false"

# Patch base OS packages and create a dedicated non-root user (UID/GID 10001)
RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 appgroup \
    && useradd --system --uid 10001 --gid appgroup --no-create-home --shell /usr/sbin/nologin appuser

WORKDIR /app

COPY --from=builder --chown=appuser:appgroup /opt/venv /opt/venv
COPY --chown=appuser:appgroup app ./app

USER 10001:10001

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=2)" || exit 1

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--proxy-headers", "--no-access-log"]
