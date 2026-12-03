import { fireEvent, render, screen } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";

vi.mock("../services/api", () => ({
  apiRequest: vi.fn(),
  askInventoryQuestion: vi.fn(),
  readApiData: vi.fn(),
}));

import { askInventoryQuestion } from "../services/api";
import { ChatPendingPage } from "../components/evolua/OtherPages";

describe("EVOLUA chatbot page", () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it("submits a question and displays the grounded answer and source", async () => {
    askInventoryQuestion.mockResolvedValue({
      answer: "SKU-1 has 12 units recorded.",
      source: "Oracle stock balances",
    });

    render(<ChatPendingPage />);
    fireEvent.change(screen.getByRole("textbox", { name: "Ask about EVOLUA data" }), {
      target: { value: "How much SKU-1 stock is recorded?" },
    });
    fireEvent.submit(
      screen.getByRole("textbox", { name: "Ask about EVOLUA data" }).closest("form"),
    );

    expect(await screen.findByText("SKU-1 has 12 units recorded.")).toBeInTheDocument();
    expect(screen.getByText("Source: Oracle stock balances")).toBeInTheDocument();
    expect(askInventoryQuestion).toHaveBeenCalledWith("How much SKU-1 stock is recorded?");
    expect(screen.getByRole("textbox", { name: "Ask about EVOLUA data" })).toHaveValue("");
  });
});
