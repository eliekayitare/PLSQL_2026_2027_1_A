import { describe, expect, it } from "vitest";
import { canManageCatalog, canManageWorkspace } from "../services/permissions";
describe("Demo role capabilities", () => {
  it("Administrator can manage catalog and workspace", () => {
    expect(canManageCatalog("Administrator")).toBe(true);
    expect(canManageWorkspace("Administrator")).toBe(true);
  });
  it("Inventory Manager can manage catalog but not workspace", () => {
    expect(canManageCatalog("Inventory Manager")).toBe(true);
    expect(canManageWorkspace("Inventory Manager")).toBe(false);
  });
  it("Stock Clerk cannot manage catalog or workspace", () => {
    expect(canManageCatalog("Stock Clerk")).toBe(false);
    expect(canManageWorkspace("Stock Clerk")).toBe(false);
  });
});
