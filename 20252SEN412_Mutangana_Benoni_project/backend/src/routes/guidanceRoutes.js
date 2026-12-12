import express from 'express';
import { body } from 'express-validator';
import { protect } from '../middleware/authMiddleware.js';
import { validate } from '../middleware/validateMiddleware.js';
import * as Guidance from '../models/Guidance.js';
import { sendError } from '../utils/respond.js';

const router = express.Router();

const handle = (fn, fallback, label, message = 'OK') => async (req, res) => {
  try {
    const data = await fn(req);
    res.json({ success: true, message, data });
  } catch (e) {
    sendError(res, e, 500, fallback, label);
  }
};

router.get('/interests', protect, handle((req) => Guidance.listInterests(req.user._id), 'Failed to load interests', 'List interests'));

router.put(
  '/interests',
  protect,
  [body('codes').isArray({ max: 5 }).withMessage('Choose at most 5 interests')],
  validate,
  handle((req) => Guidance.setInterests(req.user._id, req.body.codes), 'Failed to save interests', 'Save interests', 'Interests saved')
);

// reportId is optional: without it the best usable S3, S6 or L5 report is used
router.post(
  '/recommend',
  protect,
  [body('reportId').optional({ nullable: true, checkFalsy: true }).isString()],
  validate,
  handle((req) => Guidance.recommend(req.user._id, req.body.reportId), 'Failed to build recommendations', 'Recommend')
);

export default router;
