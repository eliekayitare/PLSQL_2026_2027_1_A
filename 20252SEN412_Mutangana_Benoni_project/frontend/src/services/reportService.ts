import { apiGet, apiPost } from './api';

export interface MarkRow {
  subject: string;
  mark: number | string;
  max: number | string;
}

export const reportService = {
  extract: async (dataBase64: string) => (await apiPost('/reports/extract', { dataBase64 })).data as any,
  submit: async (payload: {
    classLevel: string;
    schoolYear: number;
    term: number;
    fileName?: string;
    source: 'pdf' | 'manual';
    statedAverage?: number | null;
    marks: { subject: string; mark: number; max: number }[];
  }) => (await apiPost('/reports', payload)).data as any,
  mine: async () => (await apiGet('/reports')).data as any[],
  get: async (id: string) => (await apiGet(`/reports/${id}`)).data as any,
  requiredSubjects: async (classLevel: string) =>
    (await apiGet(`/reports/required-subjects?classLevel=${encodeURIComponent(classLevel)}`)).data as string[],
  marksVsQuiz: async () => (await apiGet('/reports/marks-vs-quiz')).data as any[],
  flagged: async () => (await apiGet('/reports/flagged')).data as any[],
  review: async (id: string, decision: 'approve' | 'reject', note?: string) =>
    (await apiPost(`/reports/${id}/review`, { decision, note })).data as any
};

export default reportService;
