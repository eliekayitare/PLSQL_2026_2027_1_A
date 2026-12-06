const adminRepository = require("../repositories/admin.repository");

function createError(message, statusCode) {
  const error = new Error(message);
  error.statusCode = statusCode;
  return error;
}

function requireSettingsRole(actor) {
  if (!["ADMIN", "STOCK_MANAGER"].includes(actor?.role)) {
    throw createError("Administrator or stock-manager access is required.", 403);
  }
}

function parseId(value, field) {
  const id = Number(value);
  if (!Number.isSafeInteger(id) || id <= 0) {
    throw createError(`${field} must be a positive integer.`, 400);
  }
  return id;
}

function parseQuantity(value, field) {
  const quantity = Number(value);
  if (
    !Number.isFinite(quantity) ||
    quantity < 0 ||
    quantity > 9999999999.99 ||
    Number(quantity.toFixed(2)) !== quantity
  ) {
    throw createError(`${field} must be a non-negative number with up to two decimals.`, 400);
  }
  return quantity;
}

async function listThresholds(actor) {
  requireSettingsRole(actor);
  return adminRepository.listThresholds(actor.userId, actor.role);
}

async function setThreshold(actor, body = {}) {
  requireSettingsRole(actor);
  const threshold = {
    productId: parseId(body.productId, "productId"),
    storeId: parseId(body.storeId, "storeId"),
    minimumQuantity: parseQuantity(body.minimumQuantity, "minimumQuantity"),
    reorderQuantity: parseQuantity(body.reorderQuantity, "reorderQuantity"),
  };
  if (threshold.reorderQuantity < threshold.minimumQuantity) {
    throw createError(
      "reorderQuantity must be greater than or equal to minimumQuantity.",
      400
    );
  }
  try {
    return await adminRepository.setThreshold(actor.userId, threshold);
  } catch (error) {
    const oracleCode =
      Number(error.errorNum) ||
      Number(String(error.message || "").match(/ORA-(\d{5})/)?.[1]);
    if (oracleCode === 20305) {
      throw createError("Product does not exist.", 404);
    }
    if (oracleCode === 20306) {
      throw createError("Store does not exist.", 404);
    }
    if (oracleCode === 20301) {
      throw createError("Your role cannot update stock thresholds.", 403);
    }
    if (oracleCode === 20303 || oracleCode === 20304) {
      throw createError("Oracle rejected the stock threshold values.", 400);
    }
    throw error;
  }
}

module.exports = { listThresholds, setThreshold };
