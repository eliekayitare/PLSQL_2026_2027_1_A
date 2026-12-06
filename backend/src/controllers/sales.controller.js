const salesService = require("../services/sales.service");

async function listSales(req, res, next) {
  try {
    const data = await salesService.listSales(req.query);
    return res.status(200).json({
      success: true,
      count: data.records.length,
      data,
    });
  } catch (error) {
    return next(error);
  }
}

module.exports = { listSales };