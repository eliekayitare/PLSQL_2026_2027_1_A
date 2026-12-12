import React, { useEffect, useState } from 'react';
import reportService, { MarkRow } from '../../services/reportService';

const ALL_CLASS_LEVELS = ['S1', 'S2', 'S3', 'S4', 'S5', 'S6', 'L3', 'L4', 'L5'];

const emptyRow = (): MarkRow => ({ subject: '', mark: '', max: 100 });

const readAsBase64 = (file: File) =>
  new Promise<string>((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result).split(',')[1] || '');
    reader.onerror = () => reject(new Error('Could not read the file'));
    reader.readAsDataURL(file);
  });

interface Props {
  onSaved: (report: any) => void;
  allowedClasses?: string[];
  defaultClass?: string;
  title?: string;
}

// Add a school report: upload a PDF (optional) or type the marks. Both end in the same checks.
const ReportForm: React.FC<Props> = ({ onSaved, allowedClasses, defaultClass, title = 'Add a report' }) => {
  const classLevels = allowedClasses && allowedClasses.length ? allowedClasses : ALL_CLASS_LEVELS;

  const [classLevel, setClassLevel] = useState(defaultClass && classLevels.includes(defaultClass) ? defaultClass : classLevels[0]);
  const [schoolYear, setSchoolYear] = useState<number>(new Date().getFullYear());
  const [term, setTerm] = useState<number>(1);
  const [statedAverage, setStatedAverage] = useState<string>('');
  const [rows, setRows] = useState<MarkRow[]>([emptyRow()]);
  const [fileName, setFileName] = useState<string>('');
  const [source, setSource] = useState<'pdf' | 'manual'>('manual');
  const [required, setRequired] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  useEffect(() => {
    reportService.requiredSubjects(classLevel).then(setRequired).catch(() => setRequired([]));
  }, [classLevel]);

  const onFile = async (file?: File) => {
    if (!file) return;
    setError(null);
    setNotice(null);
    setBusy(true);
    try {
      const data = await reportService.extract(await readAsBase64(file));
      setFileName(file.name);
      setSource('pdf');
      if (data.classLevel && classLevels.includes(data.classLevel)) setClassLevel(data.classLevel);
      if (data.schoolYear) setSchoolYear(data.schoolYear);
      if (data.term) setTerm(data.term);
      if (data.statedAverage !== null && data.statedAverage !== undefined) setStatedAverage(String(data.statedAverage));
      if (data.marks?.length) setRows(data.marks.map((m: any) => ({ subject: m.subject, mark: m.mark, max: m.max })));
      setNotice(
        data.warning ||
          `Read ${data.marks.length} subject(s) from the PDF. Please check every row against your report and correct anything wrong before saving.`
      );
    } catch (e: any) {
      setError(e?.message || 'Could not read the PDF. You can type the marks instead.');
    } finally {
      setBusy(false);
    }
  };

  const updateRow = (i: number, patch: Partial<MarkRow>) => setRows(rows.map((r, idx) => (idx === i ? { ...r, ...patch } : r)));

  const addUsual = () => {
    const have = new Set(rows.map((r) => r.subject.trim().toLowerCase()));
    const extra = required.filter((s) => !have.has(s.toLowerCase())).map((s) => ({ subject: s, mark: '', max: 100 }));
    const kept = rows.filter((r) => r.subject.trim() || r.mark !== '');
    setRows([...kept, ...extra]);
  };

  const save = async () => {
    setError(null);
    const marks = rows
      .filter((r) => r.subject.trim() || r.mark !== '')
      .map((r) => ({ subject: r.subject.trim(), mark: Number(r.mark), max: Number(r.max) || 100 }));
    if (marks.length === 0) {
      setError('Add at least one subject mark');
      return;
    }
    if (marks.some((m) => !m.subject || Number.isNaN(m.mark))) {
      setError('Every row needs a subject name and a number for the mark');
      return;
    }
    setBusy(true);
    try {
      const result = await reportService.submit({
        classLevel,
        schoolYear,
        term,
        fileName: fileName || undefined,
        source,
        statedAverage: statedAverage === '' ? null : Number(statedAverage),
        marks
      });
      setRows([emptyRow()]);
      setFileName('');
      setSource('manual');
      setStatedAverage('');
      setNotice(null);
      onSaved(result);
    } catch (e: any) {
      setError(e?.message || 'Could not save the report');
    } finally {
      setBusy(false);
    }
  };

  return (
    <section className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-5 space-y-4">
      <h2 className="font-semibold text-gray-900 dark:text-white">{title}</h2>

      {error && <div className="p-3 rounded-md bg-red-50 text-red-700 text-sm">{error}</div>}
      {notice && <div className="p-3 rounded-md bg-blue-50 text-blue-800 text-sm">{notice}</div>}

      <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
        <label className="text-sm">
          Class
          <select value={classLevel} onChange={(e) => setClassLevel(e.target.value)} className="mt-1 w-full border rounded-md px-2 py-2 dark:bg-gray-700">
            {classLevels.map((c) => (
              <option key={c}>{c}</option>
            ))}
          </select>
        </label>
        <label className="text-sm">
          School year
          <input type="number" value={schoolYear} onChange={(e) => setSchoolYear(Number(e.target.value))} className="mt-1 w-full border rounded-md px-2 py-2 dark:bg-gray-700" />
        </label>
        <label className="text-sm">
          Term
          <select value={term} onChange={(e) => setTerm(Number(e.target.value))} className="mt-1 w-full border rounded-md px-2 py-2 dark:bg-gray-700">
            {[1, 2, 3].map((t) => (
              <option key={t} value={t}>
                Term {t}
              </option>
            ))}
          </select>
        </label>
        <label className="text-sm">
          Average on the report (optional)
          <input type="number" step="0.01" value={statedAverage} onChange={(e) => setStatedAverage(e.target.value)} placeholder="e.g. 71.5" className="mt-1 w-full border rounded-md px-2 py-2 dark:bg-gray-700" />
        </label>
      </div>

      <div className="border border-dashed rounded-md p-3 text-sm">
        <label className="block">
          <span className="text-gray-700 dark:text-gray-200">
            <strong>Option 1 (optional):</strong> upload your report as a PDF and the marks are read for you
          </span>
          <input type="file" accept="application/pdf" disabled={busy} onChange={(e) => onFile(e.target.files?.[0])} className="mt-2 block text-sm" />
        </label>
        <p className="text-xs text-gray-500 mt-1">
          Works for PDFs with real text. If you prefer not to upload, or your report is a scanned photo, type your marks below instead.
        </p>
      </div>

      <div>
        <div className="flex items-center justify-between mb-2">
          <h3 className="text-sm font-medium text-gray-800 dark:text-gray-100">
            <strong>Option 2:</strong> type your marks {fileName && <span className="text-gray-500">(filled from {fileName})</span>}
          </h3>
          {required.length > 0 && (
            <button onClick={addUsual} className="text-xs text-blue-700 underline">
              Add the usual {classLevel} subjects
            </button>
          )}
        </div>
        <div className="space-y-2">
          {rows.map((r, i) => (
            <div key={i} className="grid grid-cols-12 gap-2">
              <input className="col-span-6 border rounded-md px-2 py-2 text-sm dark:bg-gray-700" placeholder="Subject" value={r.subject} onChange={(e) => updateRow(i, { subject: e.target.value })} />
              <input className="col-span-3 border rounded-md px-2 py-2 text-sm dark:bg-gray-700" type="number" placeholder="Mark" value={r.mark} onChange={(e) => updateRow(i, { mark: e.target.value })} />
              <input className="col-span-2 border rounded-md px-2 py-2 text-sm dark:bg-gray-700" type="number" placeholder="Out of" value={r.max} onChange={(e) => updateRow(i, { max: e.target.value })} />
              <button onClick={() => setRows(rows.filter((_, idx) => idx !== i))} className="col-span-1 text-gray-500 hover:text-red-600" aria-label="Remove row">
                ×
              </button>
            </div>
          ))}
        </div>
        <button onClick={() => setRows([...rows, emptyRow()])} className="mt-2 text-sm text-blue-700 underline">
          Add a row
        </button>
      </div>

      <button onClick={save} disabled={busy} className="px-5 py-2 rounded-md bg-blue-600 text-white hover:bg-blue-700 disabled:opacity-50">
        {busy ? 'Working…' : 'Save and check report'}
      </button>
    </section>
  );
};

export default ReportForm;
