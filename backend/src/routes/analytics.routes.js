
const express = require("express");
const authenticate = require("../middleware/authenticate");
const analyticsController = require("../controllers/analytics.controller");

const router = express.Router();

router.use(authenticate);

router.get("/kpis", analyticsController.getKpis);
router.get("/monthly-sales", analyticsController.getMonthlySales);
router.get("/top-products", analyticsController.getTopProducts);
router.get("/stores", analyticsController.getStorePerformance);
router.get("/inventory-summary", analyticsController.getInventorySummary);
router.get("/lowest-stock", analyticsController.getLowestStock);

module.exports = router;
