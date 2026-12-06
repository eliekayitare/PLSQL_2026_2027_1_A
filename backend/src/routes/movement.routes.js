const express = require("express");
const authenticate = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");
const movementController = require("../controllers/movement.controller");

const router = express.Router();

function restrictTransfersToManagers(req, res, next) {
  if (
    String(req.body?.movementType || "").toUpperCase() === "TRANSFER" &&
    !["ADMIN", "STOCK_MANAGER"].includes(req.user.role)
  ) {
    return res.status(403).json({
      success: false,
      message: "Only administrators and stock managers can transfer stock.",
    });
  }

  next();
}

router.post(
  "/movements",
  authenticate,
  authorize("ADMIN", "STOCK_MANAGER", "STOCK_CLERK"),
  restrictTransfersToManagers,
  movementController.recordMovement
);

module.exports = router;