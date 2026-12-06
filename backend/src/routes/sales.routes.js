const express = require("express");
const authenticate = require("../middleware/authenticate");
const salesController = require("../controllers/sales.controller");

const router = express.Router();

router.use(authenticate);
router.get("/", salesController.listSales);

module.exports = router;