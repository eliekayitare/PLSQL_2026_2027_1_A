import React, { useCallback, useEffect, useState } from 'react';
import { useAuth } from '../../contexts/AuthContext';
import adminService from '../../services/adminService';

type Tab = 'overview' | 'users' | 'criteria' | 'activity';
const TABS: { id: Tab; label: string }[] = [
  { id: 'overview', label: 'Overview' },
  { id: 'users', label: 'Users' },
  { id: 'criteria', label: 'Entry criteria' },
  { id: 'activity', label: 'Activity log' }
];
const ROLES = ['student', 'teacher', 'manager', 'admin'];
const SUBJECTS = ['Mathematics', 'English', 'Kinyarwanda', 'Biology', 'Chemistry', 'Physics', 'Geography', 'History'];

const card = 'bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-5';
const input = 'border border-gray-300 rounded-md px-2 py-1 text-sm dark:bg-gray-700';
const btn = 'px-3 py-1 text-sm rounded-md bg-blue-600 text-white hover:bg-blue-700 disabled:opacity-50';
const errText = (e: unknown) => (e instanceof Error ? e.message : 'Something went wrong');

const Banner: React.FC<{ error?: string; notice?: string }> = ({ error, notice }) => (
  <>
    {error && <div className="p-3 rounded-md bg-red-50 text-red-700 text-sm">{error}</div>}
    {notice && <div className="p-3 rounded-md bg-green-50 text-green-700 text-sm">{notice}</div>}
  </>
);

// ---------------- Overview ----------------
const Overview: React.FC = () => {
  const [d, setD] = useState<any>(null);
  const [error, setError] = useState('');
  useEffect(() => {
    adminService.overview().then(setD).catch((e) => setError(errText(e)));
  }, []);
  if (error) return <Banner error={error} />;
  if (!d) return <p className="text-sm text-gray-500">Loading…</p>;
  const roles = d.activeUsersByRole || {};
  const tiles: [string, number | string][] = [
    ['Students', roles.student ?? 0],
    ['Teachers', roles.teacher ?? 0],
    ['Managers', roles.manager ?? 0],
    ['Administrators', roles.admin ?? 0],
    ['New users (7 days)', d.newUsersLast7Days],
    ['Deactivated accounts', d.deactivatedUsers],
    ['Reports awaiting review', d.reportsAwaitingReview],
    ['Reports in total', d.reportsTotal],
    ['Practice attempts (7 days)', d.practiceAttemptsLast7Days],
    ['Topics / questions', `${d.topics} / ${d.topicQuestions}`],
    ['Quizzes', d.quizzes],
    ['Resources', d.resources],
    ['Pathways', d.pathways],
    ['Programmes', d.programmes]
  ];
  return (
    <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
      {tiles.map(([label, value]) => (
        <div key={label} className={card}>
          <p className="text-xs text-gray-500 dark:text-gray-400">{label}</p>
          <p className="text-2xl font-semibold text-gray-900 dark:text-white mt-1">{value}</p>
        </div>
      ))}
    </div>
  );
};

