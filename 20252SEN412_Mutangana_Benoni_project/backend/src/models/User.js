import bcrypt from 'bcryptjs';
import { callJson, callVoid, jsonClob } from '../config/database.js';

// Data access for users. All SQL lives in the PL/SQL package pkg_users (database/04_pkg_users.sql).
// Password hashing stays here: the database only ever sees bcrypt hashes.

const SALT_ROUNDS = 12;

export const hashPassword = (password) => bcrypt.hash(password, SALT_ROUNDS);
export const matchPassword = (plain, hash) => bcrypt.compare(plain, hash);

export const register = async ({ firstName, lastName, email, password, role, academicLevel, institution, verifyToken, verifyExpire }) =>
  callJson('pkg_users.register_user', {
    p_first_name: firstName,
    p_last_name: lastName,
    p_email: email,
    p_password_hash: await hashPassword(password),
    p_role: role,
    p_academic_level: academicLevel,
    p_institution_name: typeof institution === 'string' ? institution : institution?.name,
    p_institution_type: typeof institution === 'object' ? institution?.type : null,
    p_verify_token: verifyToken,
    p_verify_expire: verifyExpire
  });

// User plus `passwordHash`, or null
export const findAuthByEmail = (email) => callJson('pkg_users.get_auth_by_email', { p_email: email });
// User for the auth middleware / sockets, or null
export const getSessionUser = (id) => callJson('pkg_users.get_session_user', { p_id: id });
export const getMe = (id) => callJson('pkg_users.get_me', { p_id: id });

export const recordLoginFailure = (id) => callVoid('pkg_users.record_login_failure', { p_id: id });
export const recordLoginSuccess = (id) => callVoid('pkg_users.record_login_success', { p_id: id });

export const verifyEmail = (tokenHash) => callVoid('pkg_users.verify_email', { p_token_hash: tokenHash });
export const setVerificationToken = (id, tokenHash, expire) =>
  callVoid('pkg_users.set_verification_token', { p_id: id, p_token_hash: tokenHash, p_expire: expire });
export const setResetToken = (id, tokenHash, expire) =>
  callVoid('pkg_users.set_reset_token', { p_id: id, p_token_hash: tokenHash, p_expire: expire });
export const resetPassword = async (tokenHash, password) =>
  callVoid('pkg_users.reset_password', { p_token_hash: tokenHash, p_password_hash: await hashPassword(password) });
export const changePassword = async (id, password) =>
  callVoid('pkg_users.change_password', { p_id: id, p_password_hash: await hashPassword(password) });

export const list = ({ search, role, isActive, sortBy, sortOrder, page, limit }) =>
  callJson('pkg_users.list_users', {
    p_search: search,
    p_role: role,
    p_is_active: isActive === undefined || isActive === '' ? null : (isActive === true || isActive === 'true' ? 1 : 0),
    p_sort_by: sortBy,
    p_sort_order: sortOrder,
    p_page: Number(page) || 1,
    p_limit: Number(limit) || 10
  });

export const getProfile = (id) => callJson('pkg_users.get_profile', { p_id: id });

// Keys that live in the JSON `profile` column; everything else in the body is ignored
const PROFILE_KEYS = ['location', 'dateOfBirth', 'subjects', 'learningStyle', 'preferredStudyTime', 'studyEnvironment', 'aiProfile', 'notifications'];

const pickProfilePatch = (body) => {
  const patch = {};
  for (const key of PROFILE_KEYS) {
    if (body[key] !== undefined) patch[key] = body[key];
  }
  return Object.keys(patch).length ? patch : null;
};

export const updateProfile = (id, body) =>
  callJson('pkg_users.update_profile', {
    p_id: id,
    p_first_name: body.firstName,
    p_last_name: body.lastName,
    p_phone: body.phone,
    p_bio: body.bio,
    p_avatar_url: body.avatar?.url,
    p_avatar_public_id: body.avatar?.public_id,
    p_academic_level: body.academicLevel,
    p_institution_name: body.institution?.name,
    p_institution_type: body.institution?.type,
    p_institution_dept: body.institution?.department,
    p_profile_patch: jsonClob(pickProfilePatch(body))
  });

// Learning preferences: motivationFactors is stored inside aiProfile
export const updatePreferences = (id, { learningStyle, preferredStudyTime, studyEnvironment, motivationFactors, subjects }) => {
  const patch = {};
  if (learningStyle) patch.learningStyle = learningStyle;
  if (preferredStudyTime) patch.preferredStudyTime = preferredStudyTime;
  if (studyEnvironment) patch.studyEnvironment = studyEnvironment;
  if (subjects) patch.subjects = subjects;
  if (motivationFactors) patch.aiProfile = { motivationFactors };
  return callJson('pkg_users.update_profile_json', { p_id: id, p_profile_patch: jsonClob(patch) });
};

export const getStatistics = (id) => callJson('pkg_users.get_statistics', { p_id: id });
export const setRole = (id, role, permissions) =>
  callJson('pkg_users.set_role', { p_id: id, p_role: role, p_permissions: jsonClob(permissions) });
export const setStatus = (id, isActive) => callJson('pkg_users.set_status', { p_id: id, p_is_active: isActive ? 1 : 0 });
export const search = (query, role, limit) =>
  callJson('pkg_users.search_users', { p_query: query, p_role: role, p_limit: Number(limit) || 10 });
export const addFriend = (userId, friendId) => callVoid('pkg_users.add_friend', { p_user_id: userId, p_friend_id: friendId });

export default {
  register, findAuthByEmail, getSessionUser, getMe, recordLoginFailure, recordLoginSuccess,
  verifyEmail, setVerificationToken, setResetToken, resetPassword, changePassword, list,
  getProfile, updateProfile, updatePreferences, getStatistics, setRole, setStatus, search, addFriend,
  hashPassword, matchPassword
};
