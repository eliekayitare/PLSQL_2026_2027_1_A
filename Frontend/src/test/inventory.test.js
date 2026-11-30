import { describe, expect, it } from "vitest";
import { applyStockMovement, stockStatus, inventorySummary } from "../services/inventory";
const products = [{ id: 1, quantity: 8, reorder: 5, price: 10 }];
describe("Inventory rules", () => {
  it("prevents negative stock", () => {
    expect(() => applyStockMovement(products, 1, "Stock Out", 9)).toThrow(
      "Stock cannot be negative",
    );
    expect(products[0].quantity).toBe(8);
  });
  it("allows exactly zero stock", () => {
    const next = applyStockMovement(products, 1, "Stock Out", 8);
    expect(next[0].quantity).toBe(0);
    expect(stockStatus(next[0])).toBe("Out of stock");
  });
  it("identifies low stock at reorder level", () => {
    expect(stockStatus({ quantity: 5, reorder: 5 })).toBe("Low stock");
    expect(stockStatus({ quantity: 6, reorder: 5 })).toBe("In stock");
  });
  it("rejects fractional stock quantities", () => {
    expect(() => applyStockMovement(products, 1, "Stock In", 1.5)).toThrow("whole-number");
  });
  it("stock in increases inventory without mutating the original", () => {
    expect(applyStockMovement(products, 1, "Stock In", 4)[0].quantity).toBe(12);
    expect(products[0].quantity).toBe(8);
  });
  it("calculates inventory value from actual demo quantities", () => {
    expect(inventorySummary(products).value).toBe(80);
  });
});
