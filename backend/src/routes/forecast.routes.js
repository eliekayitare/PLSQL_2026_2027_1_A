const express = require("express");

const router = express.Router();

const forecastController = require("../controllers/forecast.controller");
const authenticate = require("../middleware/authenticate");
const authorize = require("../middleware/authorize");

router.use(authenticate);

// Retrieve saved forecasts
router.get("/", forecastController.getForecasts);

// Retrieve model accuracy
router.get("/accuracy", forecastController.getForecastAccuracy);

// Generate new forecasts
router.post(
    "/generate",
    authorize("ADMIN", "ANALYST"),
    forecastController.generateForecast
);

module.exports = router;