const request = require("supertest");
const app = require("../src/app");

describe("chatbot route authentication", () => {
    test("rejects requests without a JWT before reaching the chatbot service", async () => {
        const response = await request(app)
            .post("/api/chatbot/questions")
            .send({ question: "What is in stock?" });

        expect(response.status).toBe(401);
        expect(response.body.success).toBe(false);
        expect(response.body.message).toBe("Authentication token is required.");
    });

    test("requires authentication before clearing conversation context", async () => {
        const response = await request(app).delete(
            "/api/chatbot/conversations/2eb1df25-cc7a-43ad-bf9e-23a65d1eac94"
        );

        expect(response.status).toBe(401);
        expect(response.body.success).toBe(false);
    });

    test("rejects unauthenticated stock movement requests", async () => {
        const response = await request(app)
            .post("/api/inventory/movements")
            .send({ movementType: "STOCK_IN" });

        expect(response.status).toBe(401);
        expect(response.body.success).toBe(false);
    });
});
