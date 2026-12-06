const inventoryService = require("../services/inventory.service");

async function recordMovement(req, res, next) {
  try {
    const data = await inventoryService.recordStockMovement(
      req.user.userId,
      req.body
    );

    return res.status(201).json({
      success: true,
      message: "Stock movement recorded successfully.",
      data
    });
  } catch (error) {
    return next(error);
  }
}

module.exports = { recordMovement };