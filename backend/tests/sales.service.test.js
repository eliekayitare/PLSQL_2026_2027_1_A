jest.mock("../src/repositories/sales.repository", () => ({
  listSales: jest.fn(),
}));

const salesRepository = require("../src/repositories/sales.repository");
const salesService = require("../src/services/sales.service");

describe("sales service", () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  test("validates and normalizes filters before requesting Oracle records", async () => {
    salesRepository.listSales.mockResolvedValue({ records: [], summary: {} });

    await salesService.listSales({
      productTerm: "  PROD-100  ",
      storeCode: "STR-1350",
      startDate: "2026-01-01",
      endDate: "2026-01-31",
      limit: "50",
    });

    expect(salesRepository.listSales).toHaveBeenCalledWith({
      productTerm: "PROD-100",
      storeCode: "STR-1350",
      startDate: "2026-01-01",
      endDate: "2026-01-31",
      limit: 50,
    });
  });

  test.each([
    [{ startDate: "2026-02-01", endDate: "2026-01-01" }],
    [{ startDate: "2026-02-30" }],
    [{ limit: "501" }],
    [{ storeCode: "x".repeat(51) }],
  ])("rejects invalid filters before querying Oracle: %o", async (filters) => {
    await expect(salesService.listSales(filters)).rejects.toMatchObject({
      statusCode: 400,
    });
    expect(salesRepository.listSales).not.toHaveBeenCalled();
  });
});
