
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

function parseOptionalText(value, fieldName, maximumLength = 100) {
  if (value === undefined || value === null || value === "") {
    return null;
  }

  if (typeof value !== "string" || value.trim().length > maximumLength) {
    const error = new Error(`${fieldName} must be text no longer than ${maximumLength} characters.`);
    error.statusCode = 400;
    throw error;
  }

  return value.trim() || null;
}

function parseOptionalDate(value, fieldName) {
  const date = parseOptionalText(value, fieldName, 10);

  if (date === null) {
    return null;
  }

  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) {
    const error = new Error(`${fieldName} must use YYYY-MM-DD format.`);
    error.statusCode = 400;
    throw error;
  }

  const parsedDate = new Date(`${date}T00:00:00.000Z`);

  if (
    Number.isNaN(parsedDate.getTime()) ||
    parsedDate.getUTCFullYear() < 1 ||
    parsedDate.toISOString().slice(0, 10) !== date
  ) {
    const error = new Error(`${fieldName} must be a valid calendar date.`);
    error.statusCode = 400;
    throw error;
  }

  return date;
}

function parseMovementFilters(filters = {}) {
  const startDate = parseOptionalDate(filters.startDate, "startDate");
  const endDate = parseOptionalDate(filters.endDate, "endDate");

  if (startDate && endDate && startDate > endDate) {
    const error = new Error("startDate must not be after endDate.");
    error.statusCode = 400;
    throw error;
  }

  const movementType = parseOptionalText(filters.movementType, "movementType", 20);
  const allowedTypes = ["STOCK_IN", "STOCK_OUT", "TRANSFER", "ADJUSTMENT", "RETURN"];

  if (movementType && !allowedTypes.includes(movementType.toUpperCase())) {
    const error = new Error("movementType is not supported.");
    error.statusCode = 400;
    throw error;
  }

  return {
    storeId: parseOptionalId(filters.storeId, "storeId"),
    productId: parseOptionalId(filters.productId, "productId"),
    productTerm: parseOptionalText(filters.productTerm, "product", 100),
    movementType: movementType ? movementType.toUpperCase() : null,
    startDate,
    endDate,
    userId: parseOptionalId(filters.userId, "userId"),
    referenceTerm: parseOptionalText(filters.referenceTerm, "reference", 100),
    limit: parseLimit(filters.limit),
  };
}

function parseRequiredDate(value) {
  const date = parseOptionalDate(value, "movementDate");

  if (date === null) {
    const error = new Error("movementDate is required.");
    error.statusCode = 400;
    throw error;
  }

  if (date > new Date().toISOString().slice(0, 10)) {
    const error = new Error("movementDate cannot be in the future.");
    error.statusCode = 400;
    throw error;
  }

  return date;
}

function parseQuantity(value) {
  if (
    typeof value !== "number" ||
    !Number.isFinite(value) ||
    value <= 0 ||
    value > 9999999999.99 ||
    Number(value.toFixed(2)) !== value
  ) {
    const error = new Error("quantity must be a positive number with no more than two decimal places.");
    error.statusCode = 400;
    throw error;
  }

  return value;
}

function parseRequestKey(value) {
  if (
    typeof value !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value)
  ) {
    const error = new Error("requestKey must be a valid UUID.");
    error.statusCode = 400;
    throw error;
  }

  return value.toLowerCase();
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

async function listStockMovements(filters) {
  return inventoryRepository.getStockMovements(parseMovementFilters(filters));
}

