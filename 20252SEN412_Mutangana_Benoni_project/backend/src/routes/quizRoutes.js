import express from 'express';
import { protect } from '../middleware/authMiddleware.js';
import { getQuizzes, createQuiz, getQuiz, submitAttempt } from '../controllers/quizController.js';

const router = express.Router();

router.get('/', protect, getQuizzes);
router.post('/', protect, createQuiz);
router.get('/:id', protect, getQuiz);
router.post('/:id/attempts', protect, submitAttempt);

export default router;
