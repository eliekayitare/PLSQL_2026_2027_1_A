import { callJson, jsonClob } from '../config/database.js';

// Data access for school reports. The integrity rules live in pkg_reports (database/15_pkg_reports.sql).

export const submit = (userId, { classLevel, schoolYear, term, fileName, source, statedAverage, marks }) =>
  callJson('pkg_reports.submit_report', {
    p_user_id: userId,
    p_class_level: classLevel,
    p_year: Number(schoolYear),
    p_term: Number(term),
    p_file_name: fileName || null,
    p_source: source || 'manual',
    p_stated_average: statedAverage === undefined || statedAverage === null || statedAverage === '' ? null : Number(statedAverage),
    p_marks: jsonClob(marks)
  });

export const listMine = (userId) => callJson('pkg_reports.list_my_reports', { p_user_id: userId });
export const get = (userId, reportId) => callJson('pkg_reports.get_report', { p_user_id: userId, p_report_id: reportId });
export const listFlagged = (userId) => callJson('pkg_reports.list_flagged', { p_user_id: userId });

export const review = (userId, reportId, { decision, note }) =>
  callJson('pkg_reports.review_report', {
    p_user_id: userId,
    p_report_id: reportId,
    p_decision: decision,
    p_note: note || null
  });

export const marksVsQuiz = (userId) => callJson('pkg_reports.marks_vs_quiz', { p_user_id: userId });
export const requiredSubjects = (classLevel) => callJson('pkg_reports.required_subjects', { p_class_level: classLevel });

export default { submit, listMine, get, listFlagged, review, marksVsQuiz, requiredSubjects };
