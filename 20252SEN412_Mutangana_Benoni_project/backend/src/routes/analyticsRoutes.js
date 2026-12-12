import express from 'express';
import { protect } from '../middleware/authMiddleware.js';
import * as Analytics from '../models/Analytics.js';
import { sendError } from '../utils/respond.js';

const router = express.Router();

router.get('/me', protect, async (req, res) => {
  try {
    const data = await Analytics.studentDashboard(req.user._id);
    res.json({ success: true, message: 'Progress analytics', data });
  } catch (e) {
    sendError(res, e, 500, 'Failed to load progress analytics', 'Analytics');
  }
});

export default router;
