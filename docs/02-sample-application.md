# Phase 2: Sample Microservices Application (FastAPI + Nginx Frontend)

> **Beginner Teaching Guide** — This phase builds a clean, production-inspired two-tier application designed specifically for DevOps automation, Kubernetes probes, autoscaling, structured logging, and Prometheus observability.

---

## 1. What Are We Doing in Phase 2?

We created two lightweight services inside `application/`:
1. **Backend REST API (`application/backend/`)** using **Python + FastAPI**:
   - CRUD REST API for platform tasks (`/api/v1/tasks`)
   - Runtime metadata endpoint (`/api/v1/info`) exposing pod hostname, version, environment, and uptime
   - Kubernetes probes: **liveness** (`/health`, `/healthz`) and **readiness** (`/ready`, `/readyz`)
   - Prometheus metrics endpoint (`/metrics`)
   - Structured JSON logging to `stdout` with request correlation IDs (`X-Request-ID`)
   - Environment-variable configuration (`app/config.py`) + `.env.example`
   - Controlled testing endpoints: `/api/v1/error-demo` (HTTP 500 for alert testing) and `/api/v1/stress` (disabled by default via `ENABLE_STRESS_ENDPOINT=false` for safe HPA load testing)
   - Automated `pytest` unit test suite (`tests/test_api.py`)
2. **Frontend Service (`application/frontend/public/`)** using clean static HTML/CSS/JS (served by Nginx in Phase 3):
   - Displays live backend health, version, environment, pod hostname, and uptime
   - Create, complete/reopen, and delete tasks via `fetch()`
   - Uses relative `/api` URLs via `config.js` so Kubernetes/Docker reverse proxying needs zero hardcoded IPs

---

## 2. Why Are We Doing It This Way?

- **DevOps focus over app bloat:** You don't need a heavy database to prove real EKS, GitOps, autoscaling, and observability workflows. An in-memory store lets pods boot instantly and makes scaling/recovery tests crystal clear.
- **Separate `requirements.txt` and `requirements-dev.txt`:** Test/lint tools (`pytest`, `ruff`, `httpx`) stay out of production Docker images, reducing image size and Trivy vulnerability findings.
- **Zero-hardcoded config:** Following the **12-Factor App** methodology, version, environment, CORS, log level, and feature flags come from environment variables (injected later via Kubernetes ConfigMaps/Helm values).

---

## 3. Where Do Companies Use These Patterns?

- **FastAPI + Uvicorn:** Widely used for Python microservices, ML inference APIs, and internal platform tools thanks to automatic OpenAPI docs (`/docs`) and Pydantic validation.
- **Structured JSON Logging:** Required in AWS CloudWatch Logs Insights, Grafana Loki, Datadog, and ELK so engineers can query `level="ERROR" AND request_id="..."` instead of grepping messy text.
- **`/health` vs `/ready` + `/metrics`:** Standard across almost every Kubernetes microservice deployed in production.

---

## 4. How It Works Internally

### A. Liveness vs. Readiness Probes
- **Liveness (`/health`):** Asks *"Is the process alive?"* If it fails repeatedly, Kubernetes **restarts the container**. Keep it fast and dependency-free.
- **Readiness (`/ready`):** Asks *"Can this pod serve traffic right now?"* If it returns HTTP `503`, Kubernetes **removes the pod IP from the Service endpoints** without restarting it.

### B. Avoiding Prometheus Cardinality Explosion
Look at `_resolve_route_label()` in `app/main.py`:
- Instead of recording `/api/v1/tasks/task-a1b2c3d4`, it records the route template `/api/v1/tasks/{task_id}`.
- Why? Every unique label value creates a brand-new time series in Prometheus memory. Dynamic IDs in labels can crash Prometheus under load!

