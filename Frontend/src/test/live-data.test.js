import { describe, expect, it } from "vitest";
import { createLiveData } from "../services/live-data";

describe("Oracle live data mapping", () => {
  it("aggregates recorded balances without inventing missing quantities", () => {
    const data = createLiveData({
      products: [
        { PRODUCT_ID: 1, PRODUCT_NO: "SKU-1", PRODUCT_DESCRIPTION: "Item one" },
        { PRODUCT_ID: 2, PRODUCT_NO: "SKU-2", PRODUCT_DESCRIPTION: "Item two" },
      ],
      balances: [
        { PRODUCT_ID: 1, QUANTITY_ON_HAND: 4 },
        { PRODUCT_ID: 1, QUANTITY_ON_HAND: 6 },
      ],
    });

    expect(data.products[0].quantity).toBe(10);
    expect(data.products[1].quantity).toBeNull();
    expect(data.metrics.reportedQuantity).toBe(10);
  });

  it("keeps only active alerts and maps movement direction", () => {
    const data = createLiveData({
      alerts: [
        { ALERT_ID: 1, ALERT_STATUS: "OPEN", ALERT_MESSAGE: "Low stock" },
        { ALERT_ID: 2, ALERT_STATUS: "RESOLVED", ALERT_MESSAGE: "Resolved" },
      ],
      movements: [
        {
          MOVEMENT_ID: 5,
          MOVEMENT_TYPE: "STOCK_OUT",
          MOVEMENT_DATE: "2026-11-30T12:00:00.000Z",
          QUANTITY: 3,
        },
      ],
    });

    expect(data.alerts.map((alert) => alert.id)).toEqual([1]);
    expect(data.movements[0].type).toBe("Stock Out");
    expect(data.movements[0].quantity).toBe(3);
  });
});
