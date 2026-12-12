import { callJson } from '../config/database.js';

// Data access for study progress. Business logic (streaks, goal completion, achievements,
// insights, analytics) lives in pkg_progress (database/03_pkg_progress.sql).

export const get = (userId) => callJson('pkg_progress.get_progress', { p_user_id: userId });
export const getStats = (userId) => callJson('pkg_progress.get_stats', { p_user_id: userId });

export const addStudySession = (userId, { subject, topic, duration, activityType, notes, mood, focusLevel }) =>
  callJson('pkg_progress.add_study_session', {
    p_user_id: userId,
    p_subject: subject,
    p_topic: topic,
    p_duration: parseInt(duration, 10) || 0,
    p_activity_type: activityType || 'study',
    p_notes: notes,
    p_mood: mood,
    p_focus_level: parseInt(focusLevel, 10) || 5
  });

export const addGoal = (userId, { title, description, type, category, target, deadline, subject, priority }) =>
  callJson('pkg_progress.add_goal', {
    p_user_id: userId,
    p_title: title,
    p_description: description,
    p_goal_type: type,
    p_category: category,
    p_target_value: target?.value,
    p_target_unit: target?.unit,
    p_deadline: deadline ? new Date(deadline) : null,
    p_subject: subject,
    p_priority: priority || 'medium'
  });

export const updateGoalProgress = (userId, goalId, progress) =>
  callJson('pkg_progress.update_goal_progress', { p_user_id: userId, p_goal_id: goalId, p_progress: Number(progress) });

export const getInsights = (userId) => callJson('pkg_progress.get_insights', { p_user_id: userId });
export const getAnalytics = (userId) => callJson('pkg_progress.get_analytics', { p_user_id: userId });

export default { get, getStats, addStudySession, addGoal, updateGoalProgress, getInsights, getAnalytics };
