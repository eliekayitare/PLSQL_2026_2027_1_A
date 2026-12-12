import { callJson, jsonClob } from '../config/database.js';

// Data access for guidance. The scoring rules live in pkg_guidance (database/19_pkg_guidance.sql).

export const listInterests = (userId) => callJson('pkg_guidance.list_interests', { p_user_id: userId });

export const setInterests = (userId, codes) =>
  callJson('pkg_guidance.set_interests', { p_user_id: userId, p_codes: jsonClob(codes) });

export const recommend = (userId, reportId) =>
  callJson('pkg_guidance.recommend', { p_user_id: userId, p_report_id: reportId || null });

export default { listInterests, setInterests, recommend };
