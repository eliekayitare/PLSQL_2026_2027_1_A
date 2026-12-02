
const inventoryService = require("../services/inventory.service");

async function getProducts(req, res, next) {
  try {
    const products = await inventoryService.listProducts();

    return res.status(200).json({
      success: true,
      count: products.length,
      data: products
    });
  } catch (error) {
    next(error);
  }
}

async function getStores(req, res, next) {
  try {
    const stores = await inventoryService.listStores();

    return res.status(200).json({
      success: true,
      count: stores.length,
      data: stores
    });
  } catch (error) {
    next(error);
  }
}

async function getStockBalances(req, res, next) {
  try {
    const balances = await inventoryService.listStockBalances(
      req.query.storeId
    );

    return res.status(200).json({
      success: true,
      count: balances.length,
      data: balances
    });
  } catch (error) {
    next(error);
  }
}

async function getStockMovements(req, res, next) {
  try {
    const movements = await inventoryService.listStockMovements(
      req.query.storeId,
      req.query.limit
    );

    return res.status(200).json({
      success: true,
      count: movements.length,
      data: movements
    });
  } catch (error) {
    next(error);
  }
}

async function getStockAlerts(req, res, next) {
  try {
    const alerts = await inventoryService.listStockAlerts(
      req.query.storeId
    );

    return res.status(200).json({
      success: true,
      count: alerts.length,
      data: alerts
    });
  } catch (error) {
    next(error);
  }
}

module.exports = {
  getProducts,
  getStores,
  getStockBalances,
  getStockMovements,
  getStockAlerts
};
