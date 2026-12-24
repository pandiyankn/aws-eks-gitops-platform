# Phase 3: Docker & Container Optimization

> **Beginner Teaching Guide** — This phase packages both microservices into hardened, minimal, non-root container images with local orchestration via Docker Compose.

---

## 1. What Are We Doing in Phase 3?

We created:
- [backend.Dockerfile](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/docker/backend.Dockerfile) — **multi-stage**, non-root (`UID 10001`), health-checked Python 3.13 slim image
- [frontend.Dockerfile](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/docker/frontend.Dockerfile) — unprivileged Nginx (`UID 101`, port `8080`) Alpine image
- [nginx.conf.template](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/docker/nginx.conf.template) — reverse proxy with security headers and safe `envsubst` templating
- [docker-compose.yml](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/docker/docker-compose.yml) — local multi-container stack with `read_only`, `cap_drop: ALL`, `no-new-privileges`, resource limits, and health dependencies
- `.dockerignore` files ([root](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/.dockerignore) & [backend](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/application/backend/.dockerignore)) — keeps images small and secret-free

---

## 2. Why Are We Doing It This Way?

- **Multi-stage builds:** Install/build tools stay in Stage 1 (`builder`), while Stage 2 (`runtime`) copies only `/opt/venv` and `app/`. Smaller image → faster EKS pod startup and fewer CVEs.
- **Non-root users:** If an attacker compromises the app inside the container, running as `UID 10001` or `101` prevents them from having root privileges inside the container (and limits container-escape blast radius).
- **Read-only root filesystem (`read_only: true`):** Blocks attackers from modifying application code or dropping malware binaries on disk. Writable scratch dirs are restricted to memory-backed `tmpfs`.
- **Capability dropping (`cap_drop: ALL`):** Strips unnecessary Linux kernel capabilities (like `NET_RAW`, `SYS_ADMIN`).
- **Proper tagging (`:1.0.0`, `:<git-sha>`):** Never rely solely on `:latest` in Kubernetes — immutable tags guarantee repeatable deployments and clean rollbacks.

---

## 3. Where Do Companies Use This?

Every containerized workload on AWS EKS, ECS, or GKE follows these hardening controls — many enterprises even enforce them automatically using **OPA Gatekeeper**, **Kyverno**, or Kubernetes **Pod Security Standards (`restricted`)**.

---

## 4. How It Works Internally

### Layer Caching & `.dockerignore`
Docker builds images layer by layer and caches unchanged layers:
1. We copy `requirements.txt` and run `pip install` **before** copying `app/`.
2. When you edit Python code, Docker reuses the cached `pip install` layer and rebuilds in ~1 second instead of reinstalling packages!
3. `.dockerignore` stops `.venv/`, `.env`, `.git/`, and `terraform/` from being sent to the Docker daemon.

### Avoiding the Nginx `envsubst` Trap
The official Nginx image runs `envsubst` on `/etc/nginx/templates/*.template` at startup.
Without `NGINX_ENVSUBST_FILTER="BACKEND_UPSTREAM"`, `envsubst` would **erase** built-in Nginx variables like `$host`, `$uri`, and `$remote_addr`, silently breaking your reverse proxy!

### Avoiding the Nginx `add_header` Override Trap
In Nginx, defining any `add_header` inside a `location` block **cancels** all `add_header` directives from the parent `server` block. That's why `/config.js` repeats the security headers explicitly.

---

## 5. Exact Commands to Execute (After Installing Docker Desktop)

Install Docker Desktop on Windows if not installed yet:
```powershell
winget install -e --id Docker.DockerDesktop
# Restart terminal / launch Docker Desktop and wait until Engine shows "Running"
```

Build, inspect, run, and verify:
```powershell
# 1. Build backend image with version arg + SemVer tag
docker build -f docker/backend.Dockerfile --build-arg APP_VERSION=1.0.0 -t cloudops-backend:1.0.0 application/backend

# 2. Build frontend image from repo root context
docker build -f docker/frontend.Dockerfile --build-arg APP_VERSION=1.0.0 -t cloudops-frontend:1.0.0 .

# 3. Inspect image sizes and confirm non-root user
docker images cloudops-*
docker inspect cloudops-backend:1.0.0 --format '{{.Config.User}}'
docker inspect cloudops-frontend:1.0.0 --format '{{.Config.User}}'

# 4. Run full stack locally via Docker Compose
docker compose -f docker/docker-compose.yml up --build -d

# 5. Check container health and logs
docker compose -f docker/docker-compose.yml ps
docker compose -f docker/docker-compose.yml logs -f backend

# 6. Verify endpoints
curl http://127.0.0.1:8080/health
curl http://127.0.0.1:8080/api/v1/info
curl http://127.0.0.1:8080/metrics

# 7. Stop and clean up containers + network
docker compose -f docker/docker-compose.yml down
```