function mapMovementDatabaseError(error) {
  const oracleCode =
    Number(error.errorNum) ||
    Number(String(error.message || "").match(/ORA-(\d{5})/)?.[1]);
  const messages = {
    20030: [403, "Your role cannot record stock movements."],
    20036: [400, "Product and store IDs are required."],
    20037: [400, "Movement quantity must be greater than zero."],
    20038: [400, "Movement date is invalid or in the future."],
    20040: [400, "Movement type is invalid."],
    20043: [409, "A verified opening balance is required for this product and store."],
    20044: [409, "Insufficient stock for this movement."],
    20045: [404, "Product does not exist."],
    20046: [404, "Store does not exist."],
    20047: [400, "A reason is required for stock-out movements."],
    20048: [409, "This movement request was already processed."],
    20049: [400, "Movement request key is invalid."],
    20050: [400, "Source and destination stores must differ."],
    20051: [400, "Movement notes cannot exceed 500 characters."],
  };
  const mappedError = messages[oracleCode];

  if (mappedError) {
    const mapped = new Error(mappedError[1]);
    mapped.statusCode = mappedError[0];
    return mapped;
  }

  console.error("Stock movement database operation failed.", {
    oracleCode: Number.isFinite(oracleCode) ? oracleCode : "UNKNOWN",
  });
  const internalError = new Error("Could not record the stock movement.");
  internalError.statusCode = 500;
  return internalError;
}

async function recordStockMovement(userId, body = {}) {
  const movementType = parseOptionalText(body.movementType, "movementType", 20)?.toUpperCase();

  if (!["STOCK_IN", "STOCK_OUT", "TRANSFER"].includes(movementType)) {
    const error = new Error("movementType must be STOCK_IN, STOCK_OUT, or TRANSFER.");
    error.statusCode = 400;
    throw error;
  }

  const requestKey = parseRequestKey(body.requestKey);
  const movementDate = parseRequiredDate(body.movementDate);
  const productId = parseOptionalId(body.productId, "productId");

  if (!productId) {
    const error = new Error("productId is required.");
    error.statusCode = 400;
    throw error;
  }

  const quantity = parseQuantity(body.quantity);
  const notes = parseOptionalText(body.notes, "notes", 500);

  try {
    if (movementType === "TRANSFER") {
      const sourceStoreId = parseOptionalId(body.sourceStoreId, "sourceStoreId");
      const destinationStoreId = parseOptionalId(
        body.destinationStoreId,
        "destinationStoreId",
      );

      if (!sourceStoreId || !destinationStoreId) {
        const error = new Error("sourceStoreId and destinationStoreId are required.");
        error.statusCode = 400;
        throw error;
      }

      if (sourceStoreId === destinationStoreId) {
        const error = new Error("Source and destination stores must differ.");
        error.statusCode = 400;
        throw error;
      }

      const transferId = await inventoryRepository.transferStock({
        userId,
        productId,
        sourceStoreId,
        destinationStoreId,
        quantity,
        movementDate,
        notes,
        requestKey,
      });

      return { movementType, transferId };
    }

    const storeId = parseOptionalId(body.storeId, "storeId");

    if (!storeId) {
      const error = new Error("storeId is required.");
      error.statusCode = 400;
      throw error;
    }

    let movementNotes = notes;

    if (movementType === "STOCK_OUT") {
      const reason = parseOptionalText(body.reason, "reason", 200);

      if (!reason) {
        const error = new Error("A reason is required for stock-out movements.");
        error.statusCode = 400;
        throw error;
      }

      movementNotes = [reason, notes].filter(Boolean).join(" — ");

      if (movementNotes.length > 500) {
        const error = new Error("Movement notes cannot exceed 500 characters.");
        error.statusCode = 400;
        throw error;
      }
    }

    const movementRecord = await inventoryRepository.recordStockMovement({
      userId,
      productId,
      storeId,
      movementType,
      quantity,
      movementDate,
      notes: movementNotes,
      referenceType: parseOptionalText(body.referenceType, "referenceType", 30),
      referenceId: parseOptionalId(body.referenceId, "referenceId"),
      requestKey,
    });

    return movementRecord
      ? { movementType, movement: movementRecord }
      : { movementType };
  } catch (error) {
    if (error.statusCode) {
      throw error;
    }
    const mappedError = mapMovementDatabaseError(error);
    try {
    await inventoryRepository.recordMovementFailure({
      userId,
      actionType:
        movementType === "TRANSFER"
          ? "STOCK_TRANSFER_REJECTED"
          : `${movementType}_REJECTED`,
      details: `Product ID=${productId}; Store ID=${body.storeId || body.sourceStoreId || "unknown"}; Requested quantity=${quantity}; Outcome=${mappedError.message}`,
    });
    } catch (auditError) {
    console.error("Failed movement rejection could not be audited.", {
      errorCode: auditError.errorNum || auditError.code || "UNKNOWN",
    });
    const failure = new Error(
      "The movement was rejected, but its audit record could not be saved."
    );
    failure.statusCode = 500;
    throw failure;
    }
    throw mappedError;
  }
}

