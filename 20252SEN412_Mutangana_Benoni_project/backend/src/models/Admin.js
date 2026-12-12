import { callJson } from '../config/database.js';

// Administration data access. The rules and role checks live in pkg_admin (database/24_pkg_admin.sql).
export const overview = (userId) => callJson('pkg_admin.overview', { p_user_id: userId });

export const listUsers = (userId, { search, role }) =>
  callJson('pkg_admin.list_users', { p_user_id: userId, p_search: search || null, p_role: role || null });

export const setRole = (userId, targetId, role) =>
  callJson('pkg_admin.set_role', { p_user_id: userId, p_target_id: targetId, p_role: role });

export const setActive = (userId, targetId, active) =>
  callJson('pkg_admin.set_active', { p_user_id: userId, p_target_id: targetId, p_active: active ? 1 : 0 });

export const listAudit = (userId, table) =>
  callJson('pkg_admin.list_audit', { p_user_id: userId, p_table: table || null });

export const listCriteria = (userId, kind) => callJson('pkg_admin.list_criteria', { p_user_id: userId, p_kind: kind });

export const saveRequirement = (userId, kind, targetId, { subject, minMark, weight }) =>
  callJson('pkg_admin.save_requirement', {
    p_user_id: userId,
    p_kind: kind,
    p_target_id: targetId,
    p_subject: subject,
    p_min_mark: Number(minMark),
    p_weight: weight === undefined || weight === '' ? 1 : Number(weight)
  });

export const deleteRequirement = (userId, kind, targetId, subject) =>
  callJson('pkg_admin.delete_requirement', { p_user_id: userId, p_kind: kind, p_target_id: targetId, p_subject: subject });

export const updateTarget = (userId, kind, targetId, { minAverage, sourceNote }) =>
  callJson('pkg_admin.update_target', {
    p_user_id: userId,
    p_kind: kind,
    p_target_id: targetId,
    p_min_average: minAverage === undefined || minAverage === '' || minAverage === null ? null : Number(minAverage),
    p_source_note: sourceNote ?? null
  });
