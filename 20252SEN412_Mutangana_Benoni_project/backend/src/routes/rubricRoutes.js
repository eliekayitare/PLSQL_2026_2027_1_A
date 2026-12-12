import express from 'express';
import { body } from 'express-validator';
import { protect, authorize } from '../middleware/authMiddleware.js';
import { validate } from '../middleware/validateMiddleware.js';
import * as Rubric from '../models/Rubric.js';
import { sendError } from '../utils/respond.js';

const router = express.Router();

const rubricValidation = [
  body('title').isLength({ min: 2 }).withMessage('Title is required'),
  body('genre').optional().isIn(['argumentative', 'narrative', 'informative', 'other']),
  body('criteria').isArray({ min: 1 }).withMessage('At least one criterion is required')
];

// List (public or mine)
router.get('/', protect, async (req, res) => {
  try {
    const data = await Rubric.list(req.user._id, req.query.genre);
    res.json({ success: true, message: 'Rubrics', data });
  } catch (e) {
    sendError(res, e, 500, 'Failed to fetch rubrics', 'List rubrics');
  }
});

// Create (teacher/admin)
router.post('/', protect, authorize('teacher', 'manager', 'admin'), rubricValidation, validate, async (req, res) => {
  try {
    const rubric = await Rubric.create(req.user._id, req.body);
    res.status(201).json({ success: true, message: 'Rubric created', data: rubric });
  } catch (e) {
    sendError(res, e, 500, 'Failed to create rubric', 'Create rubric');
  }
});

// Update (owner or admin)
router.put('/:id', protect, authorize('teacher', 'manager', 'admin'), rubricValidation, validate, async (req, res) => {
  try {
    const rubric = await Rubric.update(req.params.id, req.user, req.body);
    res.json({ success: true, message: 'Rubric updated', data: rubric });
  } catch (e) {
    sendError(res, e, 500, 'Failed to update rubric', 'Update rubric');
  }
});

// Delete (owner or admin)
router.delete('/:id', protect, authorize('teacher', 'manager', 'admin'), async (req, res) => {
  try {
    await Rubric.remove(req.params.id, req.user);
    res.json({ success: true, message: 'Rubric deleted' });
  } catch (e) {
    sendError(res, e, 500, 'Failed to delete rubric', 'Delete rubric');
  }
});

export default router;
