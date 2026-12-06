jest.mock("../src/config/database", () => ({
  getConnection: jest.fn(),
}));

const { getConnection } = require("../src/config/database");
const salesRepository = require("../src/repositories/sales.repository");

describe("sales repository", () => {
  let connection;

  beforeEach(() => {
    jest.clearAllMocks();
    connection = {
      execute: jest
        .fn()
        .mockResolvedValueOnce({ rows: [{ SALE_ID: 12 }] })
        .mockResolvedValueOnce({
          rows: [
            {
              RECORD_COUNT: 3,
              NET_SALES: 45,
              NET_QUANTITY: 5,
              TRANSACTION_COUNT: 3,
            },
          ],
        }),
      close: jest.fn().mockResolvedValue(),
    };
    getConnection.mockResolvedValue(connection);
  });

  test("queries actual SALES rows and applies identical bound filters to the full-result summary", async () => {
    const result = await salesRepository.listSales({
      productTerm: "PROD-100",
      storeCode: "STR-1350",
      startDate: "2026-01-01",
      endDate: "2026-01-31",
      limit: 50,
    });

    expect(result.records).toEqual([{ SALE_ID: 12 }]);
    expect(result.summary.RECORD_COUNT).toBe(3);
    expect(connection.execute).toHaveBeenCalledTimes(2);
    const [recordsSql, recordsBinds] = connection.execute.mock.calls[0];
    const [summarySql, summaryBinds] = connection.execute.mock.calls[1];
    expect(recordsSql).toContain("FROM SALES S");
    expect(recordsSql).toContain("ROWNUM <= :limit");
    expect(recordsBinds).toMatchObject({
      productTerm: "PROD-100",
      storeCode: "STR-1350",
      limit: 50,
    });
    expect(summarySql).toContain("COUNT(*) AS RECORD_COUNT");
    expect(summarySql).toContain("FROM SALES S");
    expect(summaryBinds).toEqual({
      productTerm: "PROD-100",
      storeCode: "STR-1350",
      startDate: "2026-01-01",
      endDate: "2026-01-31",
    });
    expect(connection.close).toHaveBeenCalledTimes(1);
  });

  test("closes Oracle connection when a query fails", async () => {
    connection.execute.mockReset();
    connection.execute.mockRejectedValue(new Error("Oracle query failed"));

    await expect(
      salesRepository.listSales({
        productTerm: null,
        storeCode: null,
        startDate: null,
        endDate: null,
        limit: 100,
      }),
    ).rejects.toThrow("Oracle query failed");
    expect(connection.close).toHaveBeenCalledTimes(1);
  });
});
