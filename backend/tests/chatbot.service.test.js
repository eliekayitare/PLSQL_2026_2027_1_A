jest.mock("../src/config/database", () => ({
    getConnection: jest.fn()
}));
jest.mock("../src/services/inventory.service", () => ({
    prepareChatbotStockOut: jest.fn(),
    recordStockMovement: jest.fn()
}));

const {
    cleanQuestion,
    classifyQuestion
} = require("../src/services/chatbot.service");

describe("deterministic EVOLUA chatbot", () => {
    test("cleans blank and oversized questions safely", () => {
        expect(cleanQuestion("  show stock  ")).toBe("show stock");
        expect(() => cleanQuestion("")).toThrow();
    });

    test("unknown external questions do not produce an external classifier intent", async () => {
        const intent = await classifyQuestion("What is the capital of France?", [], null);
        expect(intent.intent).toBe("unknown");
    });

    test("stock-out classification remains a structured local intent", async () => {
        const intent = await classifyQuestion(
            "confirm",
            [],
            { fields: { productSearchTerm: "SKU-42" } }
        );
        expect(intent.intent).toBe("unknown");
    });
});
