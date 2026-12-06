jest.mock("../src/repositories/inventory.repository", () => ({
  getProducts: jest.fn(),
  getStores: jest.fn(),
  getStockBalances: jest.fn(),
  getStockMovements: jest.fn(),
  recordStockMovement: jest.fn(),
  transferStock: jest.fn(),
  getStockAlerts: jest.fn(),
  getStockOutPrerequisites: jest.fn(),
  recordMovementFailure: jest.fn(),
}));

const inventoryRepository = require("../src/repositories/inventory.repository");
const inventoryService = require("../src/services/inventory.service");

const requestKey = "2eb1df25-cc7a-43ad-bf9e-23a65d1eac94";

describe("inventory movement service", () => {
  beforeEach(() => {
    jest.clearAllMocks();
    inventoryRepository.recordMovementFailure.mockResolvedValue(undefined);
  });

  test("validates and records a stock-in request using the authenticated user", async () => {
    const body = {
      movementType: "STOCK_IN",
      productId: 10,
      storeId: 20,
      quantity: 0.29,
      movementDate: "2026-07-14",
      referenceType: "DELIVERY",
      referenceId: 44,
      notes: "Received in good condition",
      requestKey,
    };

    await expect(inventoryService.recordStockMovement(5, body)).resolves.toEqual({
      movementType: "STOCK_IN",
    });
    expect(inventoryRepository.recordStockMovement).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: 5,
        productId: 10,
        storeId: 20,
        quantity: 0.29,
        movementDate: "2026-07-14",
        requestKey,
      }),
    );
  });

  test("rejects stock-out requests without a reason before calling Oracle", async () => {
    await expect(
      inventoryService.recordStockMovement(5, {
        movementType: "STOCK_OUT",
        productId: 10,
        storeId: 20,
        quantity: 1,
        movementDate: "2026-07-14",
        requestKey,
      }),
    ).rejects.toMatchObject({
      statusCode: 400,
      message: "A reason is required for stock-out movements.",
    });
    expect(inventoryRepository.recordStockMovement).not.toHaveBeenCalled();
  });

  test.each([0, -1, 1.001])("rejects an invalid quantity (%s) before calling Oracle", async (quantity) => {
    await expect(
      inventoryService.recordStockMovement(5, {
        movementType: "STOCK_IN",
        productId: 10,
        storeId: 20,
        quantity,
        movementDate: "2026-07-14",
        requestKey,
      }),
    ).rejects.toMatchObject({ statusCode: 400 });
    expect(inventoryRepository.recordStockMovement).not.toHaveBeenCalled();
  });

  test("rejects a transfer to the same store before calling Oracle", async () => {
    await expect(
      inventoryService.recordStockMovement(5, {
        movementType: "TRANSFER",
        productId: 10,
        sourceStoreId: 20,
        destinationStoreId: 20,
        quantity: 1,
        movementDate: "2026-07-14",
        requestKey,
      }),
    ).rejects.toMatchObject({
      statusCode: 400,
      message: "Source and destination stores must differ.",
    });
    expect(inventoryRepository.transferStock).not.toHaveBeenCalled();
  });

  test("dispatches validated transfers to the transfer package repository call", async () => {
    inventoryRepository.transferStock.mockResolvedValue(81);

    await expect(
      inventoryService.recordStockMovement(5, {
        movementType: "TRANSFER",
        productId: 10,
        sourceStoreId: 20,
        destinationStoreId: 21,
        quantity: 2,
        movementDate: "2026-07-14",
        notes: "Rebalance",
        requestKey,
      }),
    ).resolves.toEqual({ movementType: "TRANSFER", transferId: 81 });

    expect(inventoryRepository.transferStock).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: 5,
        productId: 10,
        sourceStoreId: 20,
        destinationStoreId: 21,
        quantity: 2,
        requestKey,
      }),
    );
  });

  test("maps insufficient-stock Oracle errors to a safe conflict response", async () => {
    inventoryRepository.recordStockMovement.mockRejectedValue({
      errorNum: 20044,
      message: "ORA-20044: Internal database details",
    });

    await expect(
      inventoryService.recordStockMovement(5, {
        movementType: "STOCK_OUT",
        productId: 10,
        storeId: 20,
        quantity: 1,
        movementDate: "2026-07-14",
        reason: "Damaged",
        requestKey,
      }),
    ).rejects.toMatchObject({
      statusCode: 409,
      message: "Insufficient stock for this movement.",
    });
  });

  test("maps duplicate request errors to a conflict response", async () => {
    inventoryRepository.recordStockMovement.mockRejectedValue({
      errorNum: 20048,
      message: "ORA-20048: duplicate request",
    });

    await expect(
      inventoryService.recordStockMovement(5, {
        movementType: "STOCK_IN",
        productId: 10,
        storeId: 20,
        quantity: 1,
        movementDate: "2026-07-14",
        requestKey,
      }),
    ).rejects.toMatchObject({
      statusCode: 409,
      message: "This movement request was already processed.",
    });
  });

  test("rejects invalid movement date ranges in history filters", async () => {
    await expect(
      inventoryService.listStockMovements({
        startDate: "2026-07-15",
        endDate: "2026-07-14",
      }),
    ).rejects.toMatchObject({
      statusCode: 400,
      message: "startDate must not be after endDate.",
    });
    expect(inventoryRepository.getStockMovements).not.toHaveBeenCalled();
  });
});
