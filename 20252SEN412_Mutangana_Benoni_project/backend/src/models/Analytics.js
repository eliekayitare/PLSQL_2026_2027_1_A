import { callJson } from '../config/database.js';

// Data for the progress charts. All SQL lives in pkg_analytics (database/23_pkg_analytics.sql).
export const studentDashboard = (userId) => callJson('pkg_analytics.student_dashboard', { p_user_id: userId });
