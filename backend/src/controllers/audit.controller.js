const auditService = require("../services/audit.service");

async function listAuditLogs(req, res, next) {
  try {
    const data = await auditService.listAuditLogs(req.user, req.query.limit);
    return res.status(200).json({ success: true, data });
  } catch (error) {
    return next(error);
  }
}

module.exports = { listAuditLogs };
