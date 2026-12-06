const request = require("supertest");
const app = require("../src/app");

describe("sales route authentication", () => {
  test("rejects unauthenticated sales queries", async () => {
    const response = await request(app).get("/api/sales");

    expect(response.status).toBe(401);
    expect(response.body.success).toBe(false);
    expect(response.body.message).toBe("Authentication token is required.");
  });
});
