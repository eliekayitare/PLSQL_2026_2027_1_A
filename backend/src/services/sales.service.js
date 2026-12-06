const salesRepository = require("../repositories/sales.repository");

function createValidationError(message) {
  const error = new Error(message);
  error.statusCode = 400;
  return error;
}

function parseOptionalText(value, fieldName, maximumLength) {
  if (value === undefined || value === null || value === "") return null;
  if (typeof value !== "string" || value.trim().length > maximumLength) {
    throw createValidationError(
      `${fieldName} must be text no longer than ${maximumLength} characters.`,
    );
  }

  return value.trim() || null;
}

function parseOptionalDate(value, fieldName) {
  const date = parseOptionalText(value, fieldName, 10);
  if (date === null) return null;

  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) {
    throw createValidationError(`${fieldName} must use YYYY-MM-DD format.`);
  }

  const parsed = new Date(`${date}T00:00:00.000Z`);
  if (
    Number.isNaN(parsed.getTime()) ||
    parsed.toISOString().slice(0, 10) !== date
  ) {
    throw createValidationError(`${fieldName} must be a valid calendar date.`);
  }

  return date;
}

function parseLimit(value) {
  if (value === undefined || value === null || value === "") return 100;
  const limit = Number(value);

  if (!Number.isSafeInteger(limit) || limit < 1 || limit > 500) {
    throw createValidationError("Limit must be an integer between 1 and 500.");
  }

  return limit;
}

async function listSales(filters = {}) {
  const startDate = parseOptionalDate(filters.startDate, "startDate");
  const endDate = parseOptionalDate(filters.endDate, "endDate");

  if (startDate && endDate && startDate > endDate) {
    throw createValidationError("startDate must not be after endDate.");
  }

  return salesRepository.listSales({
    productTerm: parseOptionalText(filters.productTerm, "product", 100),
    storeCode: parseOptionalText(filters.storeCode, "storeCode", 50),
    startDate,
    endDate,
    limit: parseLimit(filters.limit),
  });
}

module.exports = { listSales };