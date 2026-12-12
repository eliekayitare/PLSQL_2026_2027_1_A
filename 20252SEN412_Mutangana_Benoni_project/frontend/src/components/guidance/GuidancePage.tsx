import React, { useCallback, useEffect, useState } from 'react';
import guidanceService from '../../services/guidanceService';
import reportService from '../../services/reportService';
import ReportForm from '../reports/ReportForm';
import { StatusBadge } from '../reports/ReportCard';

const GUIDANCE_CLASSES = ['S3', 'S6', 'L5'];

const GuidancePage: React.FC = () => {
  const [interests, setInterests] = useState<any[]>([]);
  const [reports, setReports] = useState<any[]>([]);
  const [selectedReport, setSelectedReport] = useState<string>('');
  const [showForm, setShowForm] = useState(false);
  const [result, setResult] = useState<any>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const usable = reports.filter((r) => GUIDANCE_CLASSES.includes(r.classLevel) && r.status !== 'rejected');

  const load = useCallback(async () => {
    try {
      const [ints, reps] = await Promise.all([guidanceService.interests(), reportService.mine()]);
      setInterests(ints || []);
      setReports(reps || []);
      const first = (reps || []).find((r: any) => GUIDANCE_CLASSES.includes(r.classLevel) && r.status !== 'rejected');
      setSelectedReport((cur) => cur || (first ? first._id : ''));
      setShowForm(!first);
    } catch (e: any) {
      setError(e?.message || 'Could not load your data');
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const toggleInterest = (code: string) =>
    setInterests(interests.map((i) => (i.code === code ? { ...i, selected: !i.selected } : i)));

  const saveInterests = async () => {
    setError(null);
    setNotice(null);
    const codes = interests.filter((i) => i.selected).map((i) => i.code);
    if (codes.length > 5) {
      setError('Choose at most 5 interests');
      return;
    }
    try {
      setInterests(await guidanceService.saveInterests(codes));
      setNotice('Interests saved.');
    } catch (e: any) {
      setError(e?.message || 'Could not save interests');
    }
  };

  const getAdvice = async () => {
    setError(null);
    setNotice(null);
    setBusy(true);
    try {
      const codes = interests.filter((i) => i.selected).map((i) => i.code);
      await guidanceService.saveInterests(codes); // make sure the latest choice is used
      setResult(await guidanceService.recommend(selectedReport || null));
    } catch (e: any) {
      setError(e?.message || 'Could not build recommendations');
    } finally {
      setBusy(false);
    }
  };

  const selectedCount = interests.filter((i) => i.selected).length;

  return (
    <div className="max-w-4xl mx-auto space-y-6">
      <div>
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white">Guidance</h1>
        <p className="text-sm text-gray-600 dark:text-gray-300">
          S3 students get upper-secondary pathway advice. S6 and L5 students get university and college programme advice. The advice uses your school marks, your practice results and your interests.
        </p>
      </div>

      {error && <div className="p-3 rounded-md bg-red-50 text-red-700 text-sm">{error}</div>}
      {notice && <div className="p-3 rounded-md bg-green-50 text-green-700 text-sm">{notice}</div>}

      {/* 1. interests */}
      <section className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-5 space-y-3">
        <h2 className="font-semibold text-gray-900 dark:text-white">1. What interests you? (up to 5)</h2>
        <div className="flex flex-wrap gap-2">
          {interests.map((i) => (
            <button
              key={i.code}
              onClick={() => toggleInterest(i.code)}
              className={`px-3 py-1 rounded-full text-sm border ${i.selected ? 'bg-blue-600 text-white border-blue-600' : 'bg-white text-gray-700 border-gray-300 hover:bg-gray-50'}`}
            >
              {i.name}
            </button>
          ))}
        </div>
        <div className="flex items-center gap-3">
          <button onClick={saveInterests} className="px-3 py-1 text-sm rounded-md bg-gray-100 text-gray-800 hover:bg-gray-200">
            Save interests
          </button>
          <span className="text-xs text-gray-500">{selectedCount} chosen. You can skip this step; the advice then uses your marks only.</span>
        </div>
      </section>

      {/* 2. marks */}
      <section className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-5 space-y-3">
        <h2 className="font-semibold text-gray-900 dark:text-white">2. Your school marks</h2>
        {usable.length > 0 && (
          <label className="block text-sm">
            Use a report you already added
            <select
              value={selectedReport}
              onChange={(e) => setSelectedReport(e.target.value)}
              className="mt-1 w-full border rounded-md px-2 py-2 dark:bg-gray-700"
            >
              {usable.map((r) => (
                <option key={r._id} value={r._id}>
                  {r.classLevel} · {r.schoolYear} · Term {r.term} · {r.computedAverage ?? '–'}% · {r.status}
                </option>
              ))}
            </select>
          </label>
        )}
        {selectedReport && (
          <div className="text-sm text-gray-600">
            Report status: <StatusBadge status={(usable.find((r) => r._id === selectedReport) || {}).status || 'pending'} />
          </div>
        )}
        <button onClick={() => setShowForm(!showForm)} className="text-sm text-blue-700 underline">
          {showForm ? 'Hide the form' : usable.length ? 'Add another report (upload a PDF or type the marks)' : 'Add my report (upload a PDF or type the marks)'}
        </button>
        {showForm && (
          <ReportForm
            allowedClasses={GUIDANCE_CLASSES}
            defaultClass="S3"
            title="Add a report for guidance"
            onSaved={async (r) => {
              await load();
              setSelectedReport(r._id);
              setShowForm(false);
              setNotice(
                r.status === 'verified'
                  ? 'Report saved and verified.'
                  : 'Report saved. It has issues that a teacher will review, so the advice will be provisional.'
              );
            }}
          />
        )}
      </section>

      <button
        onClick={getAdvice}
        disabled={busy || (!selectedReport && usable.length === 0)}
        className="px-5 py-2 rounded-md bg-blue-600 text-white hover:bg-blue-700 disabled:opacity-50"
      >
        {busy ? 'Working…' : '3. Show my recommendations'}
      </button>

      {/* results */}
      {result && (
        <section className="space-y-3">
          <h2 className="font-semibold text-gray-900 dark:text-white">
            {result.kind === 'pathway' ? 'Pathways that may suit you' : 'Programmes that may suit you'}
            <span className="text-sm font-normal text-gray-500">
              {' '}
              (from your {result.report.classLevel} report, {result.report.schoolYear} term {result.report.term}, average {result.report.average ?? '–'}%)
            </span>
          </h2>
          {result.provisional && <div className="p-3 rounded-md bg-yellow-50 text-yellow-900 text-sm">{result.notice}</div>}

          {result.results.map((x: any, idx: number) => (
            <div key={x.targetId} className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-4 space-y-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="font-semibold text-gray-900 dark:text-white">
                    {idx + 1}. {x.name}
                  </p>
                  {x.institution && <p className="text-xs text-gray-500">{x.institution}</p>}
                </div>
                <div className="text-right">
                  <span className={`text-xs font-medium px-2 py-1 rounded-full ${x.eligible ? 'bg-green-100 text-green-700' : 'bg-yellow-100 text-yellow-800'}`}>
                    {x.eligible ? 'You meet the requirements' : 'Not yet eligible'}
                  </span>
                  <p className="text-xs text-gray-500 mt-1">Match score {x.score}%</p>
                </div>
              </div>
              <p className="text-sm text-gray-700 dark:text-gray-200">{x.explanation.summary}</p>
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-left text-gray-500 border-b">
                    <th className="py-1">Subject</th>
                    <th className="py-1">Your mark</th>
                    <th className="py-1">Needed</th>
                    <th className="py-1">Practice</th>
                    <th className="py-1" />
                  </tr>
                </thead>
                <tbody>
                  {(x.explanation.requirements || []).map((q: any) => (
                    <tr key={q.subject} className="border-b last:border-0">
                      <td className="py-1">{q.subject}</td>
                      <td className="py-1">{q.mark !== null && q.mark !== undefined ? `${q.mark}%` : 'not on report'}</td>
                      <td className="py-1">{q.required}%</td>
                      <td className="py-1">{q.practiceAverage !== null && q.practiceAverage !== undefined ? `${q.practiceAverage}%` : '–'}</td>
                      <td className="py-1">{q.met ? <span className="text-green-700">✓</span> : <span className="text-red-600">✗</span>}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {(x.explanation.matchedInterests || []).length > 0 && (
                <p className="text-xs text-gray-600">Matches your interests: {x.explanation.matchedInterests.join(', ')}</p>
              )}
            </div>
          ))}
          <p className="text-xs text-gray-500">
            This is guidance, not a decision. The entry requirements shown are sample values; always confirm the real requirements with your school and the institution.
          </p>
        </section>
      )}
    </div>
  );
};

export default GuidancePage;
