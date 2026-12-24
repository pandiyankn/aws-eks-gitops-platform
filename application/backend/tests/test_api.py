"""Automated unit tests for the CloudOps FastAPI backend."""

from __future__ import annotations

import json
import logging

from fastapi.testclient import TestClient

from app.config import Settings
from app.logging_config import JsonFormatter
from app.main import create_app


def _make_client(enable_stress: bool = False) -> TestClient:
    settings = Settings(
        app_name="cloudops-backend-test",
        app_version="1.2.3",
        environment="test",
        log_level="INFO",
        enable_stress_endpoint=enable_stress,
    )
    return TestClient(create_app(settings))


def test_root_returns_metadata() -> None:
    with _make_client() as client:
        response = client.get("/")
        assert response.status_code == 200
        body = response.json()
        assert body["service"] == "cloudops-backend-test"
        assert body["version"] == "1.2.3"
        assert body["environment"] == "test"
        assert body["health"] == "/health"
        assert body["metrics"] == "/metrics"


def test_liveness_probes() -> None:
    with _make_client() as client:
        for path in ("/health", "/healthz"):
            response = client.get(path)
            assert response.status_code == 200
            assert response.json()["status"] == "alive"


def test_readiness_probe_healthy_and_unready() -> None:
    app = create_app(Settings(app_name="cloudops-test", app_version="1.0.0", environment="test"))
    with TestClient(app) as client:
        ok = client.get("/ready")
        assert ok.status_code == 200
        assert ok.json()["status"] == "ready"

        app.state.ready = False
        degraded = client.get("/readyz")
        assert degraded.status_code == 503
        assert degraded.json()["status"] == "not_ready"


def test_service_info_contains_runtime_details() -> None:
    with _make_client() as client:
        response = client.get("/api/v1/info")
        assert response.status_code == 200
        body = response.json()
        assert body["service"] == "cloudops-backend-test"
        assert body["version"] == "1.2.3"
        assert body["hostname"]
        assert body["uptime_seconds"] >= 0
        assert body["stress_endpoint_enabled"] is False


def test_task_crud_lifecycle() -> None:
    with _make_client() as client:
        initial = client.get("/api/v1/tasks")
        assert initial.status_code == 200
        assert len(initial.json()) == 3

        created = client.post(
            "/api/v1/tasks",
            json={
                "title": "Verify Helm chart linting",
                "description": "Run helm lint and template before Argo CD sync.",
                "category": "helm",
            },
        )
        assert created.status_code == 201
        task = created.json()
        task_id = task["id"]
        assert task["completed"] is False
        assert task["category"] == "helm"

        fetched = client.get(f"/api/v1/tasks/{task_id}")
        assert fetched.status_code == 200
        assert fetched.json()["title"] == "Verify Helm chart linting"

        updated = client.patch(f"/api/v1/tasks/{task_id}", json={"completed": True})
        assert updated.status_code == 200
        assert updated.json()["completed"] is True

        completed_only = client.get("/api/v1/tasks?completed=true")
        assert completed_only.status_code == 200
        assert any(item["id"] == task_id for item in completed_only.json())

        deleted = client.delete(f"/api/v1/tasks/{task_id}")
        assert deleted.status_code == 204

        missing = client.get(f"/api/v1/tasks/{task_id}")
        assert missing.status_code == 404


def test_task_validation_rejects_empty_title() -> None:
    with _make_client() as client:
        response = client.post("/api/v1/tasks", json={"title": "", "category": "devops"})
        assert response.status_code == 422


def test_request_id_header_propagation() -> None:
    with _make_client() as client:
        response = client.get("/api/v1/info", headers={"X-Request-ID": "trace-abc-123"})
        assert response.status_code == 200
        assert response.headers["X-Request-ID"] == "trace-abc-123"


def test_metrics_endpoint_exposes_prometheus_series() -> None:
    with _make_client() as client:
        client.get("/api/v1/tasks")
        response = client.get("/metrics")
        assert response.status_code == 200
        text = response.text
        assert "http_requests_total" in text
        assert "http_request_duration_seconds" in text
        assert "cloudops_tasks_total" in text
        assert "cloudops_app_info" in text


def test_error_demo_returns_500_with_request_id() -> None:
    with _make_client() as client:
        response = client.get("/api/v1/error-demo")
        assert response.status_code == 500
        body = response.json()
        assert body["detail"] == "Internal server error"
        assert "request_id" in body


def test_stress_endpoint_disabled_by_default() -> None:
    with _make_client(enable_stress=False) as client:
        response = client.post("/api/v1/stress?seconds=1")
        assert response.status_code == 403


def test_json_formatter_outputs_valid_json() -> None:
    formatter = JsonFormatter(service="demo", environment="test", version="1.0.0")
    record = logging.LogRecord(
        name="cloudops.test",
        level=logging.INFO,
        pathname=__file__,
        lineno=10,
        msg="hello structured logs",
        args=(),
        exc_info=None,
    )
    record.task_id = "task-999"
    parsed = json.loads(formatter.format(record))
    assert parsed["service"] == "demo"
    assert parsed["environment"] == "test"
    assert parsed["version"] == "1.0.0"
    assert parsed["message"] == "hello structured logs"
    assert parsed["task_id"] == "task-999"
