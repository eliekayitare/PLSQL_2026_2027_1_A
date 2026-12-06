jest.mock("../src/repositories/admin.repository", () => ({
  listThresholds: jest.fn(),
  setThreshold: jest.fn(),
}));

const adminRepository = require("../src/repositories/admin.repository");
const settingsService = require("../src/services/settings.service");

describe("stock threshold settings service", () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  test("restricts threshold reads to administrators and stock managers", async () => {
    await expect(
      settingsService.listThresholds({ userId: 5, role: "ANALYST" }),
    ).rejects.toMatchObject({ statusCode: 403 });
    expect(adminRepository.listThresholds).not.toHaveBeenCalled();
  });

  test("validates threshold ordering before calling the Oracle repository", async () => {
    await expect(
      settingsService.setThreshold(
        { userId: 5, role: "STOCK_MANAGER" },
        {
          productId: 10,
          storeId: 20,
          minimumQuantity: 8,
          reorderQuantity: 7,
        },
      ),
    ).rejects.toMatchObject({
      statusCode: 400,
      message: "reorderQuantity must be greater than or equal to minimumQuantity.",
    });
    expect(adminRepository.setThreshold).not.toHaveBeenCalled();
  });

  test("passes the authenticated actor and validated values to Oracle", async () => {
    adminRepository.setThreshold.mockResolvedValue({
      PRODUCT_ID: 10,
      STORE_ID: 20,
      MINIMUM_QUANTITY: 3,
      REORDER_QUANTITY: 8,
    });

    await expect(
      settingsService.setThreshold(
        { userId: 5, role: "STOCK_MANAGER" },
        {
          productId: "10",
          storeId: "20",
          minimumQuantity: "3",
          reorderQuantity: "8",
        },
      ),
    ).resolves.toMatchObject({ MINIMUM_QUANTITY: 3 });
    expect(adminRepository.setThreshold).toHaveBeenCalledWith(5, {
      productId: 10,
      storeId: 20,
      minimumQuantity: 3,
      reorderQuantity: 8,
    });
  });
});