// ---------------- Users ----------------
const Users: React.FC<{ meId?: string }> = ({ meId }) => {
  const [users, setUsers] = useState<any[]>([]);
  const [search, setSearch] = useState('');
  const [role, setRole] = useState('');
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  const load = useCallback(async () => {
    try {
      setUsers(await adminService.users(search, role));
      setError('');
    } catch (e) {
      setError(errText(e));
    }
  }, [search, role]);

  useEffect(() => {
    const t = setTimeout(load, 250);
    return () => clearTimeout(t);
  }, [load]);

  const change = async (fn: () => Promise<unknown>, ok: string) => {
    setNotice('');
    try {
      await fn();
      setNotice(ok);
      await load();
    } catch (e) {
      setError(errText(e));
    }
  };

  return (
    <div className="space-y-3">
      <Banner error={error} notice={notice} />
      <div className="flex flex-wrap gap-2">
        <input className={`${input} w-64`} placeholder="Search name or email" value={search} onChange={(e) => setSearch(e.target.value)} />
        <select className={input} value={role} onChange={(e) => setRole(e.target.value)}>
          <option value="">All roles</option>
          {ROLES.map((r) => (
            <option key={r}>{r}</option>
          ))}
        </select>
      </div>
      <div className={`${card} overflow-x-auto p-0`}>
        <table className="w-full text-sm">
          <thead>
            <tr className="text-left text-gray-500 border-b">
              <th className="p-3">Name</th>
              <th className="p-3">Email</th>
              <th className="p-3">Role</th>
              <th className="p-3">Last login</th>
              <th className="p-3">Account</th>
            </tr>
          </thead>
          <tbody className="text-gray-800 dark:text-gray-100">
            {users.map((u) => (
              <tr key={u._id} className="border-b last:border-0">
                <td className="p-3 font-medium">{u.fullName}</td>
                <td className="p-3">{u.email}</td>
                <td className="p-3">
                  <select
                    className={input}
                    value={u.role}
                    disabled={u._id === meId}
                    onChange={(e) => change(() => adminService.setRole(u._id, e.target.value), `Role of ${u.fullName} changed`)}
                  >
                    {ROLES.map((r) => (
                      <option key={r}>{r}</option>
                    ))}
                  </select>
                </td>
                <td className="p-3">{u.lastLogin ? new Date(u.lastLogin).toLocaleString() : 'never'}</td>
                <td className="p-3">
                  <button
                    disabled={u._id === meId}
                    onClick={() => change(() => adminService.setActive(u._id, !u.isActive), u.isActive ? `${u.fullName} deactivated` : `${u.fullName} activated`)}
                    className={`px-2 py-1 text-xs rounded-full ${u.isActive ? 'bg-green-100 text-green-800' : 'bg-red-100 text-red-800'} disabled:opacity-50`}
                  >
                    {u.isActive ? 'Active (click to deactivate)' : 'Deactivated (click to activate)'}
                  </button>
                </td>
              </tr>
            ))}
            {users.length === 0 && (
              <tr>
                <td colSpan={5} className="p-4 text-gray-500">No users found.</td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
};

// ---------------- Criteria ----------------
const RequirementRow: React.FC<{ kind: 'pathway' | 'programme'; targetId: string; req: any; onChanged: (msg: string) => void; onError: (m: string) => void }> = ({ kind, targetId, req, onChanged, onError }) => {
  const [min, setMin] = useState(String(req.minMark));
  const [weight, setWeight] = useState(String(req.weight));
  const save = async () => {
    try {
      await adminService.saveRequirement(kind, targetId, { subject: req.subject, minMark: Number(min), weight: Number(weight) });
      onChanged(`${req.subject} saved`);
    } catch (e) {
      onError(errText(e));
    }
  };
  const remove = async () => {
    try {
      await adminService.deleteRequirement(kind, targetId, req.subject);
      onChanged(`${req.subject} removed`);
    } catch (e) {
      onError(errText(e));
    }
  };
  return (
    <tr className="border-b last:border-0">
      <td className="py-1 pr-2">{req.subject}</td>
      <td className="py-1 pr-2"><input className={`${input} w-20`} type="number" value={min} onChange={(e) => setMin(e.target.value)} /></td>
      <td className="py-1 pr-2"><input className={`${input} w-16`} type="number" step="0.1" value={weight} onChange={(e) => setWeight(e.target.value)} /></td>
      <td className="py-1 space-x-2">
        <button className={btn} onClick={save}>Save</button>
        <button className="text-sm text-red-600 underline" onClick={remove}>Remove</button>
      </td>
    </tr>
  );
};

const TargetCard: React.FC<{ kind: 'pathway' | 'programme'; t: any; onChanged: (msg: string) => void; onError: (m: string) => void }> = ({ kind, t, onChanged, onError }) => {
  const [open, setOpen] = useState(false);
  const [avg, setAvg] = useState(String(t.minAverage ?? ''));
  const [note, setNote] = useState(t.sourceNote || '');
  const [subject, setSubject] = useState('');
  const [min, setMin] = useState('50');

  const saveTarget = async () => {
    try {
      await adminService.updateTarget(kind, t._id, { minAverage: kind === 'programme' ? Number(avg) : undefined, sourceNote: note });
      onChanged('Saved');
    } catch (e) {
      onError(errText(e));
    }
  };
  const addReq = async () => {
    try {
      await adminService.saveRequirement(kind, t._id, { subject, minMark: Number(min) });
      setSubject('');
      onChanged('Requirement added');
    } catch (e) {
      onError(errText(e));
    }
  };

  return (
    <div className={card}>
      <button className="w-full text-left flex items-center justify-between" onClick={() => setOpen(!open)}>
        <span>
          <span className="font-medium text-gray-900 dark:text-white">{t.name}</span>
          {t.institution && <span className="text-xs text-gray-500"> · {t.institution} · {t.entryLevel}</span>}
        </span>
        <span className="text-xs text-gray-500">{t.requirements.length} subjects {open ? '▲' : '▼'}</span>
      </button>
      {open && (
        <div className="mt-3 space-y-3">
          <table className="w-full text-sm">
            <thead>
              <tr className="text-left text-gray-500 border-b">
                <th className="py-1">Subject</th>
                <th className="py-1">Minimum mark (%)</th>
                <th className="py-1">Weight</th>
                <th />
              </tr>
            </thead>
            <tbody className="text-gray-800 dark:text-gray-100">
              {t.requirements.map((r: any) => (
                <RequirementRow key={r.subject + r.minMark + r.weight} kind={kind} targetId={t._id} req={r} onChanged={onChanged} onError={onError} />
              ))}
            </tbody>
          </table>
          <div className="flex flex-wrap items-center gap-2">
            <input list="subject-list" className={`${input} w-44`} placeholder="Subject" value={subject} onChange={(e) => setSubject(e.target.value)} />
            <input className={`${input} w-20`} type="number" value={min} onChange={(e) => setMin(e.target.value)} />
            <button className={btn} disabled={!subject.trim()} onClick={addReq}>Add subject</button>
          </div>
          <div className="flex flex-wrap items-center gap-2 pt-2 border-t">
            {kind === 'programme' && (
              <label className="text-sm">
                Minimum average (%)
                <input className={`${input} w-20 ml-2`} type="number" value={avg} onChange={(e) => setAvg(e.target.value)} />
              </label>
            )}
            <label className="text-sm flex-1 min-w-[240px]">
              Source of these criteria
              <input className={`${input} w-full mt-1`} maxLength={300} placeholder="e.g. REB combination guide 2026, page 4" value={note} onChange={(e) => setNote(e.target.value)} />
            </label>
            <button className={btn} onClick={saveTarget}>Save</button>
          </div>
        </div>
      )}
    </div>
  );
};

const Criteria: React.FC = () => {
  const [kind, setKind] = useState<'pathway' | 'programme'>('pathway');
  const [items, setItems] = useState<any[]>([]);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  const load = useCallback(async () => {
    try {
      setItems(await adminService.criteria(kind));
    } catch (e) {
      setError(errText(e));
    }
  }, [kind]);
  useEffect(() => {
    load();
  }, [load]);

  return (
    <div className="space-y-3">
      <datalist id="subject-list">
        {SUBJECTS.map((s) => (
          <option key={s} value={s} />
        ))}
      </datalist>
      <div className="p-3 rounded-md bg-yellow-50 text-yellow-900 text-sm">
        The entries below started as <strong>sample data</strong>. Replace the minimum marks with the official criteria from REB, RTB, the University of Rwanda or HEC, and record the source in each entry.
      </div>
      <Banner error={error} notice={notice} />
      <div className="flex gap-2">
        {(['pathway', 'programme'] as const).map((k) => (
          <button key={k} onClick={() => setKind(k)} className={`px-3 py-1 text-sm rounded-full border ${kind === k ? 'bg-blue-600 text-white border-blue-600' : 'bg-white text-gray-700 border-gray-300'}`}>
            {k === 'pathway' ? 'S3 pathways' : 'S6 and L5 programmes'}
          </button>
        ))}
      </div>
      {items.map((t) => (
        <TargetCard
          key={t._id + JSON.stringify(t.requirements) + t.minAverage}
          kind={kind}
          t={t}
          onChanged={(m) => {
            setError('');
            setNotice(m);
            load();
          }}
          onError={(m) => {
            setNotice('');
            setError(m);
          }}
        />
      ))}
    </div>
  );
};

// ---------------- Activity ----------------
const Activity: React.FC = () => {
  const [rows, setRows] = useState<any[]>([]);
  const [table, setTable] = useState('');
  const [error, setError] = useState('');
  useEffect(() => {
    adminService.audit(table).then(setRows).catch((e) => setError(errText(e)));
  }, [table]);
  return (
    <div className="space-y-3">
      <Banner error={error} />
      <p className="text-sm text-gray-600 dark:text-gray-300">Written automatically by database triggers. The newest 200 entries are shown.</p>
      <select className={input} value={table} onChange={(e) => setTable(e.target.value)}>
        <option value="">All records</option>
        {['USERS', 'REPORT_UPLOADS', 'REPORT_MARKS', 'STUDENT_LEVELS', 'TOPIC_MASTERY', 'PATHWAY_REQUIREMENTS', 'PROGRAMME_REQUIREMENTS'].map((t) => (
          <option key={t}>{t}</option>
        ))}
      </select>
      <div className={`${card} overflow-x-auto p-0`}>
        <table className="w-full text-sm">
          <thead>
            <tr className="text-left text-gray-500 border-b">
              <th className="p-3">When</th>
              <th className="p-3">Record</th>
              <th className="p-3">Action</th>
              <th className="p-3">Key</th>
              <th className="p-3">Before</th>
              <th className="p-3">After</th>
            </tr>
          </thead>
          <tbody className="text-gray-800 dark:text-gray-100">
            {rows.map((r, i) => (
              <tr key={i} className="border-b last:border-0">
                <td className="p-3 whitespace-nowrap">{r.changedAt ? new Date(r.changedAt).toLocaleString() : ''}</td>
                <td className="p-3">{r.table}</td>
                <td className="p-3">{r.action}</td>
                <td className="p-3 break-all">{r.recordKey}</td>
                <td className="p-3 break-all">{r.oldValue ?? ''}</td>
                <td className="p-3 break-all">{r.newValue ?? ''}</td>
              </tr>
            ))}
            {rows.length === 0 && (
              <tr>
                <td colSpan={6} className="p-4 text-gray-500">Nothing recorded yet.</td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
};

export const AdminPage: React.FC = () => {
  const { user } = useAuth();
  const [tab, setTab] = useState<Tab>('overview');
  if (user?.role !== 'admin') {
    return <div className="p-4 rounded-md bg-yellow-50 text-yellow-900 text-sm">This page is for administrators only.</div>;
  }
  return (
    <div className="max-w-6xl mx-auto space-y-5">
      <div>
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white">Administration</h1>
        <p className="text-sm text-gray-600 dark:text-gray-300">Users, entry criteria for guidance, and the activity log.</p>
      </div>
      <div className="flex gap-2 border-b">
        {TABS.map((t) => (
          <button
            key={t.id}
            onClick={() => setTab(t.id)}
            className={`px-4 py-2 text-sm -mb-px border-b-2 ${tab === t.id ? 'border-blue-600 text-blue-700 font-medium' : 'border-transparent text-gray-600 hover:text-gray-900'}`}
          >
            {t.label}
          </button>
        ))}
      </div>
      {tab === 'overview' && <Overview />}
      {tab === 'users' && <Users meId={(user as any)?._id || (user as any)?.id} />}
      {tab === 'criteria' && <Criteria />}
      {tab === 'activity' && <Activity />}
    </div>
  );
};

export default AdminPage;
