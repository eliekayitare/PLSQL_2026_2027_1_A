import { fireEvent, render, screen, waitFor, within } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";

vi.mock("../services/api", () => ({
  listSales: vi.fn(),
}));

import { listSales } from "../services/api";
import { SalesPage } from "../components/evolua/BusinessPages";

describe("Sales page", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("displays actual backend sales rows and sends database filters", async () => {
    listSales.mockResolvedValue({
      records: [
        {
          SALE_ID: 21,
          PRODUCT_NO: "PROD-100044",
          PRODUCT_DESCRIPTION: "Storage Item",
          STORE_CODE: "STR-1350",
          CHANNEL_NAME: "Retail",
          SALES_TYPE: "SALE",
          QTY_SOLD: 2,
          SALES_AMOUNT: 31.5,
          NUMBER_OF_TRANSACTIONS: 1,
          TRANSACTION_DATE: "2026-01-15T00:00:00.000Z",
        },
      ],
      summary: {
        RECORD_COUNT: 1,
        NET_SALES: 31.5,
        NET_QUANTITY: 2,
        TRANSACTION_COUNT: 1,
      },
    });

    render(<SalesPage />);
    expect(await screen.findByText("PROD-100044")).toBeInTheDocument();
    expect(
      within(screen.getByRole("table")).getByText("31.5"),
    ).toBeInTheDocument();
    expect(screen.queryByText("ORACLE DATA")).not.toBeInTheDocument();

    fireEvent.change(screen.getByLabelText("Product or product number"), {
      target: { value: "PROD-100044" },
    });
    fireEvent.change(screen.getByLabelText("Store code"), {
      target: { value: "STR-1350" },
    });
    fireEvent.click(screen.getByRole("button", { name: "Search" }));

    await waitFor(() => {
      expect(listSales).toHaveBeenLastCalledWith({
        productTerm: "PROD-100044",
        storeCode: "STR-1350",
        startDate: "",
        endDate: "",
        limit: 100,
      });
    });
  });
});
