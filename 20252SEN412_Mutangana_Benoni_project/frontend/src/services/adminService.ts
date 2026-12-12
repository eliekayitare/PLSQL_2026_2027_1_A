import { apiGet, apiPut, apiDelete } from './api';

export const adminService = {
  overview: async () => (await apiGet('/admin/overview')).data as any,
  users: async (search = '', role = '') =>
    (await apiGet(`/admin/users?search=${encodeURIComponent(search)}&role=${encodeURIComponent(role)}`)).data as any[],
  setRole: async (id: string, role: string) => (await apiPut(`/admin/users/${id}/role`, { role })).data as any,
  setActive: async (id: string, active: boolean) => (await apiPut(`/admin/users/${id}/active`, { active })).data as any,
  audit: async (table = '') => (await apiGet(`/admin/audit?table=${encodeURIComponent(table)}`)).data as any[],
  criteria: async (kind: 'pathway' | 'programme') => (await apiGet(`/admin/criteria/${kind}`)).data as any[],
  saveRequirement: async (kind: string, id: string, body: { subject: string; minMark: number; weight?: number }) =>
    (await apiPut(`/admin/criteria/${kind}/${id}/requirements`, body)).data as any,
  deleteRequirement: async (kind: string, id: string, subject: string) =>
    (await apiDelete(`/admin/criteria/${kind}/${id}/requirements?subject=${encodeURIComponent(subject)}`)).data as any,
  updateTarget: async (kind: string, id: string, body: { minAverage?: number | null; sourceNote?: string }) =>
    (await apiPut(`/admin/criteria/${kind}/${id}`, body)).data as any
};

export default adminService;
