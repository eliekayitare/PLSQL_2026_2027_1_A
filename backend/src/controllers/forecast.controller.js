const forecastService = require("../services/forecast.service");

async function getForecasts(req, res, next) {
    try {
        const data = await forecastService.getForecasts(
            req.user.userId
        );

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
        const alpha = req.body?.alpha ?? 0.3;

        if (
            typeof alpha !== "number" ||
            !Number.isFinite(alpha) ||
            alpha <= 0 ||
            alpha > 1
        ) {
            return res.status(400).json({
                success: false,
                message: "Alpha must be a number greater than 0 and less than or equal to 1."
            });
        }

        const data = await forecastService.generateForecast(
            req.user.userId,
            alpha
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
        const data = await forecastService.getForecastAccuracy(
            req.user.userId
        );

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