import React, { useCallback, useEffect, useState } from 'react';
import reportService from '../../services/reportService';
import ReportCard from './ReportCard';
import ReportForm from './ReportForm';

const ReportsPage: React.FC = () => {
  const [reports, setReports] = useState<any[]>([]);
  const [comparison, setComparison] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState<any>(null);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      const [list, cmp] = await Promise.all([reportService.mine(), reportService.marksVsQuiz()]);
      setReports(list || []);
      setComparison(cmp || []);
    } catch (e: any) {
      setError(e?.message || 'Could not load your reports');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  return (
    <div className="max-w-5xl mx-auto space-y-8">
      <div>
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white">School reports</h1>
        <p className="text-sm text-gray-600 dark:text-gray-300">
          Add the marks from your school report. The system checks them for missing subjects, duplicates and marks that do not add up.
        </p>
      </div>

      {error && <div className="p-3 rounded-md bg-red-50 text-red-700 text-sm">{error}</div>}

      <ReportForm
        onSaved={(r) => {
          setSaved(r);
          load();
        }}
      />

      {saved && (
        <section className="space-y-2">
          <h2 className="font-semibold text-gray-900 dark:text-white">Result of the checks</h2>
          <ReportCard report={saved} />
          {saved.status === 'flagged' && (
            <p className="text-sm text-gray-600">
              A teacher will review this report. You can still ask for guidance, but the advice is marked provisional until it is verified or approved.
            </p>
          )}
        </section>
      )}

      <section className="space-y-3">
        <h2 className="font-semibold text-gray-900 dark:text-white">My reports</h2>
        {loading && <p className="text-sm text-gray-500">Loading…</p>}
        {!loading && reports.length === 0 && <p className="text-sm text-gray-500">You have not added any report yet.</p>}
        {reports.map((r) => (
          <ReportCard key={r._id} report={r} />
        ))}
      </section>

      <section className="space-y-3">
        <h2 className="font-semibold text-gray-900 dark:text-white">School marks compared with your practice</h2>
        {comparison.length === 0 ? (
          <p className="text-sm text-gray-500">This appears once you have a verified report and enough practice in the same subject.</p>
        ) : (
          <div className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-gray-500 border-b">
                  <th className="p-3">Subject</th>
                  <th className="p-3">School marks over time</th>
                  <th className="p-3">Practice average</th>
                  <th className="p-3">Difference</th>
                </tr>
              </thead>
              <tbody>
                {comparison.map((c) => (
                  <tr key={c.subject} className="border-b last:border-0">
                    <td className="p-3 font-medium">{c.subject}</td>
                    <td className="p-3">{(c.schoolMarks || []).map((m: any) => `${m.classLevel} ${m.schoolYear} T${m.term}: ${m.percent}%`).join(' → ')}</td>
                    <td className="p-3">{c.practiceAverage !== null && c.practiceAverage !== undefined ? `${c.practiceAverage}%` : 'Not enough practice yet'}</td>
                    <td className="p-3">{c.gap !== null && c.gap !== undefined ? `${c.gap > 0 ? '+' : ''}${c.gap}` : '–'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  );
};

export default ReportsPage;
