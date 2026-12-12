import { callJson } from '../config/database.js';

// Data access for study groups (pkg_study_groups, database/06_pkg_study_groups.sql).

export const list = (userId) => callJson('pkg_study_groups.list_groups', { p_user_id: userId });

export const create = (userId, { name, subject, level, description }) =>
  callJson('pkg_study_groups.create_group', {
    p_user_id: userId,
    p_name: name,
    p_subject: subject,
    p_level: level,
    p_description: description
  });

// Raises 404 for an unknown group and 403 "Not a member of this group"
export const get = (id, userId) => callJson('pkg_study_groups.get_group', { p_id: id, p_user_id: userId });

export default { list, create, get };
