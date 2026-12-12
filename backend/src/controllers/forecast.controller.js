const forecastService = require("../services/forecast.service");

async function getForecasts(req, res, next) {
    try {
        const data = await forecastService.getForecasts({
            target: req.query.target,
            horizon: req.query.horizon,
            productId: req.query.productId,
            storeId: req.query.storeId
        });

        res.status(200).json({
            success: true,
            message: "Forecasts retrieved successfully.",
            data
        });
    } catch (error) {
        next(error);
    }
}

async function generateForecast(req, res, next) {
    try {
        const horizon = Number(req.body?.horizon ?? 1);
        const target = req.body?.target ?? "SALES_QUANTITY";
        const data = await forecastService.generateForecast(
            req.user.userId,
            horizon,
            target,
            {
                productId: req.body?.productId,
                storeId: req.body?.storeId
            }
        );

        res.status(200).json({
            success: true,
            message: "Sales forecast generated successfully.",
            data
        });
    } catch (error) {
        next(error);
    }
}
async function getForecastAccuracy(req, res, next) {
    try {
        const data = await forecastService.getForecastAccuracy({
            target: req.query.target,
            horizon: req.query.horizon,
            productId: req.query.productId,
            storeId: req.query.storeId
        });

        res.status(200).json({
            success: true,
            message: "Forecast accuracy retrieved successfully.",
            data
        });
    } catch (error) {
        next(error);
    }
}

module.exports = {
    getForecasts,
    generateForecast,
    getForecastAccuracy
};