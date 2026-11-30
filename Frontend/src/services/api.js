// Future FastAPI integration: provide a public API URL, never Oracle credentials.
// All current inventory screens use demo data; this service is not called yet.
export async function readApiData(baseUrl, resource) {
  const response = await fetch(`${baseUrl}/${resource}`);
  if (!response.ok) throw new Error("The inventory service is unavailable.");
  return response.json();
}
// Chat must use a restricted read-only backend endpoint, not generated SQL.
export async function askInventoryQuestion(baseUrl, question) {
  const response = await fetch(`${baseUrl}/inventory/questions`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ question }),
  });
  if (!response.ok)
    throw new Error("Database information is unavailable. No result has been inferred.");
  return response.json();
}
