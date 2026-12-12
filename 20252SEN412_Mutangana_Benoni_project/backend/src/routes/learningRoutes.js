import express from 'express';
import { body } from 'express-validator';
import { protect, authorize } from '../middleware/authMiddleware.js';
import { validate } from '../middleware/validateMiddleware.js';
import * as Learning from '../models/Learning.js';
import { sendError } from '../utils/respond.js';

const router = express.Router();
const staff = authorize('teacher', 'manager', 'admin');

// Small helper so every route reads the same
const handle = (fn, fallback, label, status = 200, message = 'OK') => async (req, res) => {
  try {
    const data = await fn(req);
    res.status(status).json({ success: true, message, data });
  } catch (e) {
    sendError(res, e, 500, fallback, label);
  }
};

// ---- student ----
router.get('/overview', protect, handle((req) => Learning.getOverview(req.user._id), 'Failed to load overview', 'Learning overview'));
router.get('/subjects', protect, handle((req) => Learning.listSubjects(req.user._id), 'Failed to load subjects', 'List subjects'));
router.get('/subjects/:id', protect, handle((req) => Learning.getSubject(req.user._id, req.params.id), 'Failed to load subject', 'Get subject'));
router.get('/weak-topics', protect, handle((req) => Learning.weakTopics(req.user._id, req.query.subjectId), 'Failed to load weak topics', 'Weak topics'));
router.post('/subjects/:id/advance', protect, handle((req) => Learning.advanceLevel(req.user._id, req.params.id), 'Failed to change level', 'Advance level', 200, 'Level unlocked'));

router.get('/lessons/:id', protect, handle((req) => Learning.getLesson(req.user._id, req.params.id), 'Failed to load lesson', 'Get lesson'));
router.post('/lessons/:id/complete', protect, handle((req) => Learning.completeLesson(req.user._id, req.params.id), 'Failed to save lesson progress', 'Complete lesson', 200, 'Lesson completed'));

router.get('/topics/:id/practice', protect, handle((req) => Learning.getPractice(req.user._id, req.params.id, req.query.count), 'Failed to load practice questions', 'Get practice'));
router.post(
  '/topics/:id/practice',
  protect,
  [body('answers').isArray({ min: 1 }).withMessage('answers must be a non-empty array')],
  validate,
  handle((req) => Learning.submitPractice(req.user._id, req.params.id, req.body.answers), 'Failed to submit practice', 'Submit practice', 200, 'Practice submitted')
);

// ---- content management ----
router.post(
  '/subjects',
  protect, staff,
  [body('code').isLength({ min: 2, max: 20 }), body('name').isLength({ min: 2, max: 100 })],
  validate,
  handle((req) => Learning.createSubject(req.user._id, req.body), 'Failed to create subject', 'Create subject', 201, 'Subject created')
);
router.post(
  '/subjects/:id/levels',
  protect, staff,
  [body('levelNo').isInt({ min: 1 }), body('name').isLength({ min: 2, max: 100 }), body('requiredMastery').optional().isFloat({ min: 1, max: 100 })],
  validate,
  handle((req) => Learning.createLevel(req.user._id, req.params.id, req.body), 'Failed to create level', 'Create level', 201, 'Level created')
);
router.post(
  '/levels/:id/topics',
  protect, staff,
  [body('name').isLength({ min: 2, max: 150 })],
  validate,
  handle((req) => Learning.createTopic(req.user._id, req.params.id, req.body), 'Failed to create topic', 'Create topic', 201, 'Topic created')
);
router.post(
  '/topics/:id/lessons',
  protect, staff,
  [body('title').isLength({ min: 2, max: 200 }), body('content').isLength({ min: 10 })],
  validate,
  handle((req) => Learning.createLesson(req.user._id, req.params.id, req.body), 'Failed to create lesson', 'Create lesson', 201, 'Lesson created')
);
router.post(
  '/topics/:id/questions',
  protect, staff,
  [
    body('question').isLength({ min: 3, max: 1000 }),
    body('choices').isArray({ min: 2, max: 6 }),
    body('correctIndex').isInt({ min: 0, max: 5 })
  ],
  validate,
  handle((req) => Learning.createQuestion(req.user._id, req.params.id, req.body), 'Failed to create question', 'Create question', 201, 'Question created')
);

export default router;
