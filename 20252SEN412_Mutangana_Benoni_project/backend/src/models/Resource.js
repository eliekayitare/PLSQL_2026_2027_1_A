import { callJson, callVoid, jsonClob } from '../config/database.js';

// Data access for learning resources (pkg_resources, database/07_pkg_resources.sql).

const toDate = (value) => (value ? new Date(value) : null);
const toFlag = (value) => (value === undefined || value === null ? null : (value ? 1 : 0));

// Maps a request body onto the package's parameters (shared by create and update)
const fields = (body) => ({
  p_title: body.title,
  p_description: body.description,
  p_type: body.type,
  p_subject: body.subject,
  p_category: body.category,
  p_level: body.level,
  p_author: body.author,
  p_publisher: body.publisher,
  p_published_date: toDate(body.publishedDate),
  p_url: body.url,
  p_file_url: body.fileUrl,
  p_thumbnail_url: body.thumbnailUrl,
  p_tags: Array.isArray(body.tags) ? JSON.stringify(body.tags) : null,
  p_study_group_id: body.studyGroup,
  p_is_public: toFlag(body.isPublic),
  p_metadata: jsonClob(body.metadata)
});

export const list = ({ search, subject, type, level, category, page, limit, sort }) =>
  callJson('pkg_resources.list_resources', {
    p_search: search,
    p_subject: subject,
    p_type: type,
    p_level: level,
    p_category: category,
    p_page: parseInt(page, 10) || 1,
    p_limit: parseInt(limit, 10) || 20,
    p_sort: sort
  });

// Also counts a view
export const get = (id) => callJson('pkg_resources.get_resource', { p_id: id });

export const create = (userId, body) =>
  callJson('pkg_resources.create_resource', { p_user_id: userId, ...fields(body) });

export const update = (id, userId, body) =>
  callJson('pkg_resources.update_resource', { p_id: id, p_user_id: userId, ...fields(body) });

export const remove = (id, userId) => callVoid('pkg_resources.delete_resource', { p_id: id, p_user_id: userId });

export const addRating = (id, userId, rating, review) =>
  callJson('pkg_resources.add_rating', { p_id: id, p_user_id: userId, p_rating: Number(rating), p_review: review });

export const toggleBookmark = (id, userId) => callJson('pkg_resources.toggle_bookmark', { p_id: id, p_user_id: userId });
export const recordDownload = (id) => callVoid('pkg_resources.record_download', { p_id: id });

export default { list, get, create, update, remove, addRating, toggleBookmark, recordDownload };
