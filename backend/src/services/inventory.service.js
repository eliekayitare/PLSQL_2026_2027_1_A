
const inventoryRepository = require("../repositories/inventory.repository");

function parseOptionalId(value, fieldName) {
  if (value === undefined || value === null || value === "") {
    return null;
  }

  const id = Number(value);

  if (!Number.isSafeInteger(id) || id <= 0) {
    const error = new Error(`${fieldName} must be a positive integer.`);
    error.statusCode = 400;
    throw error;
  }

  return id;
}

function parseLimit(value, defaultValue = 100, maximum = 500) {
  if (value === undefined || value === null || value === "") {
    return defaultValue;
  }

  const limit = Number(value);

  if (!Number.isSafeInteger(limit) || limit < 1 || limit > maximum) {
    const error = new Error(`Limit must be between 1 and ${maximum}.`);
    error.statusCode = 400;
    throw error;
  }

  return limit;
}

async function listProducts() {
  return inventoryRepository.getProducts();
}

async function listStores() {
  return inventoryRepository.getStores();
}

async function listStockBalances(storeIdValue) {
  const storeId = parseOptionalId(storeIdValue, "storeId");
  return inventoryRepository.getStockBalances(storeId);
}

async function listStockMovements(storeIdValue, limitValue) {
  const storeId = parseOptionalId(storeIdValue, "storeId");
  const limit = parseLimit(limitValue);

  return inventoryRepository.getStockMovements(storeId, limit);
}

async function listStockAlerts(storeIdValue) {
  const storeId = parseOptionalId(storeIdValue, "storeId");
  return inventoryRepository.getStockAlerts(storeId);
}

module.exports = {
  listProducts,
  listStores,
  listStockBalances,
  listStockMovements,
  listStockAlerts
};
