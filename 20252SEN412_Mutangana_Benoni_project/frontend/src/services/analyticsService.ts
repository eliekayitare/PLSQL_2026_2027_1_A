import { apiGet } from './api';

export interface DashboardData {
  summary: {
    practiceAttempts: number;
    practiceAverage: number;
    lessonsCompleted: number;
    topicsMastered: number;
    topicsImproving: number;
    topicsNeedingTeaching: number;
    quizzesTaken: number;
    quizAverage: number;
    activeDaysLast30: number;
  };
  practiceTimeline: { date: string; score: number; attempts: number }[];
  topics: { subject: string; topic: string; mastery: number; status: string }[];
  quizScores: { title: string; score: number; date: string }[];
  reports: { classLevel: string; schoolYear: number; term: number; average: number; status: string }[];
}

export const analyticsService = {
  me: async () => (await apiGet('/analytics/me')).data as DashboardData
};

export default analyticsService;
