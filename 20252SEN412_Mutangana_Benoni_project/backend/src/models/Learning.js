import { callJson, clob, jsonClob } from '../config/database.js';

// Data access for the learning module. The rules (mastery, weak topics, level unlock) live in
// pkg_learning (database/11_pkg_learning.sql).

export const listSubjects = (userId) => callJson('pkg_learning.list_subjects', { p_user_id: userId });

export const getSubject = (userId, subjectId) =>
  callJson('pkg_learning.get_subject', { p_user_id: userId, p_subject_id: subjectId });

export const getLesson = (userId, lessonId) =>
  callJson('pkg_learning.get_lesson', { p_user_id: userId, p_lesson_id: lessonId });

export const completeLesson = (userId, lessonId) =>
  callJson('pkg_learning.complete_lesson', { p_user_id: userId, p_lesson_id: lessonId });

export const getPractice = (userId, topicId, count) =>
  callJson('pkg_learning.get_practice', {
    p_user_id: userId,
    p_topic_id: topicId,
    p_count: count ? parseInt(count, 10) : null
  });

// answers: [{ id, answer }]
export const submitPractice = (userId, topicId, answers) =>
  callJson('pkg_learning.submit_practice', {
    p_user_id: userId,
    p_topic_id: topicId,
    p_answers: jsonClob(answers)
  });

export const weakTopics = (userId, subjectId) =>
  callJson('pkg_learning.weak_topics', { p_user_id: userId, p_subject_id: subjectId || null });

export const advanceLevel = (userId, subjectId) =>
  callJson('pkg_learning.advance_level', { p_user_id: userId, p_subject_id: subjectId });

export const getOverview = (userId) => callJson('pkg_learning.get_overview', { p_user_id: userId });

// ---- content management (teachers / administrators) ----
export const createSubject = (userId, { code, name, description }) =>
  callJson('pkg_learning.create_subject', {
    p_user_id: userId,
    p_code: code,
    p_name: name,
    p_description: description || null
  });

export const createLevel = (userId, subjectId, { levelNo, name, requiredMastery }) =>
  callJson('pkg_learning.create_level', {
    p_user_id: userId,
    p_subject_id: subjectId,
    p_level_no: Number(levelNo),
    p_name: name,
    p_required: requiredMastery === undefined ? null : Number(requiredMastery)
  });

export const createTopic = (userId, levelId, { name, sortOrder }) =>
  callJson('pkg_learning.create_topic', {
    p_user_id: userId,
    p_level_id: levelId,
    p_name: name,
    p_sort_order: sortOrder === undefined ? null : Number(sortOrder)
  });

export const createLesson = (userId, topicId, { title, summary, content, example }) =>
  callJson('pkg_learning.create_lesson', {
    p_user_id: userId,
    p_topic_id: topicId,
    p_title: title,
    p_summary: summary || null,
    p_content: clob(content),
    p_example: clob(example)
  });

export const createQuestion = (userId, topicId, { question, choices, correctIndex, hint, explanation, difficulty }) =>
  callJson('pkg_learning.create_question', {
    p_user_id: userId,
    p_topic_id: topicId,
    p_question: question,
    p_choices: jsonClob(choices),
    p_correct_index: Number(correctIndex),
    p_hint: hint || null,
    p_explanation: explanation || null,
    p_difficulty: difficulty || null
  });

export default {
  listSubjects, getSubject, getLesson, completeLesson, getPractice, submitPractice,
  weakTopics, advanceLevel, getOverview,
  createSubject, createLevel, createTopic, createLesson, createQuestion
};
