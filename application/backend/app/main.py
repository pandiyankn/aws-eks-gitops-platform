"""CloudOps sample backend microservice built with FastAPI."""

from __future__ import annotations

import logging
import math
import os
import socket
import threading
import time
import uuid
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from typing import Any

from fastapi import FastAPI, HTTPException, Query, Request, Response, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from prometheus_client import CONTENT_TYPE_LATEST, generate_latest
from pydantic import BaseModel, Field

from app.config import Settings, get_settings
from app.logging_config import configure_logging
from app.metrics import (
    APP_INFO,
    HTTP_REQUEST_DURATION_SECONDS,
    HTTP_REQUESTS_IN_PROGRESS,
    HTTP_REQUESTS_TOTAL,
    TASKS_TOTAL,
)

logger = logging.getLogger("cloudops.api")


class TaskCreate(BaseModel):
    """Request schema for creating a task."""

    title: str = Field(..., min_length=1, max_length=120, examples=["Configure Argo CD sync"])
    description: str = Field(default="", max_length=500, examples=["Enable auto-prune and self-heal"])
    category: str = Field(default="devops", min_length=1, max_length=40, examples=["gitops"])


class TaskUpdate(BaseModel):
    """Request schema for updating an existing task."""

    title: str | None = Field(default=None, min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=500)
    category: str | None = Field(default=None, min_length=1, max_length=40)
    completed: bool | None = None


class Task(BaseModel):
    """Response schema representing a task item."""

    id: str
    title: str
    description: str
    category: str
    completed: bool
    created_at: str
    updated_at: str


