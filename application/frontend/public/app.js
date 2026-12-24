(() => {
  const apiBase = (window.__APP_CONFIG__ && window.__APP_CONFIG__.API_BASE_URL) || "";

  const statusBadge = document.getElementById("status-badge");
  const errorBanner = document.getElementById("error-banner");
  const taskList = document.getElementById("task-list");
  const taskCount = document.getElementById("task-count");
  const taskForm = document.getElementById("task-form");
  const refreshBtn = document.getElementById("refresh-btn");
  const metricsLink = document.getElementById("metrics-link");
  const docsLink = document.getElementById("docs-link");

  metricsLink.href = `${apiBase}/metrics`;
  docsLink.href = `${apiBase}/docs`;

  function showError(message) {
    errorBanner.textContent = message;
    errorBanner.classList.remove("hidden");
  }

  function clearError() {
    errorBanner.textContent = "";
    errorBanner.classList.add("hidden");
  }

  function setStatus(ok, label) {
    statusBadge.textContent = label;
    statusBadge.className = `badge ${ok ? "badge-ok" : "badge-error"}`;
  }

  function formatUptime(seconds) {
    if (seconds < 60) return `${Math.floor(seconds)}s`;
    if (seconds < 3600) return `${Math.floor(seconds / 60)}m ${Math.floor(seconds % 60)}s`;
    return `${Math.floor(seconds / 3600)}h ${Math.floor((seconds % 3600) / 60)}m`;
  }

  async function apiRequest(path, options = {}) {
    const response = await fetch(`${apiBase}${path}`, {
      headers: { "Content-Type": "application/json", ...(options.headers || {}) },
      ...options,
    });
    if (!response.ok) {
      let detail = `HTTP ${response.status}`;
      try {
        const body = await response.json();
        if (body && body.detail) detail = body.detail;
      } catch {
        // ignore JSON parse failure on non-JSON error responses
      }
      throw new Error(detail);
    }
    if (response.status === 204) return null;
    return response.json();
  }

  async function loadInfo() {
    const info = await apiRequest("/api/v1/info");
    document.getElementById("meta-service").textContent = info.service;
    document.getElementById("meta-version").textContent = info.version;
    document.getElementById("meta-env").textContent = info.environment;
    document.getElementById("meta-host").textContent = info.hostname;
    document.getElementById("meta-uptime").textContent = formatUptime(info.uptime_seconds);
    setStatus(true, "API Healthy");
  }

  function renderTasks(tasks) {
    // Use DOM APIs with textContent (never innerHTML) to prevent XSS.
    taskList.innerHTML = "";
    taskCount.textContent = `${tasks.length} ${tasks.length === 1 ? "task" : "tasks"}`;

    if (tasks.length === 0) {
      const empty = document.createElement("li");
      empty.className = "task-desc";
      empty.textContent = "No tasks yet. Create your first deployment task on the left.";
      taskList.appendChild(empty);
      return;
    }

    tasks.forEach((task) => {
      const item = document.createElement("li");
      item.className = `task-item${task.completed ? " completed" : ""}`;

      const content = document.createElement("div");

      const title = document.createElement("div");
      title.className = "task-title";
      title.textContent = task.title;
      content.appendChild(title);

      if (task.description) {
        const desc = document.createElement("div");
        desc.className = "task-desc";
        desc.textContent = task.description;
        content.appendChild(desc);
      }

      const meta = document.createElement("div");
      meta.className = "task-meta";
      meta.textContent = `${task.category} • ${task.id}`;
      content.appendChild(meta);

      const actions = document.createElement("div");
      actions.className = "task-actions";

      const toggleBtn = document.createElement("button");
      toggleBtn.type = "button";
      toggleBtn.className = "btn btn-ghost btn-sm";
      toggleBtn.textContent = task.completed ? "Reopen" : "Complete";
      toggleBtn.addEventListener("click", () => toggleTask(task.id, !task.completed));

      const deleteBtn = document.createElement("button");
      deleteBtn.type = "button";
      deleteBtn.className = "btn btn-danger btn-sm";
      deleteBtn.textContent = "Delete";
      deleteBtn.addEventListener("click", () => deleteTask(task.id));

      actions.appendChild(toggleBtn);
      actions.appendChild(deleteBtn);

      item.appendChild(content);
      item.appendChild(actions);
      taskList.appendChild(item);
    });
  }

  async function loadTasks() {
    const tasks = await apiRequest("/api/v1/tasks");
    renderTasks(tasks);
  }

  async function refreshAll() {
    clearError();
    try {
      await Promise.all([loadInfo(), loadTasks()]);
    } catch (err) {
      setStatus(false, "API Unreachable");
      showError(`Could not reach backend API: ${err.message}`);
    }
  }

  async function toggleTask(taskId, completed) {
    clearError();
    try {
      await apiRequest(`/api/v1/tasks/${encodeURIComponent(taskId)}`, {
        method: "PATCH",
        body: JSON.stringify({ completed }),
      });
      await loadTasks();
    } catch (err) {
      showError(`Failed to update task: ${err.message}`);
    }
  }

  async function deleteTask(taskId) {
    clearError();
    try {
      await apiRequest(`/api/v1/tasks/${encodeURIComponent(taskId)}`, { method: "DELETE" });
      await loadTasks();
    } catch (err) {
      showError(`Failed to delete task: ${err.message}`);
    }
  }

  taskForm.addEventListener("submit", async (event) => {
    event.preventDefault();
    clearError();
    const title = document.getElementById("title-input").value.trim();
    const description = document.getElementById("desc-input").value.trim();
    const category = document.getElementById("category-input").value;
    if (!title) return;

    try {
      await apiRequest("/api/v1/tasks", {
        method: "POST",
        body: JSON.stringify({ title, description, category }),
      });
      taskForm.reset();
      await loadTasks();
    } catch (err) {
      showError(`Failed to create task: ${err.message}`);
    }
  });

  refreshBtn.addEventListener("click", refreshAll);
  refreshAll();
})();
