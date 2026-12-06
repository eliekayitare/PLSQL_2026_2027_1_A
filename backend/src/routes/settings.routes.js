const express = require("express");
const authenticate = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const settingsController = require("../controllers/settings.controller");

const router = express.Router();
router.use(authenticate, authorize("ADMIN", "STOCK_MANAGER"));
router.get("/thresholds", settingsController.listThresholds);
router.put("/thresholds", settingsController.setThreshold);

module.exports = router;
