import * as Progress from '../models/Progress.js';
import { sendError } from '../utils/respond.js';

// @desc    Get current user's progress
// @route   GET /api/progress
// @access  Private
export const getProgress = async (req, res) => {
  try {
    // Creates the progress row on first use
    const progress = await Progress.get(req.user._id);
    res.json({ success: true, data: progress });
  } catch (error) {
    sendError(res, error, 500, 'Failed to fetch progress', 'Get progress');
  }
};

// @desc    Get progress statistics
// @route   GET /api/progress/stats
// @access  Private
export const getProgressStats = async (req, res) => {
  try {
    const stats = await Progress.getStats(req.user._id);

    // The database returns raw timestamps; the friendly "2 hours ago" / "Tomorrow" text is built here
    const recentActivity = (stats.recentActivity || []).map(({ at, ...item }) => ({
      ...item,
      time: getTimeAgo(at || new Date())
    }));
    const upcomingTasks = (stats.upcomingTasks || []).map(({ deadline, ...task }) => ({
      ...task,
      due: deadline ? formatDeadline(deadline) : 'No deadline'
    }));

    res.json({ success: true, data: { ...stats, recentActivity, upcomingTasks } });
  } catch (error) {
    sendError(res, error, 500, 'Failed to fetch progress statistics', 'Get progress stats');
  }
};

// @desc    Add study session
// @route   POST /api/progress/sessions
// @access  Private
export const addStudySession = async (req, res) => {
  try {
    // Also updates streaks, totals and the user's statistics inside the database
    const progress = await Progress.addStudySession(req.user._id, req.body);
    res.status(201).json({ success: true, message: 'Study session added successfully', data: progress });
  } catch (error) {
    sendError(res, error, 400, 'Failed to add study session', 'Add study session');
  }
};

// @desc    Add or update goal
// @route   POST /api/progress/goals
// @access  Private
export const addGoal = async (req, res) => {
  try {
    const goal = await Progress.addGoal(req.user._id, req.body);
    res.status(201).json({ success: true, message: 'Goal added successfully', data: goal });
  } catch (error) {
    sendError(res, error, 400, 'Failed to add goal', 'Add goal');
  }
};

// @desc    Update goal progress
// @route   PUT /api/progress/goals/:goalId
// @access  Private
export const updateGoalProgress = async (req, res) => {
  try {
    const progress = await Progress.updateGoalProgress(req.user._id, req.params.goalId, req.body.progress);
    res.json({ success: true, message: 'Goal progress updated', data: progress });
  } catch (error) {
    sendError(res, error, 400, 'Failed to update goal progress', 'Update goal progress');
  }
};

// @desc    Get learning insights
// @route   GET /api/progress/insights
// @access  Private
export const getInsights = async (req, res) => {
  try {
    const insights = await Progress.getInsights(req.user._id);
    res.json({ success: true, data: { insights: insights?.insights ?? insights ?? [] } });
  } catch (error) {
    sendError(res, error, 500, 'Failed to generate insights', 'Get insights');
  }
};

// @desc    Get dashboard analytics
// @route   GET /api/progress/analytics
// @access  Private
export const getAnalytics = async (req, res) => {
  try {
    const analytics = await Progress.getAnalytics(req.user._id);
    res.json({ success: true, data: analytics });
  } catch (error) {
    sendError(res, error, 500, 'Failed to fetch analytics', 'Get analytics');
  }
};

// Helper functions
function getTimeAgo(date) {
  const seconds = Math.floor((new Date() - new Date(date)) / 1000);

  const intervals = {
    year: 31536000,
    month: 2592000,
    week: 604800,
    day: 86400,
    hour: 3600,
    minute: 60
  };

  for (const [name, secondsInInterval] of Object.entries(intervals)) {
    const interval = Math.floor(seconds / secondsInInterval);
    if (interval >= 1) {
      return `${interval} ${name}${interval !== 1 ? 's' : ''} ago`;
    }
  }

  return 'just now';
}

function formatDeadline(date) {
  const deadline = new Date(date);
  const today = new Date();
  const tomorrow = new Date(today);
  tomorrow.setDate(tomorrow.getDate() + 1);

  if (deadline.toDateString() === today.toDateString()) return 'Today';
  if (deadline.toDateString() === tomorrow.toDateString()) return 'Tomorrow';

  const daysUntil = Math.ceil((deadline - today) / (1000 * 60 * 60 * 24));
  if (daysUntil > 0 && daysUntil <= 7) return `In ${daysUntil} days`;
  if (daysUntil > 7) return deadline.toLocaleDateString();

  return 'Overdue';
}
