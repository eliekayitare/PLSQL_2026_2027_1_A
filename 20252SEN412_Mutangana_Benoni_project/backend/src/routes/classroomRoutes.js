import express from 'express';
import { protect, authorize } from '../middleware/authMiddleware.js';
import * as Classroom from '../models/Classroom.js';
import * as Assignment from '../models/Assignment.js';
import { sendError } from '../utils/respond.js';

const router = express.Router();
const teachers = authorize('teacher', 'manager', 'admin');

// Classrooms
router.get('/', protect, teachers, async (req, res) => {
  try {
    const data = await Classroom.list(req.user._id);
    res.json({ success: true, message: 'Classrooms', data });
  } catch (e) {
    sendError(res, e, 500, 'Failed to fetch classrooms', 'List classrooms');
  }
});

router.post('/', protect, teachers, async (req, res) => {
  try {
    const cls = await Classroom.create(req.user._id, req.body);
    res.status(201).json({ success: true, message: 'Classroom created', data: cls });
  } catch (e) {
    sendError(res, e, 500, 'Failed to create classroom', 'Create classroom');
  }
});

router.put('/:id', protect, teachers, async (req, res) => {
  try {
    const cls = await Classroom.update(req.params.id, req.user._id, req.body);
    res.json({ success: true, message: 'Updated', data: cls });
  } catch (e) {
    sendError(res, e, 500, 'Failed to update classroom', 'Update classroom');
  }
});

router.delete('/:id', protect, teachers, async (req, res) => {
  try {
    await Classroom.remove(req.params.id, req.user._id);
    res.json({ success: true, message: 'Deleted' });
  } catch (e) {
    sendError(res, e, 500, 'Failed to delete classroom', 'Delete classroom');
  }
});

// Assignments (the classroom must belong to the calling teacher)
router.get('/:id/assignments', protect, teachers, async (req, res) => {
  try {
    const data = await Assignment.listForClassroom(req.params.id, req.user._id);
    res.json({ success: true, message: 'Assignments', data });
  } catch (e) {
    sendError(res, e, 500, 'Failed to fetch assignments', 'List assignments');
  }
});

router.post('/:id/assignments', protect, teachers, async (req, res) => {
  try {
    const asg = await Assignment.create(req.params.id, req.user._id, req.body);
    res.status(201).json({ success: true, message: 'Assignment created', data: asg });
  } catch (e) {
    sendError(res, e, 500, 'Failed to create assignment', 'Create assignment');
  }
});

export default router;
