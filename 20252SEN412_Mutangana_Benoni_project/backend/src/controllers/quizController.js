import * as Quiz from '../models/Quiz.js';
import { sendError } from '../utils/respond.js';

// @desc    List quizzes the user can see (own, public, or shared with one of their study groups)
// @route   GET /api/quizzes
// @access  Private
export const getQuizzes = async (req, res) => {
  try {
    const data = await Quiz.list(req.user._id);
    const docs = data?.docs ?? data ?? [];
    res.json({ success: true, message: 'Quizzes fetched', data: { docs, totalDocs: data?.totalDocs ?? docs.length } });
  } catch (error) {
    sendError(res, error, 500, 'Failed to fetch quizzes', 'Get quizzes');
  }
};

// @desc    Create a quiz (optionally with questions)
// @route   POST /api/quizzes
// @access  Private
export const createQuiz = async (req, res) => {
  try {
    const quiz = await Quiz.create(req.user._id, req.body);
    res.status(201).json({ success: true, message: 'Quiz created', data: quiz });
  } catch (error) {
    sendError(res, error, 400, error.message || 'Failed to create quiz', 'Create quiz');
  }
};

// @desc    Get one quiz; answer keys only with ?review=1 and only for the creator, admins or users who attempted it
// @route   GET /api/quizzes/:id
// @access  Private
export const getQuiz = async (req, res) => {
  try {
    const includeReview = req.query.review === '1' || req.query.review === 'true';
    const quiz = await Quiz.get(req.params.id, req.user, includeReview);
    res.json({ success: true, message: 'Quiz fetched', data: Quiz.applyShuffle(quiz) });
  } catch (error) {
    sendError(res, error, 500, 'Failed to fetch quiz', 'Get quiz');
  }
};

// @desc    Submit an attempt; the database scores it and records progress
// @route   POST /api/quizzes/:id/attempts
// @access  Private
export const submitAttempt = async (req, res) => {
  try {
    const { answers, timeSpent = 0 } = req.body;
    const result = await Quiz.submitAttempt(req.params.id, req.user, answers, timeSpent);
    res.status(201).json({ success: true, message: 'Attempt submitted', data: result });
  } catch (error) {
    sendError(res, error, 400, 'Failed to submit attempt', 'Submit attempt');
  }
};

export default { getQuizzes, createQuiz, getQuiz, submitAttempt };
