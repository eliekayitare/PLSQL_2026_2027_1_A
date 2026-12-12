import { callJson, jsonClob } from '../config/database.js';

// Data access for quizzes. Visibility rules, answer-key gating and scoring live in pkg_quizzes
// (database/05_pkg_quizzes.sql).

export const list = (userId) => callJson('pkg_quizzes.list_quizzes', { p_user_id: userId });

export const create = (userId, { title, subject, level, description, questions }) =>
  callJson('pkg_quizzes.create_quiz', {
    p_user_id: userId,
    p_title: title,
    p_subject: subject,
    p_level: level,
    p_description: description,
    p_questions: Array.isArray(questions) && questions.length ? jsonClob(questions) : null
  });

export const get = (id, user, includeReview = false) =>
  callJson('pkg_quizzes.get_quiz', {
    p_id: id,
    p_user_id: user._id,
    p_user_role: user.role,
    p_include_review: includeReview ? 1 : 0
  });

// The client sends answers as { <questionId or index>: <string | object> }.
// Convert to the array format pkg_quizzes.submit_attempt expects:
//   [{ k: key, a: text, j: 1 when `a` is JSON text (matching / fill_blank) }]
export const normalizeAnswers = (answers) => {
  const list = [];
  if (!answers || typeof answers !== 'object') return list;
  for (const [key, value] of Object.entries(answers)) {
    if (value === undefined || value === null) continue;
    if (typeof value === 'object') {
      list.push({ k: String(key), a: JSON.stringify(value), j: 1 });
    } else {
      list.push({ k: String(key), a: String(value), j: 0 });
    }
  }
  return list;
};

export const submitAttempt = (id, user, answers, timeSpentSeconds) =>
  callJson('pkg_quizzes.submit_attempt', {
    p_quiz_id: id,
    p_user_id: user._id,
    p_user_role: user.role,
    p_answers: jsonClob(normalizeAnswers(answers)),
    p_time_spent: Number(timeSpentSeconds) || 0
  });

// Fisher-Yates
const shuffle = (items) => {
  const copy = [...items];
  for (let i = copy.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [copy[i], copy[j]] = [copy[j], copy[i]];
  }
  return copy;
};

// Apply the quiz's shuffle settings to a quiz document returned by get()
export const applyShuffle = (quiz) => {
  const settings = quiz.settings || {};
  let questions = quiz.questions || [];
  if (settings.shuffleQuestions) questions = shuffle(questions);
  if (settings.shuffleOptions) {
    questions = questions.map((q) => (Array.isArray(q.options) ? { ...q, options: shuffle(q.options) } : q));
  }
  return { ...quiz, questions };
};

export default { list, create, get, submitAttempt, normalizeAnswers, applyShuffle };
