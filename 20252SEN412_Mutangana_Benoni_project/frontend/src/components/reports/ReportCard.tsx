import React from 'react';

const statusStyle: Record<string, string> = {
  pending: 'bg-gray-100 text-gray-700',
  verified: 'bg-green-100 text-green-700',
  flagged: 'bg-yellow-100 text-yellow-800',
  approved: 'bg-green-100 text-green-700',
  rejected: 'bg-red-100 text-red-700'
};
const statusLabel: Record<string, string> = {
  pending: 'Pending',
  verified: 'Verified',
  flagged: 'Needs review',
  approved: 'Approved by reviewer',
  rejected: 'Rejected'
};
const flagLabel: Record<string, string> = {
  missing: 'Missing',
  duplicate: 'Duplicate',
  inconsistent: 'Inconsistent',
  out_of_range: 'Invalid mark'
};

export const StatusBadge: React.FC<{ status: string }> = ({ status }) => (
  <span className={`text-xs font-medium px-2 py-1 rounded-full ${statusStyle[status] || statusStyle.pending}`}>
    {statusLabel[status] || status}
  </span>
);

export const ReportCard: React.FC<{ report: any; showStudent?: boolean; children?: React.ReactNode }> = ({
  report,
  showStudent,
  children
}) => (
  <div className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-4 space-y-3">
    <div className="flex flex-wrap items-center justify-between gap-2">
      <div>
        <p className="font-semibold text-gray-900 dark:text-white">
          {report.classLevel} · {report.schoolYear} · Term {report.term}
        </p>
        {showStudent && (
          <p className="text-sm text-gray-600">
            {report.student?.name} ({report.student?.email})
          </p>
        )}
        <p className="text-xs text-gray-500">
          Saved {new Date(report.uploadedAt).toLocaleString()} · {report.source === 'pdf' ? 'read from PDF' : 'typed in'}
          {report.fileName ? ` · ${report.fileName}` : ''}
        </p>
      </div>
      <div className="text-right">
        <StatusBadge status={report.status} />
        <p className="text-xs text-gray-500 mt-1">
          Average {report.computedAverage ?? '–'}%
          {report.statedAverage !== null && report.statedAverage !== undefined ? ` (report says ${report.statedAverage}%)` : ''}
        </p>
      </div>
    </div>

    <table className="w-full text-sm">
      <thead>
        <tr className="text-left text-gray-500 border-b">
          <th className="py-1">Subject</th>
          <th className="py-1">Mark</th>
          <th className="py-1">Percent</th>
        </tr>
      </thead>
      <tbody>
        {(report.marks || []).map((m: any, i: number) => (
          <tr key={i} className="border-b last:border-0">
            <td className="py-1 text-gray-900 dark:text-gray-100">{m.subject}</td>
            <td className="py-1">
              {m.mark}/{m.max}
            </td>
            <td className="py-1">{m.percent ?? '–'}%</td>
          </tr>
        ))}
      </tbody>
    </table>

    {(report.flags || []).length > 0 && (
      <div className="bg-yellow-50 border border-yellow-200 rounded-md p-3">
        <p className="text-sm font-medium text-yellow-900 mb-1">Integrity checks found {report.flags.length} issue(s)</p>
        <ul className="text-sm text-yellow-900 space-y-1 list-disc pl-5">
          {report.flags.map((f: any, i: number) => (
            <li key={i}>
              <strong>{flagLabel[f.type] || f.type}:</strong> {f.message}
            </li>
          ))}
        </ul>
      </div>
    )}

    {report.reviewNote && (
      <p className="text-sm text-gray-700">
        <strong>Reviewer note:</strong> {report.reviewNote}
      </p>
    )}
    {children}
  </div>
);

export default ReportCard;