class InMemoryTaskStore:
    """Thread-safe in-memory task repository for demonstration purposes."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._tasks: dict[str, Task] = {}
        self.reset_seed_data()

    def reset_seed_data(self) -> None:
        """Populate initial sample DevOps tasks and synchronize Prometheus gauges."""
        now = datetime.now(timezone.utc).isoformat()
        seeds = [
            Task(
                id="task-101",
                title="Containerize FastAPI backend with multi-stage Dockerfile",
                description="Run as non-root user and minimize image attack surface.",
                category="docker",
                completed=True,
                created_at=now,
                updated_at=now,
            ),
            Task(
                id="task-102",
                title="Provision EKS cluster with Terraform modules",
                description="Keep NAT gateway optional to control lab costs.",
                category="terraform",
                completed=False,
                created_at=now,
                updated_at=now,
            ),
            Task(
                id="task-103",
                title="Configure GitHub Actions OIDC and Trivy scan",
                description="Eliminate static AWS access keys in CI secrets.",
                category="security",
                completed=False,
                created_at=now,
                updated_at=now,
            ),
        ]
        with self._lock:
            self._tasks = {task.id: task for task in seeds}
            self._sync_metrics_unlocked()

    def _sync_metrics_unlocked(self) -> None:
        completed_count = sum(1 for task in self._tasks.values() if task.completed)
        pending_count = len(self._tasks) - completed_count
        TASKS_TOTAL.labels(status="completed").set(completed_count)
        TASKS_TOTAL.labels(status="pending").set(pending_count)

    def list_tasks(self, completed: bool | None = None) -> list[Task]:
        with self._lock:
            tasks = list(self._tasks.values())
        if completed is not None:
            tasks = [task for task in tasks if task.completed == completed]
        return tasks

    def get_task(self, task_id: str) -> Task | None:
        with self._lock:
            return self._tasks.get(task_id)

    def create_task(self, payload: TaskCreate) -> Task:
        now = datetime.now(timezone.utc).isoformat()
        task = Task(
            id=f"task-{uuid.uuid4().hex[:8]}",
            title=payload.title.strip(),
            description=payload.description.strip(),
            category=payload.category.strip().lower(),
            completed=False,
            created_at=now,
            updated_at=now,
        )
        with self._lock:
            self._tasks[task.id] = task
            self._sync_metrics_unlocked()
        return task

    def update_task(self, task_id: str, payload: TaskUpdate) -> Task | None:
        with self._lock:
            existing = self._tasks.get(task_id)
            if existing is None:
                return None
            updated = existing.model_copy(
                update={
                    "title": payload.title.strip() if payload.title is not None else existing.title,
                    "description": (
                        payload.description.strip()
                        if payload.description is not None
                        else existing.description
                    ),
                    "category": (
                        payload.category.strip().lower()
                        if payload.category is not None
                        else existing.category
                    ),
                    "completed": (
                        payload.completed if payload.completed is not None else existing.completed
                    ),
                    "updated_at": datetime.now(timezone.utc).isoformat(),
                }
            )
            self._tasks[task_id] = updated
            self._sync_metrics_unlocked()
            return updated

    def delete_task(self, task_id: str) -> bool:
        with self._lock:
            if task_id not in self._tasks:
                return False
            del self._tasks[task_id]
            self._sync_metrics_unlocked()
            return True


def _resolve_route_label(request: Request) -> str:
    """Use matched route template to prevent high-cardinality Prometheus labels."""
    route = request.scope.get("route")
    if route is not None and getattr(route, "path", None):
        return str(route.path)
    return request.url.path


def create_app(settings: Settings | None = None) -> FastAPI:
    """Application factory so tests and runtime can inject settings cleanly."""
    cfg = settings or get_settings()
    configure_logging(
        service=cfg.app_name,
        environment=cfg.environment,
        version=cfg.app_version,
        level=cfg.log_level,
    )

    store = InMemoryTaskStore()

    @asynccontextmanager
    async def lifespan(application: FastAPI):
        application.state.started_at = time.time()
        application.state.ready = True
        APP_INFO.labels(
            service=cfg.app_name,
            version=cfg.app_version,
            environment=cfg.environment,
        ).set(1)
        logger.info(
            "service_started",
            extra={
                "port": cfg.port,
                "hostname": os.getenv("HOSTNAME", socket.gethostname()),
            },
        )
        yield
        application.state.ready = False
        logger.info("service_stopping")

    application = FastAPI(
        title="CloudOps GitOps Demo API",
        description="Lightweight microservice demonstrating DevOps CI/CD, GitOps, and observability.",
        version=cfg.app_version,
        lifespan=lifespan,
    )
    application.state.settings = cfg
    application.state.store = store
    application.state.started_at = time.time()
    application.state.ready = True

    application.add_middleware(
        CORSMiddleware,
        allow_origins=cfg.cors_origins,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Content-Type", "X-Request-ID"],
    )

    @application.middleware("http")
    async def observe_requests(request: Request, call_next):
        request_id = request.headers.get("X-Request-ID") or uuid.uuid4().hex
        start = time.perf_counter()
        HTTP_REQUESTS_IN_PROGRESS.inc()
        status_code = 500
        try:
            response = await call_next(request)
            status_code = response.status_code
            response.headers["X-Request-ID"] = request_id
            return response
        except Exception:
            logger.exception(
                "unhandled_exception",
                extra={
                    "request_id": request_id,
                    "method": request.method,
                    "path": request.url.path,
                },
            )
            return JSONResponse(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                content={"detail": "Internal server error", "request_id": request_id},
                headers={"X-Request-ID": request_id},
            )
        finally:
            duration = time.perf_counter() - start
            endpoint = _resolve_route_label(request)
            HTTP_REQUESTS_IN_PROGRESS.dec()
            HTTP_REQUESTS_TOTAL.labels(
                method=request.method,
                endpoint=endpoint,
                status_code=str(status_code),
            ).inc()
            HTTP_REQUEST_DURATION_SECONDS.labels(
                method=request.method,
                endpoint=endpoint,
            ).observe(duration)

            if endpoint not in {"/metrics", "/health", "/healthz", "/ready", "/readyz"}:
                logger.info(
                    "http_request_completed",
                    extra={
                        "request_id": request_id,
                        "method": request.method,
                        "path": request.url.path,
                        "endpoint": endpoint,
                        "status_code": status_code,
                        "duration_ms": round(duration * 1000, 2),
                    },
                )

    @application.get("/", tags=["meta"])
    def root() -> dict[str, Any]:
        return {
            "service": cfg.app_name,
            "version": cfg.app_version,
            "environment": cfg.environment,
            "docs": "/docs",
            "health": "/health",
            "ready": "/ready",
            "metrics": "/metrics",
        }

    @application.get("/health", tags=["probes"])
    @application.get("/healthz", tags=["probes"])
    def liveness() -> dict[str, str]:
        """Kubernetes liveness probe: verifies process is responsive."""
        return {"status": "alive", "service": cfg.app_name}

    @application.get("/ready", tags=["probes"])
    @application.get("/readyz", tags=["probes"])
    def readiness(response: Response) -> dict[str, str]:
        """Kubernetes readiness probe: verifies pod can accept traffic."""
        if not application.state.ready:
            response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
            return {"status": "not_ready", "service": cfg.app_name}
        return {"status": "ready", "service": cfg.app_name}

    @application.get("/metrics", tags=["observability"])
    def metrics() -> Response:
        """Expose Prometheus metrics in text exposition format."""
        return Response(content=generate_latest(), media_type=CONTENT_TYPE_LATEST)

    @application.get("/api/v1/info", tags=["meta"])
    def service_info() -> dict[str, Any]:
        uptime = round(max(0.0, time.time() - application.state.started_at), 2)
        return {
            "service": cfg.app_name,
            "version": cfg.app_version,
            "environment": cfg.environment,
            "hostname": os.getenv("HOSTNAME", socket.gethostname()),
            "uptime_seconds": uptime,
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "stress_endpoint_enabled": cfg.enable_stress_endpoint,
        }

    @application.get("/api/v1/tasks", response_model=list[Task], tags=["tasks"])
    def list_tasks(completed: bool | None = Query(default=None)) -> list[Task]:
        return store.list_tasks(completed=completed)

    @application.get("/api/v1/tasks/{task_id}", response_model=Task, tags=["tasks"])
    def get_task(task_id: str) -> Task:
        task = store.get_task(task_id)
        if task is None:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Task not found")
        return task

    @application.post(
        "/api/v1/tasks",
        response_model=Task,
        status_code=status.HTTP_201_CREATED,
        tags=["tasks"],
    )
    def create_task(payload: TaskCreate) -> Task:
        task = store.create_task(payload)
        logger.info("task_created", extra={"task_id": task.id, "category": task.category})
        return task

    @application.patch("/api/v1/tasks/{task_id}", response_model=Task, tags=["tasks"])
    def update_task(task_id: str, payload: TaskUpdate) -> Task:
        task = store.update_task(task_id, payload)
        if task is None:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Task not found")
        logger.info("task_updated", extra={"task_id": task.id, "completed": task.completed})
        return task

    @application.delete(
        "/api/v1/tasks/{task_id}",
        status_code=status.HTTP_204_NO_CONTENT,
        tags=["tasks"],
    )
    def delete_task(task_id: str) -> Response:
        deleted = store.delete_task(task_id)
        if not deleted:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Task not found")
        logger.info("task_deleted", extra={"task_id": task_id})
        return Response(status_code=status.HTTP_204_NO_CONTENT)

    @application.get("/api/v1/error-demo", tags=["testing"])
    def error_demo() -> None:
        """Intentional 500 endpoint for verifying error metrics and Alertmanager alerts."""
        raise RuntimeError("Simulated backend failure for observability alert test")

    @application.post("/api/v1/stress", tags=["testing"])
    def cpu_stress(seconds: int = Query(default=2, ge=1, le=10)) -> dict[str, Any]:
        """Bounded CPU load generator (disabled unless ENABLE_STRESS_ENDPOINT=true)."""
        if not cfg.enable_stress_endpoint:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Stress endpoint is disabled. Set ENABLE_STRESS_ENDPOINT=true only in lab tests.",
            )
        end_time = time.monotonic() + seconds
        accumulator = 0.0
        while time.monotonic() < end_time:
            accumulator += math.sqrt(12345.6789)
        logger.warning("cpu_stress_completed", extra={"seconds": seconds})
        return {"status": "completed", "seconds": seconds, "checksum": round(accumulator % 1000, 2)}

    return application


app = create_app()
