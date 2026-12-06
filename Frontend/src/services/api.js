
const API_BASE_URL = (
  import.meta.env.VITE_API_BASE_URL || "http://localhost:5000/api"
).replace(/\/$/, "");

const TOKEN_KEY = "evolua_access_token";

export function getToken() {
  return localStorage.getItem(TOKEN_KEY);
}

export function saveToken(token) {
  localStorage.setItem(TOKEN_KEY, token);
}

export function clearToken() {
  localStorage.removeItem(TOKEN_KEY);
}

export async function apiRequest(endpoint, options = {}) {
  const token = getToken();

  const headers = {
    "Content-Type": "application/json",
    ...options.headers,
  };

  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  let response;

  try {
    response = await fetch(`${API_BASE_URL}${endpoint}`, {
      ...options,
      headers,
    });
  } catch {
    throw new Error(
      "Cannot connect to EVOLUA. Check that the backend server is running."
    );
  }

  let result;

  try {
    result = await response.json();
  } catch {
    throw new Error("The server returned an invalid response.");
  }

  if (!response.ok || result.success === false) {
    if (response.status === 401 && endpoint !== "/auth/login") {
      clearToken();
      window.dispatchEvent(new Event("evolua:unauthorized"));
    }

    throw new Error(result.message || "The request could not be completed.");
  }

  return result;
}

export async function loginRequest(username, password) {
  return apiRequest("/auth/login", {
    method: "POST",
    body: JSON.stringify({ username, password }),
  });
}

export async function getCurrentUser() {
  return apiRequest("/auth/me");
}

export async function readApiData(resource) {
  const result = await apiRequest(`/${resource}`);
  return result.data;
}

export async function listStockMovements(filters = {}) {
  const search = new URLSearchParams();

  for (const [key, value] of Object.entries(filters)) {
    if (value !== undefined && value !== null && value !== "") {
      search.set(key, String(value));
    }
  }

  const query = search.toString();
  return readApiData(`inventory/movements${query ? `?${query}` : ""}`);
}

export async function recordStockMovement(movement) {
  const result = await apiRequest("/inventory/movements", {
    method: "POST",
    body: JSON.stringify(movement),
  });

  return result.data;
}

export async function askInventoryQuestion(question, conversationId) {
  const result = await apiRequest("/chatbot/questions", {
    method: "POST",
    body: JSON.stringify(
      conversationId ? { question, conversationId } : { question },
    ),
  });

  return result.data;
}

export async function clearInventoryConversation(conversationId) {
  const result = await apiRequest(
    `/chatbot/conversations/${encodeURIComponent(conversationId)}`,
    { method: "DELETE" },
  );

  return result.data;
}

export async function listUsers() {
  const result = await apiRequest("/users");
  return result.data;
}

export async function listUserRoles() {
  const result = await apiRequest("/users/roles");
  return result.data;
}

export async function createUser(user) {
  const result = await apiRequest("/users", {
    method: "POST",
    body: JSON.stringify(user),
  });
  return result.data;
}

export async function updateUser(userId, changes) {
  const result = await apiRequest(`/users/${encodeURIComponent(userId)}`, {
    method: "PATCH",
    body: JSON.stringify(changes),
  });
  return result.data;
}

export async function listAuditLogs(limit = 500) {
  const result = await apiRequest(`/audit-logs?limit=${encodeURIComponent(limit)}`);
  return result.data;
}

export async function listStockThresholds() {
  const result = await apiRequest("/settings/thresholds");
  return result.data;
}

export async function saveStockThreshold(threshold) {
  const result = await apiRequest("/settings/thresholds", {
    method: "PUT",
    body: JSON.stringify(threshold),
  });
  return result.data;
}

export async function listSales(filters = {}) {
  const search = new URLSearchParams();

  for (const [key, value] of Object.entries(filters)) {
    if (value !== undefined && value !== null && value !== "") {
      search.set(key, String(value));
    }
  }

  const query = search.toString();
  return readApiData(`sales${query ? `?${query}` : ""}`);
}
