const express = require("express");
const authenticate = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const auditController = require("../controllers/audit.controller");

const router = express.Router();
router.use(authenticate, authorize("ADMIN"));
router.get("/", auditController.listAuditLogs);

module.exports = router;
