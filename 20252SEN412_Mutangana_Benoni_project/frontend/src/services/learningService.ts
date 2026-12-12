import { apiGet, apiPost } from './api';

export const learningService = {
  overview: async () => (await apiGet('/learning/overview')).data as any,
  subjects: async () => (await apiGet('/learning/subjects')).data as any[],
  subject: async (id: string) => (await apiGet(`/learning/subjects/${id}`)).data as any,
  lesson: async (id: string) => (await apiGet(`/learning/lessons/${id}`)).data as any,
  completeLesson: async (id: string) => (await apiPost(`/learning/lessons/${id}/complete`)).data as any,
  practice: async (topicId: string, count = 5) =>
    (await apiGet(`/learning/topics/${topicId}/practice?count=${count}`)).data as any,
  submitPractice: async (topicId: string, answers: { id: string; answer: number }[]) =>
    (await apiPost(`/learning/topics/${topicId}/practice`, { answers })).data as any,
  weakTopics: async (subjectId?: string) =>
    (await apiGet(`/learning/weak-topics${subjectId ? `?subjectId=${subjectId}` : ''}`)).data as any,
  advance: async (subjectId: string) => (await apiPost(`/learning/subjects/${subjectId}/advance`)).data as any,
  // content management (teachers, managers, administrators)
  createSubject: async (b: { code: string; name: string; description?: string }) =>
    (await apiPost('/learning/subjects', b)).data as any,
  createLevel: async (subjectId: string, b: { levelNo: number; name: string; requiredMastery?: number }) =>
    (await apiPost(`/learning/subjects/${subjectId}/levels`, b)).data as any,
  createTopic: async (levelId: string, b: { name: string }) =>
    (await apiPost(`/learning/levels/${levelId}/topics`, b)).data as any,
  createLesson: async (topicId: string, b: { title: string; summary?: string; content: string; example?: string }) =>
    (await apiPost(`/learning/topics/${topicId}/lessons`, b)).data as any,
  createQuestion: async (
    topicId: string,
    b: { question: string; choices: string[]; correctIndex: number; hint?: string; explanation?: string }
  ) => (await apiPost(`/learning/topics/${topicId}/questions`, b)).data as any
};

export default learningService;
