"""Prometheus metric definitions for the backend API service."""

from __future__ import annotations

from prometheus_client import Counter, Gauge, Histogram

APP_INFO = Gauge(
    "cloudops_app_info",
    "Static application build and runtime metadata.",
    ["service", "version", "environment"],
)

HTTP_REQUESTS_TOTAL = Counter(
    "http_requests_total",
    "Total number of HTTP requests processed.",
    ["method", "endpoint", "status_code"],
)

HTTP_REQUEST_DURATION_SECONDS = Histogram(
    "http_request_duration_seconds",
    "HTTP request processing duration in seconds.",
    ["method", "endpoint"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1.0, 2.5, 5.0),
)

HTTP_REQUESTS_IN_PROGRESS = Gauge(
    "http_requests_in_progress",
    "Number of HTTP requests currently being processed.",
)

TASKS_TOTAL = Gauge(
    "cloudops_tasks_total",
    "Current count of tasks grouped by completion status.",
    ["status"],
)
