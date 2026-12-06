jest.mock("../src/services/chatbot.service", () => ({
    askQuestion: jest.fn(),
    clearConversation: jest.fn()
}));

const chatbotService = require("../src/services/chatbot.service");
const {
    askQuestion,
    clearConversation
} = require("../src/controllers/chatbot.controller");

describe("chatbot controller response contract", () => {
    beforeEach(() => {
        jest.clearAllMocks();
    });

    test("passes the exact PL/SQL message and returned records to the API response", async () => {
        const databaseResponse = {
            status: "OK",
            message: "PL/SQL response: 2 actual records.",
            records: [{ PRODUCT_NO: "SKU-1" }, { PRODUCT_NO: "SKU-2" }]
        };
        chatbotService.askQuestion.mockResolvedValue(databaseResponse);

        const req = {
            body: {
                question: "Show inventory",
                conversationId: "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94"
            },
            user: { userId: 31, role: "ANALYST" }
        };
        const res = {
            status: jest.fn().mockReturnThis(),
            json: jest.fn()
        };
        const next = jest.fn();

        await askQuestion(req, res, next);

        expect(chatbotService.askQuestion).toHaveBeenCalledWith(
            "Show inventory",
            31,
            "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94",
            "ANALYST"
        );
        expect(res.status).toHaveBeenCalledWith(200);
        expect(res.json).toHaveBeenCalledWith({
            success: true,
            data: databaseResponse
        });
        expect(next).not.toHaveBeenCalled();
    });

    test("forwards service failures without returning a success-shaped response", async () => {
        const error = new Error("Oracle unavailable.");
        chatbotService.askQuestion.mockRejectedValue(error);

        const req = { body: { question: "Show inventory" }, user: { userId: 31 } };
        const res = {
            status: jest.fn().mockReturnThis(),
            json: jest.fn()
        };
        const next = jest.fn();

        await askQuestion(req, res, next);

        expect(next).toHaveBeenCalledWith(error);
        expect(res.json).not.toHaveBeenCalled();
    });

    test("clears only the authenticated user's requested conversation", async () => {
        const req = {
            params: { conversationId: "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94" },
            user: { userId: 31 }
        };
        const res = {
            status: jest.fn().mockReturnThis(),
            json: jest.fn()
        };
        const next = jest.fn();

        await clearConversation(req, res, next);

        expect(chatbotService.clearConversation).toHaveBeenCalledWith(
            31,
            req.params.conversationId
        );
        expect(res.status).toHaveBeenCalledWith(200);
        expect(res.json).toHaveBeenCalledWith({
            success: true,
            data: { cleared: true }
        });
        expect(next).not.toHaveBeenCalled();
    });
});
