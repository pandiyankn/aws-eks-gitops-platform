#!/usr/bin/env python3
"""End-to-end HTTP smoke test for the CloudOps API.

Works against local uvicorn, Docker Compose, Kind port-forward, or EKS ALB.
Usage:
    python scripts/verify-app.py http://127.0.0.1:8000
"""

from __future__ import annotations

import json
import sys
import urllib.error
import urllib.request


def request(base_url: str, path: str, method: str = "GET", payload: dict | None = None) -> tuple[int, str, dict]:
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    headers = {"Content-Type": "application/json", "X-Request-ID": "smoke-test-001"}
    req = urllib.request.Request(f"{base_url.rstrip('/')}{path}", data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            return resp.status, resp.read().decode("utf-8"), dict(resp.headers)
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read().decode("utf-8"), dict(exc.headers)


def main() -> int:
    base_url = sys.argv[1] if len(sys.argv) > 1 else "http://127.0.0.1:8000"
    print(f"==> Running live HTTP smoke tests against {base_url}")

    status, body, _ = request(base_url, "/health")
    assert status == 200 and "alive" in body, f"/health failed: {status} {body}"
    print("[PASS] GET /health -> 200 alive")

    status, body, _ = request(base_url, "/ready")
    assert status == 200 and "ready" in body, f"/ready failed: {status} {body}"
    print("[PASS] GET /ready -> 200 ready")

    status, body, headers = request(base_url, "/api/v1/info")
    assert status == 200, f"/api/v1/info failed: {status} {body}"
    info = json.loads(body)
    assert headers.get("x-request-id", headers.get("X-Request-ID")) == "smoke-test-001"
    print(f"[PASS] GET /api/v1/info -> host={info['hostname']} version={info['version']}")

    status, body, _ = request(
        base_url,
        "/api/v1/tasks",
        method="POST",
        payload={"title": "Smoke test task", "description": "Created by verify-app.py", "category": "testing"},
    )
    assert status == 201, f"POST /api/v1/tasks failed: {status} {body}"
    task_id = json.loads(body)["id"]
    print(f"[PASS] POST /api/v1/tasks -> 201 id={task_id}")

    status, body, _ = request(base_url, f"/api/v1/tasks/{task_id}", method="PATCH", payload={"completed": True})
    assert status == 200 and json.loads(body)["completed"] is True
    print(f"[PASS] PATCH /api/v1/tasks/{task_id} -> 200 completed=True")

    status, _, _ = request(base_url, f"/api/v1/tasks/{task_id}", method="DELETE")
    assert status == 204
    print(f"[PASS] DELETE /api/v1/tasks/{task_id} -> 204 deleted")

    status, body, _ = request(base_url, "/api/v1/stress?seconds=1", method="POST")
    assert status == 403, f"Expected stress endpoint disabled (403), got {status}"
    print("[PASS] POST /api/v1/stress -> 403 (secure default disabled)")

    status, body, _ = request(base_url, "/api/v1/error-demo")
    assert status == 500, f"Expected 500 from error-demo, got {status}"
    print("[PASS] GET /api/v1/error-demo -> 500 simulated error logged")

    status, body, _ = request(base_url, "/metrics")
    assert status == 200 and "http_requests_total" in body and "cloudops_tasks_total" in body
    print("[PASS] GET /metrics -> 200 Prometheus series exposed")

    print("==> All live smoke tests PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