### C. Request Correlation (`X-Request-ID`)
- Every request gets a unique `X-Request-ID` header (reusing the caller's header if provided).
- That ID is returned in the response **and** attached to every JSON log line, making debugging across microservices effortless.

---

## 5. Exact Commands to Execute

Run from the workspace root (`devops project 2027`):

```powershell
# 1. Move to backend directory
cd application/backend

# 2. Create an isolated Python virtual environment
python -m venv .venv

# 3. Activate virtual environment (PowerShell)
.\.venv\Scripts\Activate.ps1

# 4. Install runtime + dev dependencies
pip install -r requirements-dev.txt

# 5. Run code linter (Ruff)
ruff check app tests

# 6. Run automated unit tests
pytest -v

# 7. Run the backend locally (optional manual test)
uvicorn app.main:app --reload --port 8000
```

In a second terminal, test the endpoints:
```powershell
curl http://127.0.0.1:8000/health
curl http://127.0.0.1:8000/api/v1/info
curl http://127.0.0.1:8000/api/v1/tasks
curl http://127.0.0.1:8000/metrics
```

---

## 6. Important Command Options Explained

- `python -m venv .venv`: Creates an isolated folder of Python packages so project dependencies never conflict with global Python.
- `pip install -r requirements-dev.txt`: Installs pinned versions (`==`) for reproducible builds across laptops and GitHub Actions CI.
- `pytest -v`: Runs tests in verbose mode showing every individual test function name and PASS/FAIL result.
- `uvicorn app.main:app --reload --port 8000`: Starts the ASGI server pointing to the `app` object inside `app/main.py`; `--reload` restarts automatically when code changes (never use `--reload` in production Docker images!).

---

## 7. Key Configuration Files Explained

| File | Purpose |
| :--- | :--- |
| [requirements.txt](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/application/backend/requirements.txt) | Pinned production dependencies only |
| [requirements-dev.txt](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/application/backend/requirements-dev.txt) | Includes `-r requirements.txt` plus `pytest`, `httpx`, `ruff` |
| [config.py](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/application/backend/app/config.py) | Parses environment variables into an immutable `Settings` dataclass |
| [logging_config.py](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/application/backend/app/logging_config.py) | Outputs single-line JSON logs to `stdout` |
| [metrics.py](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/application/backend/app/metrics.py) | Defines Prometheus Counter, Histogram, and Gauge metrics |
| [main.py](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/application/backend/app/main.py) | App factory, middleware, probes, metrics, CRUD routes |
| [config.js](file:///c:/Users/Abubucker%20Siddique/Downloads/devops%20project%202027/application/frontend/public/config.js) | Frontend runtime config (overridable via Kubernetes ConfigMap) |

---

## 8. Expected Outputs

- `ruff check app tests` → `All checks passed!`
- `pytest -v` → `11 passed` covering root metadata, probes, 503 readiness, CRUD lifecycle, validation, `X-Request-ID`, Prometheus metrics, 500 error handling, disabled stress endpoint, and JSON log formatting.

---

## 9. Common Beginner Errors & Solutions

| Error | Cause | Solution |
| :--- | :--- | :--- |
| `Activate.ps1 cannot be loaded because running scripts is disabled` | PowerShell execution policy | Run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` or invoke `.\.venv\Scripts\pytest.exe` directly |
| `ModuleNotFoundError: No module named 'app'` | Running `pytest` outside `application/backend` | `cd application/backend` first, or run `python -m pytest` |
| `httpx` missing error in `TestClient` | Only installed `requirements.txt` | Install `requirements-dev.txt` for running unit tests |
| Browser CORS error when opening `index.html` via `file://` | Frontend and backend on different origins | In Phase 3, Nginx serves frontend and proxies `/api` on the **same origin** |

---

## 10. Interview Questions & Answers (Phase 2)

**Q1: What is the difference between a Kubernetes liveness probe and a readiness probe?**
> *Answer:* A **liveness probe** checks if the application process is stuck or dead; failing it triggers a container **restart**. A **readiness probe** checks if the app is ready to accept traffic (e.g., warmup finished or dependencies reachable); failing it temporarily **removes the pod from the Service's load-balancing endpoints** without restarting it.

**Q2: Why shouldn't you put user IDs or task IDs as Prometheus metric labels?**
> *Answer:* That causes **high cardinality**. Prometheus creates a separate time series for every unique label combination. Unbounded values like UUIDs or task IDs rapidly consume RAM/disk and degrade query performance. Always normalize labels to route templates like `/api/v1/tasks/{task_id}`.

**Q3: Why output structured JSON logs to `stdout` instead of writing to a log file inside the container?**
> *Answer:* Containers are ephemeral — if a pod crashes or gets deleted, files inside its filesystem vanish. Writing JSON logs to `stdout` lets the container runtime and cluster log agents (Fluent Bit / CloudWatch Agent) collect, parse, index, and alert on structured fields reliably.

**Q4: Why separate `requirements.txt` from `requirements-dev.txt`?**
> *Answer:* Production containers should contain only what is needed to run the app. Excluding test/lint libraries shrinks image size, speeds up pull/scale times in EKS, and reduces the number of CVEs flagged by Trivy.

**Q5: Why does our frontend use `textContent` instead of `innerHTML` when rendering tasks?**
> *Answer:* Using `innerHTML` with untrusted API data exposes the app to **Cross-Site Scripting (XSS)** attacks if a malicious task title contains `<script>` tags. Using `document.createElement()` and `textContent` safely escapes all text.
