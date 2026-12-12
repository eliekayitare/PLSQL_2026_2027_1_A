import React, { useCallback, useEffect, useState } from 'react';
import reportService from '../../services/reportService';
import ReportCard from '../reports/ReportCard';

const ReportReviewPage: React.FC = () => {
  const [reports, setReports] = useState<any[]>([]);
  const [notes, setNotes] = useState<Record<string, string>>({});
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    try {
      setReports((await reportService.flagged()) || []);
    } catch (e: any) {
      setError(e?.message || 'Could not load flagged reports');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const decide = async (id: string, decision: 'approve' | 'reject') => {
    setError(null);
    setNotice(null);
    try {
      await reportService.review(id, decision, notes[id]);
      setNotice(decision === 'approve' ? 'Report approved.' : 'Report rejected.');
      await load();
    } catch (e: any) {
      setError(e?.message || 'Could not save the review');
    }
  };

  return (
    <div className="max-w-4xl mx-auto space-y-5">
      <div>
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white">Reports to review</h1>
        <p className="text-sm text-gray-600 dark:text-gray-300">Reports the integrity checks flagged. Approve a report if the marks are correct, or reject it with a note.</p>
      </div>
      {error && <div className="p-3 rounded-md bg-red-50 text-red-700 text-sm">{error}</div>}
      {notice && <div className="p-3 rounded-md bg-green-50 text-green-700 text-sm">{notice}</div>}
      {loading && <p className="text-sm text-gray-500">Loading…</p>}
      {!loading && reports.length === 0 && <p className="text-sm text-gray-500">No reports are waiting for review.</p>}

      {reports.map((r) => (
        <ReportCard key={r._id} report={r} showStudent>
          <div className="space-y-2 pt-2 border-t">
            <textarea
              value={notes[r._id] || ''}
              onChange={(e) => setNotes({ ...notes, [r._id]: e.target.value })}
              placeholder="Note for the student (required when rejecting)"
              className="w-full border rounded-md px-3 py-2 text-sm dark:bg-gray-700"
              rows={2}
            />
            <div className="flex gap-2">
              <button onClick={() => decide(r._id, 'approve')} className="px-4 py-2 text-sm rounded-md bg-green-600 text-white hover:bg-green-700">
                Approve
              </button>
              <button onClick={() => decide(r._id, 'reject')} className="px-4 py-2 text-sm rounded-md bg-red-600 text-white hover:bg-red-700">
                Reject
              </button>
            </div>
          </div>
        </ReportCard>
      ))}
    </div>
  );
};

export default ReportReviewPage;
