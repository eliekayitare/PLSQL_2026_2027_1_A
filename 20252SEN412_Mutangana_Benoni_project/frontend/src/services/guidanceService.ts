import { apiGet, apiPost, apiPut } from './api';

export const guidanceService = {
  interests: async () => (await apiGet('/guidance/interests')).data as any[],
  saveInterests: async (codes: string[]) => (await apiPut('/guidance/interests', { codes })).data as any[],
  recommend: async (reportId?: string | null) => (await apiPost('/guidance/recommend', { reportId: reportId || null })).data as any
};

export default guidanceService;
