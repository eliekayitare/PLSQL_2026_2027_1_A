jest.mock("../src/config/database", () => ({
  getConnection: jest.fn(),
}));

const { getConnection } = require("../src/config/database");
const inventoryRepository = require("../src/repositories/inventory.repository");

describe("inventory movement repository", () => {
  let connection;

  beforeEach(() => {
    jest.clearAllMocks();
    connection = {
      execute: jest.fn().mockResolvedValue({ outBinds: { transferId: 81 }, rows: [] }),
      commit: jest.fn().mockResolvedValue(),
      rollback: jest.fn().mockResolvedValue(),
      close: jest.fn().mockResolvedValue(),
    };
    getConnection.mockResolvedValue(connection);
  });

  test("calls RECORD_MOVEMENT with bound values and commits on success", async () => {
    const movement = {
      userId: 5,
      productId: 10,
      storeId: 20,
      movementType: "STOCK_IN",
      quantity: 3,
      movementDate: "2026-07-14",
      notes: "Delivery",
      referenceType: "PO",
      referenceId: 44,
      requestKey: "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94",
    };

    const movementRecord = {
      MOVEMENT_ID: 94,
      MOVEMENT_TYPE: "STOCK_IN",
      PRODUCT_NO: "PROD-10",
      STORE_CODE: "STR-20",
    };
    connection.execute
      .mockResolvedValueOnce({ outBinds: {}, rows: [] })
      .mockResolvedValueOnce({ rows: [movementRecord] });

    await expect(
      inventoryRepository.recordStockMovement(movement),
    ).resolves.toEqual(movementRecord);

    expect(connection.execute.mock.calls[0][0]).toContain(
      "PKG_STOCK_MOVEMENT.RECORD_MOVEMENT",
    );
    expect(connection.execute.mock.calls[0][1]).toMatchObject({
      userId: 5,
      productId: 10,
      storeId: 20,
      quantity: 3,
      requestKey: movement.requestKey,
    });
    expect(connection.execute).toHaveBeenCalledTimes(2);
    expect(connection.execute.mock.calls[1][0]).toContain("M.REQUEST_KEY = :requestKey");
    expect(connection.commit).toHaveBeenCalledTimes(1);
    expect(connection.rollback).not.toHaveBeenCalled();
    expect(connection.close).toHaveBeenCalledTimes(1);
  });

  test("uses TRANSFER_STOCK and returns its PL/SQL transfer ID", async () => {
    const transferId = await inventoryRepository.transferStock({
      userId: 5,
      productId: 10,
      sourceStoreId: 20,
      destinationStoreId: 21,
      quantity: 2,
      movementDate: "2026-07-14",
      notes: null,
      requestKey: "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94",
    });

    expect(connection.execute.mock.calls[0][0]).toContain(
      "PKG_STOCK_MOVEMENT.TRANSFER_STOCK",
    );
    expect(connection.commit).toHaveBeenCalledTimes(1);
    expect(transferId).toBe(81);
  });

  test("binds movement history filters and includes the audited actor", async () => {
    await inventoryRepository.getStockMovements({
      storeId: 20,
      productId: 10,
      productTerm: "PROD-10",
      movementType: "TRANSFER",
      startDate: "2026-07-01",
      endDate: "2026-07-14",
      userId: 5,
      referenceTerm: "Delivery",
      limit: 25,
    });

    const [statement, binds] = connection.execute.mock.calls[0];
    expect(statement).toContain("movement_users.FULL_NAME AS RECORDED_BY");
    expect(statement).toContain("a.TABLE_NAME = 'STOCK_MOVEMENTS'");
    expect(binds).toMatchObject({
      storeId: 20,
      productId: 10,
      productTerm: "PROD-10",
      movementType: "TRANSFER",
      startDate: "2026-07-01",
      endDate: "2026-07-14",
      userId: 5,
      referenceTerm: "Delivery",
      limit: 25,
    });
  });

  test("rolls back and closes the connection after a PL/SQL failure", async () => {
    connection.execute.mockRejectedValue(new Error("Oracle error"));

    await expect(
      inventoryRepository.recordStockMovement({
        userId: 5,
        productId: 10,
        storeId: 20,
        movementType: "STOCK_OUT",
        quantity: 1,
        movementDate: "2026-07-14",
        notes: "Damaged",
        referenceType: null,
        referenceId: null,
        requestKey: "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94",
      }),
    ).rejects.toThrow("Oracle error");

    expect(connection.rollback).toHaveBeenCalledTimes(1);
    expect(connection.commit).not.toHaveBeenCalled();
    expect(connection.close).toHaveBeenCalledTimes(1);
  });
});
