import { callJson, callVoid, jsonClob } from '../config/database.js';

// Data access for rubrics (pkg_rubrics, database/08_pkg_teaching.sql).

const fields = (body) => ({
  p_title: body.title,
  p_genre: body.genre,
  p_subject: body.subject,
  p_standards: Array.isArray(body.standards) ? JSON.stringify(body.standards) : null,
  p_criteria: jsonClob(body.criteria),
  p_is_public: body.isPublic === undefined ? null : (body.isPublic ? 1 : 0)
});

export const list = (userId, genre) => callJson('pkg_rubrics.list_rubrics', { p_user_id: userId, p_genre: genre });

export const create = (userId, body) => callJson('pkg_rubrics.create_rubric', { p_user_id: userId, ...fields(body) });

export const update = (id, user, body) =>
  callJson('pkg_rubrics.update_rubric', { p_id: id, p_user_id: user._id, p_user_role: user.role, ...fields(body) });

export const remove = (id, user) =>
  callVoid('pkg_rubrics.delete_rubric', { p_id: id, p_user_id: user._id, p_user_role: user.role });

export default { list, create, update, remove };
