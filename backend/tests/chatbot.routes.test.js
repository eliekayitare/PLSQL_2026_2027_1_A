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
});
