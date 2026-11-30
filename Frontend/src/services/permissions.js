// Demo interface capabilities only. These do not authenticate or authorize server requests.
export function canManageCatalog(role) {
  return role === "Administrator" || role === "Inventory Manager";
}
export function canManageWorkspace(role) {
  return role === "Administrator";
}
