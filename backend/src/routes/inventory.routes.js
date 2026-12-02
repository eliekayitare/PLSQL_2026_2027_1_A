
const express = require("express");
const router = express.Router();

const authenticate = require("../middleware/authenticate");

const inventoryController = require("../controllers/inventory.controller");

// All inventory endpoints require a valid JWT.
router.use(authenticate);

// Product catalogue
router.get("/products", inventoryController.getProducts);

// Registered stores
router.get("/stores", inventoryController.getStores);

// Current operational stock
router.get("/balances", inventoryController.getStockBalances);

// Stock movement history
router.get("/movements", inventoryController.getStockMovements);

// Stock alerts
router.get("/alerts", inventoryController.getStockAlerts);

module.exports = router;
