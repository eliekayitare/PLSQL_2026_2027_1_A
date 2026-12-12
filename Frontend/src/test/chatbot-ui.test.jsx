import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";

vi.mock("../services/api", () => ({
  apiRequest: vi.fn(),
  askInventoryQuestion: vi.fn(),
  clearInventoryConversation: vi.fn(),
  readApiData: vi.fn(),
}));

vi.mock("../components/evolua/AuthProvider", () => ({
  useAuth: () => ({ user: { userId: 31 } }),
}));

vi.mock("../components/evolua/InventoryProvider", () => ({
  useInventory: () => ({ refreshLiveData: vi.fn() }),
}));

import {
  askInventoryQuestion,
  clearInventoryConversation,
} from "../services/api";
import { ChatPendingPage } from "../components/evolua/OtherPages";

function submitQuestion(question) {
  const input = screen.getByRole("textbox", { name: "Ask about EVOLUA data" });
  fireEvent.change(input, { target: { value: question } });
  fireEvent.submit(input.closest("form"));
}

describe("EVOLUA chatbot page", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    sessionStorage.clear();
  });

  it("displays the exact Oracle message and actual returned records", async () => {
    askInventoryQuestion.mockResolvedValue({
      status: "OK",
      message: "PL/SQL message: exactly 1 record was found.",
      records: [{ PRODUCT_NO: "SKU-42", QUANTITY_ON_HAND: 12 }],
      conversationId: "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94",
    });

    render(<ChatPendingPage />);
    submitQuestion("How much stock is SKU-42?");

    expect(
      await screen.findByText("PL/SQL message: exactly 1 record was found."),
    ).toBeInTheDocument();
    expect(screen.getByRole("table", { name: "Oracle records" })).toBeInTheDocument();
    expect(screen.getByText("SKU-42")).toBeInTheDocument();
    expect(screen.getByText("12")).toBeInTheDocument();
    expect(askInventoryQuestion).toHaveBeenCalledWith(
      "How much stock is SKU-42?",
      undefined,
    );
    expect(sessionStorage.getItem("evolua_chat_conversation_31")).toBe(
      "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94",
    );
  });

  it("clears the active context and starts fresh conversations", async () => {
    const conversationId = "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94";
    askInventoryQuestion
      .mockResolvedValueOnce({
        status: "OK",
        message: "Oracle response from the old conversation.",
        records: [],
        conversationId,
      })
      .mockResolvedValueOnce({
        status: "CLARIFICATION",
        message: "Please clarify your query.",
        records: [],
        conversationId: "4cdf3aa9-5b63-487f-9720-9791c8b3c07d",
      });
    clearInventoryConversation.mockResolvedValue({ cleared: true });

    render(<ChatPendingPage />);
    submitQuestion("Show me stock in STR-1350.");
    expect(
      await screen.findByText("Oracle response from the old conversation."),
    ).toBeInTheDocument();

    fireEvent.click(screen.getByRole("button", { name: "New conversation" }));
    await waitFor(() => {
      expect(clearInventoryConversation).toHaveBeenCalledWith(conversationId);
      expect(
        screen.queryByText("Oracle response from the old conversation."),
      ).not.toBeInTheDocument();
    });

    submitQuestion("What do we have?");
    expect(await screen.findByText("Please clarify your query.")).toBeInTheDocument();
    expect(askInventoryQuestion).toHaveBeenNthCalledWith(
      2,
      "What do we have?",
      undefined,
    );
  });

  it("shows the PL/SQL no-data message without making up records", async () => {
    askInventoryQuestion.mockResolvedValue({
      status: "NO_DATA",
      message: "No matching stock balance records were found.",
      records: [],
    });

    render(<ChatPendingPage />);
    submitQuestion("How much stock is SKU-404?");

    expect(
      await screen.findByText("No matching stock balance records were found."),
    ).toBeInTheDocument();
    expect(screen.queryByRole("table", { name: "Oracle records" })).not.toBeInTheDocument();
  });

  it("shows request failures as errors instead of chatbot answers", async () => {
    askInventoryQuestion.mockRejectedValue(
      new Error("The EVOLUA chatbot could not complete the Oracle request."),
    );

    render(<ChatPendingPage />);
    submitQuestion("How much stock is SKU-42?");

    expect(await screen.findByRole("alert")).toHaveTextContent(
      "The EVOLUA chatbot could not complete the Oracle request.",
    );
    expect(screen.queryByText("EVOLUA assistantThe EVOLUA chatbot")).not.toBeInTheDocument();
  });
});
