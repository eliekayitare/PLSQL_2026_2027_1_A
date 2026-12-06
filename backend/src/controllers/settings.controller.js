const settingsService = require("../services/settings.service");

async function listThresholds(req, res, next) {
  try {
    const data = await settingsService.listThresholds(req.user);
    return res.status(200).json({ success: true, data });
  } catch (error) {
    return next(error);
  }
}

async function setThreshold(req, res, next) {
  try {
    const data = await settingsService.setThreshold(req.user, req.body);
    return res.status(200).json({
      success: true,
      message: "Stock threshold saved successfully.",
      data,
    });
  } catch (error) {
    return next(error);
  }
}

module.exports = { listThresholds, setThreshold };
