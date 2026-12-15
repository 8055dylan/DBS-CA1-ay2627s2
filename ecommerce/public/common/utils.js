// Shared front-end helpers used by the member pages.

// Redirect to login if there is no token; fill in the navbar username.
function requireLogin() {
  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return false;
  }
  const nameEl = document.getElementById("navUsername");
  if (nameEl) nameEl.textContent = localStorage.getItem("username") || "User";
  return true;
}

// fetch() wrapper: adds the JWT, sends/receives JSON and handles expired logins.
async function api(url, { method = "GET", body } = {}) {
  const headers = { Authorization: `Bearer ${localStorage.getItem("token")}` };
  if (body !== undefined) headers["Content-Type"] = "application/json";

  const res = await fetch(url, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });

  let data;
  try {
    data = await res.json();
  } catch {
    data = { success: false, message: `Unexpected server response (${res.status}).` };
  }

  // 401 = no token, 403 from the middleware = invalid/expired token
  if (res.status === 401 || (res.status === 403 && /token/i.test(data.message || ""))) {
    alert("Your session has expired. Please log in again.");
    logout();
  }
  return { ok: res.ok, status: res.status, data };
}

// Prevents stored XSS: user text is always escaped before going into innerHTML
function escapeHtml(value) {
  return String(value ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function formatDateTime(value) {
  if (!value) return "–";
  return new Date(value).toLocaleString("en-SG", {
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

function renderStars(rating) {
  const r = Math.round(Number(rating) || 0);
  return `<span class="stars" title="${r} out of 5">${"★".repeat(r)}${"☆".repeat(5 - r)}</span>`;
}

function showMessage(elOrId, msg, type = "error") {
  const el = typeof elOrId === "string" ? document.getElementById(elOrId) : elOrId;
  if (!el) return;
  el.textContent = msg;
  el.className = `message ${type}`;
  el.scrollIntoView({ behavior: "smooth", block: "nearest" });
}

function hideMessage(elOrId) {
  const el = typeof elOrId === "string" ? document.getElementById(elOrId) : elOrId;
  if (el) el.className = "message hidden";
}

function getQueryParam(name) {
  return new URLSearchParams(window.location.search).get(name);
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}
