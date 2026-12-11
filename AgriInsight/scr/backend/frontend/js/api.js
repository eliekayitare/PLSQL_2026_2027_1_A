/* Talks to the AgriInsight API and keeps the login token.
   The website is served by the API itself, so every address is relative ("/auth/token").
   If you open the pages from another server (for example Live Server on port 5500),
   set API_BASE below to "http://127.0.0.1:8000". */
const API_BASE = (location.port === "5500" || location.protocol === "file:") ? "http://127.0.0.1:8000" : "";

const Auth = {
  key: "agri.session",
  get() {
    try {
      const s = JSON.parse(localStorage.getItem(this.key) || "null");
      if (s && s.expires > Date.now()) return s;
    } catch (e) { /* ignore broken storage */ }
    return null;
  },
  save(tokenReply, username) {
    let expires = Date.now() + 55 * 60 * 1000;
    try {   // the token says when it expires (field "exp", in seconds)
      const part = tokenReply.access_token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
      expires = JSON.parse(atob(part)).exp * 1000 - 30 * 1000;
    } catch (e) { /* keep the default */ }
    const s = { token: tokenReply.access_token, role: tokenReply.role, fullName: tokenReply.full_name || username,
                username: username.toLowerCase(), expires };
    localStorage.setItem(this.key, JSON.stringify(s));
    return s;
  },
  clear() { localStorage.removeItem(this.key); },
  level(role) { return { GENERAL_USER: 1, DATA_OFFICER: 2, ADMINISTRATOR: 3 }[role] || 0; },
  can(min) { const s = this.get(); return !!s && this.level(s.role) >= this.level(min); },
  requireLogin() {
    const s = this.get();
    if (!s) { location.replace("login.html?next=" + encodeURIComponent(location.hash || "")); }
    return s;
  },
};

class ApiError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

async function api(path, { method = "GET", query, body, form, auth = true } = {}) {
  let url = API_BASE + path;
  if (query) {
    const q = new URLSearchParams();
    Object.entries(query).forEach(([k, v]) => { if (v !== null && v !== undefined && v !== "") q.append(k, v); });
    const qs = q.toString();
    if (qs) url += "?" + qs;
  }
  const headers = {};
  let payload;
  if (form) { payload = new URLSearchParams(form); headers["Content-Type"] = "application/x-www-form-urlencoded"; }
  else if (body !== undefined) { payload = JSON.stringify(body); headers["Content-Type"] = "application/json"; }
  if (auth) {
    const s = Auth.get();
    if (!s) { Auth.requireLogin(); throw new ApiError(401, "Not logged in"); }
    headers["Authorization"] = "Bearer " + s.token;
  }
  let res;
  try {
    res = await fetch(url, { method, headers, body: payload });
  } catch (e) {
    throw new ApiError(0, "Cannot reach the AgriInsight server. Is uvicorn running?");
  }
  if (res.status === 204) return null;
  let data = null;
  try { data = await res.json(); } catch (e) { /* not JSON */ }
  if (!res.ok) {
    let msg = data && data.detail ? data.detail : res.statusText;
    if (Array.isArray(msg)) msg = msg.map(d => (d.loc ? d.loc[d.loc.length - 1] + ": " : "") + d.msg).join("; ");
    if (res.status === 401 && auth) {
      Auth.clear();
      location.replace("login.html?expired=1");
    }
    throw new ApiError(res.status, msg);
  }
  return data;
}

/* small helpers used everywhere */
const $ = (sel, root = document) => root.querySelector(sel);
const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));
function esc(v) {
  return String(v === null || v === undefined ? "" : v)
    .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}
function toast(text, isError = false) {
  const t = document.createElement("div");
  t.className = "toast" + (isError ? " err" : "");
  t.textContent = text;
  document.body.appendChild(t);
  setTimeout(() => t.remove(), 3800);
}
