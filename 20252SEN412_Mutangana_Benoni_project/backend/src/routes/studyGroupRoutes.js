import express from 'express';
import { protect } from '../middleware/authMiddleware.js';
import * as StudyGroup from '../models/StudyGroup.js';
import { sendError } from '../utils/respond.js';

const router = express.Router();

// List study groups for current user (creator or member)
const getStudyGroups = async (req, res) => {
  try {
    const data = await StudyGroup.list(req.user._id);
    res.json({ success: true, message: 'Study groups fetched', data });
  } catch (e) {
    sendError(res, e, 500, 'Failed to fetch study groups', 'Get study groups');
  }
};

// Create a study group and add current user as creator and admin member
const createStudyGroup = async (req, res) => {
  try {
    const group = await StudyGroup.create(req.user._id, req.body);
    res.status(201).json({ success: true, message: 'Study group created', data: group });
  } catch (e) {
    sendError(res, e, 400, e.message || 'Failed to create group', 'Create study group');
  }
};

router.get('/', protect, getStudyGroups);
router.post('/', protect, createStudyGroup);

// Get a single group with members (requires membership)
router.get('/:id', protect, async (req, res) => {
  try {
    const group = await StudyGroup.get(req.params.id, req.user._id);
    res.json({ success: true, message: 'Group fetched', data: group });
  } catch (e) {
    sendError(res, e, 500, 'Failed to fetch group', 'Get study group');
  }
});

export default router;