---

## 6. Important Command Options Explained

| Option | Meaning |
| :--- | :--- |
| `-f docker/backend.Dockerfile` | Points to a Dockerfile located outside the build context directory |
| `--build-arg APP_VERSION=1.0.0` | Injects build-time version metadata into OCI labels and `ENV` |
| `-t name:tag` | Assigns a repository name and immutable version tag |
| `up --build -d` | Rebuilds images if changed and runs containers detached in the background |
| `down` | Stops and removes containers and the Compose bridge network |
| `--no-cache` | Forces a clean rebuild (useful after base image security patches) |

---

## 7. Key Configuration Files Explained

| File | Purpose |
| :--- | :--- |
| `docker/backend.Dockerfile` | 2-stage Python 3.13 slim image, UID `10001`, built-in `urllib` healthcheck |
| `docker/frontend.Dockerfile` | `nginxinc/nginx-unprivileged:1.27-alpine`, UID `101`, port `8080` |
| `docker/nginx.conf.template` | Proxies `/api/`, `/metrics`, `/docs` to `${BACKEND_UPSTREAM}` with security headers |
| `docker/docker-compose.yml` | Runs both containers securely with `read_only: true`, `tmpfs`, `cap_drop: ALL` |

---

## 8. Expected Outputs

- `docker inspect cloudops-backend:1.0.0 --format '{{.Config.User}}'` → `10001:10001`
- `docker inspect cloudops-frontend:1.0.0 --format '{{.Config.User}}'` → `101:101`
- `docker compose -f docker/docker-compose.yml ps` → both services `Up (healthy)`
- Opening `http://127.0.0.1:8080` loads the CloudOps Task Platform UI showing **API Healthy**!

---

## 9. Common Beginner Errors & Solutions

| Error | Cause | Solution |
| :--- | :--- | :--- |
| `open //./pipe/dockerDesktopLinuxEngine: cannot find the file` | Docker Desktop is not running | Open Docker Desktop and wait for the green Engine indicator |
| `Permission denied` on `/etc/nginx/conf.d/default.conf` | `read_only` container with root-owned `tmpfs` | Keep `:uid=101,gid=101,mode=0755` on the Compose `tmpfs` mount (or Kubernetes `securityContext.fsGroup`) |
| `502 Bad Gateway` on `/api/` | Backend unhealthy or wrong `BACKEND_UPSTREAM` | Check `docker compose ps` and `logs backend`; ensure service name matches `http://backend:8000` |
| `invalid directive` or broken `$host` in Nginx | `envsubst` replaced built-in Nginx vars | Set `NGINX_ENVSUBST_FILTER=BACKEND_UPSTREAM` |

---

## 10. Interview Questions & Answers (Phase 3)

**Q1: Why use multi-stage Docker builds?**
> *Answer:* Multi-stage builds separate build-time dependencies (compilers, pip cache, dev SDKs) from the final runtime image. Only the compiled artifacts or virtualenv are copied into the final stage, dramatically shrinking image size, speeding up ECR pushes and EKS autoscaling pulls, and lowering CVE count.

**Q2: Why do we avoid running containers as `root`?**
> *Answer:* By default, containers run as UID `0`. If an application vulnerability allows remote code execution, the attacker gets root inside the container, making kernel exploits, file tampering, or lateral container escapes much easier. Using a dedicated non-root UID (`10001`, `101`) plus `no-new-privileges` and `cap_drop: ALL` enforces defense in depth.

**Q3: Why copy `requirements.txt` before copying the application source code?**
> *Answer:* To maximize **Docker layer caching**. Dependencies change far less often than application code. Copying `requirements.txt` first lets Docker reuse the expensive `pip install` layer whenever only `.py` files change, cutting CI build times sharply.

**Q4: Why should production deployments never rely on the `:latest` image tag?**
> *Answer:* `:latest` is mutable — two nodes can pull different images under the same tag, rollbacks become impossible because you don't know which digest worked, and Kubernetes `imagePullPolicy` may serve stale cached images. Always tag images with immutable versions like Git commit SHAs or SemVer (`1.2.3`).

**Q5: What is the difference between `HEALTHCHECK` in Docker and probes in Kubernetes?**
> *Answer:* Docker's `HEALTHCHECK` tells Docker/Compose whether a container is healthy (for `depends_on: condition: service_healthy` or orchestration status). Kubernetes **ignores** Docker's `HEALTHCHECK` and uses its own `livenessProbe`, `readinessProbe`, and `startupProbe` defined in the pod spec.
