
const analyticsService = require("../services/analytics.service");

function sendSuccess(res, data, message = "Analytics retrieved successfully.") {
    return res.status(200).json({
        success: true,
        message,
        data
    });
}

function handleError(next, error) {
    next(error);
}

async function getKpis(req, res, next) {
    try {
        const data = await analyticsService.getKpis(req.user.userId);
        return sendSuccess(res, data);
    } catch (error) {
        return handleError(next, error);
    }
}

async function getMonthlySales(req, res, next) {
    try {
        const data = await analyticsService.getMonthlySales(req.user.userId);
        return sendSuccess(res, data);
    } catch (error) {
        return handleError(next, error);
    }
}

async function getTopProducts(req, res, next) {
    try {
        const limit = Number(req.query.limit || 10);

        if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
            return res.status(400).json({
                success: false,
                message: "Limit must be an integer between 1 and 100."
            });
        }

        const data = await analyticsService.getTopProducts(
            req.user.userId,
            limit
        );

        return sendSuccess(res, data);
    } catch (error) {
        return handleError(next, error);
    }
}

async function getStorePerformance(req, res, next) {
    try {
        const data = await analyticsService.getStorePerformance(req.user.userId);
        return sendSuccess(res, data);
    } catch (error) {
        return handleError(next, error);
    }
}

async function getInventorySummary(req, res, next) {
    try {
        const data = await analyticsService.getInventorySummary(
            req.user.userId,
            req.query.asOfDate
        );

        return sendSuccess(res, data);
    } catch (error) {
        return handleError(next, error);
    }
}

async function getLowestStock(req, res, next) {
    try {
        const limit = Number(req.query.limit || 20);

        if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
            return res.status(400).json({
                success: false,
                message: "Limit must be an integer between 1 and 100."
            });
        }

        const data = await analyticsService.getLowestStock(
            req.user.userId,
            limit,
            req.query.asOfDate
        );

        return sendSuccess(res, data);
    } catch (error) {
        return handleError(next, error);
    }
}

module.exports = {
    getKpis,
    getMonthlySales,
    getTopProducts,
    getStorePerformance,
    getInventorySummary,
    getLowestStock
};