async function prepareChatbotStockOut(userId, fields = {}) {
  const productSearchTerm = parseOptionalText(
    fields.productSearchTerm,
    "product",
    100
  );
  const storeCode = parseOptionalText(fields.storeCode, "storeCode", 50);
  const reason = parseOptionalText(fields.reason, "reason", 200);
  const quantity =
    fields.quantity === undefined || fields.quantity === null
    ? null
    : parseQuantity(Number(fields.quantity));
  const missing = [];

  if (!productSearchTerm) missing.push("product");
  if (!storeCode) missing.push("store");
  if (quantity === null) missing.push("quantity");
  if (!reason) missing.push("reason");

  if (missing.length) {
    return { status: "COLLECTING", missing };
  }

  const context = await inventoryRepository.getStockOutPrerequisites(
    productSearchTerm,
    storeCode
  );

  if (!context.products.length) {
    return {
    status: "INVALID_PRODUCT",
    message: `No Oracle product matched "${productSearchTerm}". Provide a registered product number or name.`,
    };
  }
  if (context.products.length > 1) {
    return {
    status: "PRODUCT_CHOICE",
    message: "Several Oracle products matched. Choose one of these product numbers.",
    records: context.products,
    };
  }
  if (!context.stores.length) {
    return {
    status: "INVALID_STORE",
    message: `No Oracle store matched "${storeCode}". Provide a registered store code.`,
    };
  }
  if (context.stores.length > 1) {
    return {
    status: "STORE_CHOICE",
    message: "Several Oracle stores matched. Provide one exact store code.",
    records: context.stores,
    };
  }

  const product = context.products[0];
  const store = context.stores[0];
  if (!context.balance) {
    return {
    status: "NO_BALANCE",
    message: `Oracle has no verified opening balance for ${product.PRODUCT_NO} at ${store.STORE_CODE}.`,
    };
  }

  const availableQuantity = Number(context.balance.QUANTITY_ON_HAND);
  if (quantity > availableQuantity) {
    try {
    await inventoryRepository.recordMovementFailure({
      userId,
      actionType: "STOCK_OUT_REJECTED",
      details: `Product ID=${product.PRODUCT_ID}; Store ID=${store.STORE_ID}; Available quantity=${availableQuantity}; Requested quantity=${quantity}; Outcome=Insufficient stock.`,
    });
    } catch (auditError) {
    console.error("Insufficient-stock rejection could not be audited.", {
      errorCode: auditError.errorNum || auditError.code || "UNKNOWN",
    });
    const error = new Error(
      "The stock-out is invalid and its rejection could not be audited."
    );
    error.statusCode = 500;
    throw error;
    }
    return {
    status: "INSUFFICIENT_STOCK",
    message: `Insufficient stock at ${store.STORE_CODE}: Oracle reports ${availableQuantity} available; ${quantity} was requested.`,
    };
  }

  return {
    status: "READY",
    movement: {
    productId: product.PRODUCT_ID,
    productNo: product.PRODUCT_NO,
    productDescription: product.PRODUCT_DESCRIPTION,
    storeId: store.STORE_ID,
    storeCode: store.STORE_CODE,
    quantity,
    availableQuantity,
    reason,
    },
  };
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
  listStockAlerts,
  recordStockMovement,
  prepareChatbotStockOut
};
