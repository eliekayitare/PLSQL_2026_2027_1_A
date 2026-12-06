const adminRepository = require("../repositories/admin.repository");

async function listAuditLogs(actor, limitValue) {
  if (actor?.role !== "ADMIN") {
    const error = new Error("Administrator access is required.");
    error.statusCode = 403;
    throw error;
  }
  const limit =
    limitValue === undefined || limitValue === ""
      ? 200
      : Number(limitValue);
  if (!Number.isSafeInteger(limit) || limit < 1 || limit > 500) {
    const error = new Error("Audit log limit must be between 1 and 500.");
    error.statusCode = 400;
    throw error;
  }
  return adminRepository.listAuditLogs(actor.userId, limit);
}

module.exports = { listAuditLogs };
