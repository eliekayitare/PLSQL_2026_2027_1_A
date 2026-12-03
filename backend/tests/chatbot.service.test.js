jest.mock("ollama", () => ({
    Ollama: jest.fn(() => ({ chat: mockChat }))
}));
jest.mock("../src/services/analytics.service", () => ({
    getMonthlySales: jest.fn(),
    getTopProducts: jest.fn()
}));
jest.mock("../src/services/forecast.service", () => ({
    getForecasts: jest.fn()
}));
jest.mock("../src/services/inventory.service", () => ({
    listProducts: jest.fn(),
    listStockBalances: jest.fn(),
    listStockMovements: jest.fn(),
    listStockAlerts: jest.fn()
}));

const mockChat = jest.fn();
const inventoryService = require("../src/services/inventory.service");
const { answerQuestion, cleanQuestion } = require("../src/services/chatbot.service");

describe("read-only chatbot", () => {
    beforeEach(() => {
        process.env.OLLAMA_MODEL = "local-test-model";
        mockChat.mockReset();
        jest.clearAllMocks();
    });

    test("builds product answers only from matched database rows", async () => {
        mockChat.mockResolvedValue({
            message: {
                content: JSON.stringify({
                    intent: "product_info",
                    searchTerm: "SKU-42"
                })
            }
        });
        inventoryService.listProducts.mockResolvedValue([
            {
                PRODUCT_NO: "SKU-42",
                PRODUCT_DESCRIPTION: "Recorded product",
                CATEGORY_NAME: "Recorded category"
            }
        ]);

        const result = await answerQuestion("Tell me about SKU-42", 17);

        expect(result.answer).toContain("Recorded product");
        expect(result.answer).toContain("Recorded category");
        expect(result.answer).not.toContain("SKU-99");
        expect(result.source).toBe("Oracle product catalogue");
        expect(mockChat.mock.calls[0][0].messages[1].content).toBe(
            "Tell me about SKU-42"
        );
    });

    test("does not query the database for unsupported questions", async () => {
        mockChat.mockResolvedValue({
            message: {
                content: JSON.stringify({ intent: "unknown", searchTerm: "" })
            }
        });

        const result = await answerQuestion("Tell me a joke", 17);

        expect(result.answer).toContain("does not have enough matching database data");
        expect(inventoryService.listProducts).not.toHaveBeenCalled();
        expect(inventoryService.listStockBalances).not.toHaveBeenCalled();
    });

    test("rejects malformed or oversized questions before contacting Ollama", async () => {
        await expect(answerQuestion("   ", 17)).rejects.toMatchObject({
            statusCode: 400
        });
        await expect(answerQuestion("x".repeat(501), 17)).rejects.toMatchObject({
            statusCode: 400
        });
        expect(mockChat).not.toHaveBeenCalled();
    });

    test("limits accepted question text", () => {
        expect(cleanQuestion("  What is in stock?  ")).toBe("What is in stock?");
    });

    test("rejects invalid Ollama intent output", async () => {
        mockChat.mockResolvedValue({
            message: {
                content: JSON.stringify({ intent: "arbitrary_sql", searchTerm: "" })
            }
        });

        await expect(answerQuestion("Show inventory", 17)).rejects.toMatchObject({
            statusCode: 503
        });
    });
});
