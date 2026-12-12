import express from 'express';
import { body } from 'express-validator';
import { protect, authorize } from '../middleware/authMiddleware.js';
import { validate } from '../middleware/validateMiddleware.js';
import * as Report from '../models/Report.js';
import { extractFromPdf } from '../services/reportExtractor.js';
import { sendError } from '../utils/respond.js';

const router = express.Router();
const staff = authorize('teacher', 'manager', 'admin');

const handle = (fn, fallback, label, status = 200, message = 'OK') => async (req, res) => {
  try {
    const data = await fn(req);
    res.status(status).json({ success: true, message, data });
  } catch (e) {
    if (e?.status && !e.isDbError) {
      return res.status(e.status).json({ success: false, message: e.message });
    }
    sendError(res, e, 500, fallback, label);
  }
};

// Read the marks out of an uploaded PDF (sent as base64 JSON). Nothing is saved yet.
router.post(
  '/extract',
  protect,
  [body('dataBase64').isString().isLength({ min: 20 }).withMessage('A PDF file is required')],
  validate,
  handle((req) => extractFromPdf(req.body.dataBase64), 'Could not read the PDF', 'Extract report')
);

router.get('/required-subjects', protect, handle((req) => Report.requiredSubjects(req.query.classLevel), 'Failed to load subjects', 'Required subjects'));
router.get('/marks-vs-quiz', protect, handle((req) => Report.marksVsQuiz(req.user._id), 'Failed to load comparison', 'Marks vs quiz'));
router.get('/flagged', protect, staff, handle((req) => Report.listFlagged(req.user._id), 'Failed to load flagged reports', 'Flagged reports'));
router.get('/', protect, handle((req) => Report.listMine(req.user._id), 'Failed to load reports', 'List reports'));

router.post(
  '/',
  protect,
  [
    body('classLevel').isIn(['S1', 'S2', 'S3', 'S4', 'S5', 'S6', 'L3', 'L4', 'L5']),
    body('schoolYear').isInt({ min: 2000, max: 2100 }),
    body('term').isInt({ min: 1, max: 3 }),
    body('marks').isArray({ min: 1, max: 30 }).withMessage('Add between 1 and 30 subject marks'),
    body('statedAverage').optional({ nullable: true, checkFalsy: true }).isFloat({ min: 0, max: 100 })
  ],
  validate,
  handle((req) => Report.submit(req.user._id, req.body), 'Failed to save report', 'Submit report', 201, 'Report saved')
);

router.get('/:id', protect, handle((req) => Report.get(req.user._id, req.params.id), 'Failed to load report', 'Get report'));
router.post(
  '/:id/review',
  protect,
  staff,
  [body('decision').isIn(['approve', 'reject'])],
  validate,
  handle((req) => Report.review(req.user._id, req.params.id, req.body), 'Failed to review report', 'Review report', 200, 'Review saved')
);

export default router;
