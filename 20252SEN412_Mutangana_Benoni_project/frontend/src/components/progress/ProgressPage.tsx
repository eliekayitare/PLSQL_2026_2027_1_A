import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  LabelList,
  Legend,
  Line,
  LineChart,
  ReferenceLine,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis
} from 'recharts';
import analyticsService, { DashboardData } from '../../services/analyticsService';
import reportService from '../../services/reportService';
import ProgressService, { ProgressData } from '../../services/progressService';

// Validated two-colour palette (colour-blind safe). Orange is below 3:1 contrast on white,
// so every chart also has direct value labels and a table view.
const LIGHT = { blue: '#257de0', orange: '#f47230', grid: '#e5e7eb', text: '#666666', surface: '#ffffff' };
const DARK = { blue: '#338ced', orange: '#e76624', grid: '#374151', text: '#9c9c9c', surface: '#191919' };

const useColors = () => {
  const read = () => (document.documentElement.classList.contains('dark') ? DARK : LIGHT);
  const [c, setC] = useState(read);
  useEffect(() => {
    const obs = new MutationObserver(() => setC(read()));
    obs.observe(document.documentElement, { attributes: true, attributeFilter: ['class'] });
    return () => obs.disconnect();
  }, []);
  return c;
};

type Colors = typeof LIGHT;

const shortDate = (iso: string) => {
  const d = new Date(iso + 'T00:00:00');
  return d.toLocaleDateString(undefined, { day: 'numeric', month: 'short' });
};

const clip = (s: string, n = 22) => (s.length > n ? s.slice(0, n - 1) + '…' : s);

const Tile: React.FC<{ label: string; value: string; hint?: string; to?: string }> = ({ label, value, hint, to }) => {
  const body = (
    <>
      <p className="text-xs text-gray-500 dark:text-gray-400">{label}</p>
      <p className="text-2xl font-semibold text-gray-900 dark:text-white mt-1">{value}</p>
      {hint && <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{hint}</p>}
    </>
  );
  const cls = 'block bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-4';
  return to ? (
    <Link to={to} className={`${cls} hover:border-blue-400 hover:shadow-md transition focus:outline-none focus:ring-2 focus:ring-blue-500`}>
      {body}
    </Link>
  ) : (
    <div className={cls}>{body}</div>
  );
};

// Chart card with a "table" switch, so every value is reachable without hovering or colour.
const ChartCard: React.FC<{
  title: string;
  subtitle: string;
  empty: boolean;
  emptyText: string;
  table: { head: string[]; rows: (string | number)[][] };
  children: React.ReactNode;
}> = ({ title, subtitle, empty, emptyText, table, children }) => {
  const [showTable, setShowTable] = useState(false);
  return (
    <section className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-5">
      <div className="flex items-start justify-between gap-3 mb-3">
        <div>
          <h2 className="font-semibold text-gray-900 dark:text-white">{title}</h2>
          <p className="text-xs text-gray-500 dark:text-gray-400">{subtitle}</p>
        </div>
        {!empty && (
          <button onClick={() => setShowTable(!showTable)} className="text-xs text-blue-700 dark:text-blue-300 underline shrink-0">
            {showTable ? 'Show chart' : 'Show table'}
          </button>
        )}
      </div>
      {empty ? (
        <p className="text-sm text-gray-500 dark:text-gray-400 py-10 text-center">{emptyText}</p>
      ) : showTable ? (
        <div className="overflow-x-auto max-h-72 overflow-y-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="text-left text-gray-500 border-b">
                {table.head.map((h) => (
                  <th key={h} className="py-1 pr-3">{h}</th>
                ))}
              </tr>
            </thead>
            <tbody className="text-gray-800 dark:text-gray-100">
              {table.rows.map((r, i) => (
                <tr key={i} className="border-b last:border-0">
                  {r.map((cell, j) => (
                    <td key={j} className="py-1 pr-3">{cell}</td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        children
      )}
    </section>
  );
};

// Tooltip: value first, label second
const makeTooltip = (c: Colors, unit = '%') => ({ active, payload, label }: any) => {
  if (!active || !payload || payload.length === 0) return null;
  return (
    <div style={{ background: c.surface, border: `1px solid ${c.grid}`, borderRadius: 6, padding: '6px 10px', fontSize: 12 }}>
      <div style={{ color: c.text, marginBottom: 2 }}>{payload[0]?.payload?.fullLabel || label}</div>
      {payload.map((p: any) => (
        <div key={p.dataKey} style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
          <span style={{ width: 10, height: 2, background: p.color || p.fill, display: 'inline-block' }} />
          <strong style={{ color: c.text === LIGHT.text ? '#191919' : '#efefef' }}>
            {p.value}
            {unit}
          </strong>
          <span style={{ color: c.text }}>{p.name}</span>
        </div>
      ))}
    </div>
  );
};

export const ProgressPage: React.FC = () => {
  const c = useColors();
  const [data, setData] = useState<DashboardData | null>(null);
  const [basic, setBasic] = useState<ProgressData | null>(null);
  const [compare, setCompare] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    (async () => {
      try {
        setData(await analyticsService.me());
      } catch (e) {
        setError(e instanceof Error ? e.message : 'Failed to load your progress');
      } finally {
        setLoading(false);
      }
      ProgressService.get().then(setBasic).catch(() => {});
      reportService.marksVsQuiz().then((r) => setCompare(r || [])).catch(() => {});
    })();
  }, []);

  if (loading) return <div className="text-gray-600">Loading your progress…</div>;
  if (error || !data) return <div className="p-3 rounded-md bg-red-50 text-red-700 text-sm">{error || 'No data'}</div>;

  const s = data.summary;
  const axis = { fontSize: 12, fill: c.text };
  const Tip = makeTooltip(c);

  const timeline = data.practiceTimeline.map((d) => ({ ...d, label: shortDate(d.date), fullLabel: d.date }));
  const topics = data.topics.map((t) => ({
    ...t,
    label: clip(`${t.subject}: ${t.topic}`),
    fullLabel: `${t.subject}: ${t.topic}`,
    below: t.mastery < 50
  }));
  const quizzes = [...data.quizScores].reverse().map((q) => ({ ...q, label: clip(q.title, 14), fullLabel: `${q.title} (${q.date})` }));
  const reports = data.reports.map((r) => ({
    ...r,
    label: `${r.classLevel} ${r.schoolYear} T${r.term}`,
    fullLabel: `${r.classLevel} ${r.schoolYear}, term ${r.term} (${r.status})`
  }));
  const subjects = compare
    .filter((x) => (x.schoolMarks || []).length > 0)
    .map((x) => {
      const last = x.schoolMarks[x.schoolMarks.length - 1];
      return {
        label: clip(x.subject, 12),
        fullLabel: x.subject,
        school: Number(last.percent),
        practice: x.practiceAverage === null || x.practiceAverage === undefined ? null : Number(x.practiceAverage)
      };
    });

  const weak = topics.filter((t) => t.below).length;

  return (
    <div className="max-w-6xl mx-auto space-y-6">
      <div>
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white">Your progress</h1>
        <p className="text-sm text-gray-600 dark:text-gray-300">How your practice, quizzes and school marks are going.</p>
      </div>

      <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-3">
        <Tile to="/learn" label="Practice average" value={s.practiceAttempts ? `${s.practiceAverage}%` : '–'} hint={`${s.practiceAttempts} attempts`} />
        <Tile to="/learn" label="Topics mastered" value={String(s.topicsMastered)} hint={`${s.topicsImproving} improving, ${s.topicsNeedingTeaching} need help`} />
        <Tile to="/learn" label="Lessons completed" value={String(s.lessonsCompleted)} />
        <Tile to="/quizzes" label="Quiz average" value={s.quizzesTaken ? `${s.quizAverage}%` : '–'} hint={`${s.quizzesTaken} quizzes taken`} />
        <Tile to="/learn" label="Active days (30 days)" value={String(s.activeDaysLast30)} />
        <Tile to="/learn" label="Current streak" value={`${basic?.streak?.current ?? 0} days`} hint={`Longest ${basic?.streak?.longest ?? 0} days`} />
      </div>

      {weak > 0 && (
        <div className="p-3 rounded-md bg-yellow-50 text-yellow-900 text-sm">
          {weak} topic{weak > 1 ? 's are' : ' is'} below 50%. Open <strong>Learn</strong>, read the lesson again and retry the practice.
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <ChartCard
          title="Practice score by day"
          subtitle="Average practice score for each day you practised, last 30 days"
          empty={timeline.length === 0}
          emptyText="Do a practice quiz in Learn and your scores will appear here."
          table={{ head: ['Date', 'Average score', 'Attempts'], rows: timeline.map((d) => [d.date, `${d.score}%`, d.attempts]) }}
        >
          <ResponsiveContainer width="100%" height={260}>
            <LineChart data={timeline} margin={{ top: 10, right: 20, left: 0, bottom: 0 }}>
              <CartesianGrid stroke={c.grid} vertical={false} />
              <XAxis dataKey="label" tick={axis} tickLine={false} axisLine={{ stroke: c.grid }} />
              <YAxis domain={[0, 100]} tick={axis} tickLine={false} axisLine={false} width={36} unit="%" />
              <Tooltip content={<Tip />} cursor={{ stroke: c.text, strokeDasharray: '3 3' }} />
              <ReferenceLine y={50} stroke={c.text} strokeDasharray="4 4" label={{ value: 'Pass mark 50%', position: 'insideBottomRight', fill: c.text, fontSize: 11 }} />
              <Line type="monotone" dataKey="score" name="Average score" stroke={c.blue} strokeWidth={2} dot={{ r: 4, stroke: c.surface, strokeWidth: 2, fill: c.blue }} activeDot={{ r: 6 }}>
                <LabelList dataKey="score" position="top" formatter={(v: any) => `${v}`} style={{ fontSize: 11, fill: c.text }} />
              </Line>
            </LineChart>
          </ResponsiveContainer>
        </ChartCard>

        <ChartCard
          title="Quiz scores"
          subtitle="Your last quizzes, oldest to newest"
          empty={quizzes.length === 0}
          emptyText="Take a quiz and your score will appear here."
          table={{ head: ['Quiz', 'Date', 'Score'], rows: data.quizScores.map((q) => [q.title, q.date, `${q.score}%`]) }}
        >
          <ResponsiveContainer width="100%" height={260}>
            <BarChart data={quizzes} margin={{ top: 20, right: 20, left: 0, bottom: 0 }}>
              <CartesianGrid stroke={c.grid} vertical={false} />
              <XAxis dataKey="label" tick={axis} tickLine={false} axisLine={{ stroke: c.grid }} interval={0} />
              <YAxis domain={[0, 100]} tick={axis} tickLine={false} axisLine={false} width={36} unit="%" />
              <Tooltip content={<Tip />} cursor={{ fill: c.grid, opacity: 0.4 }} />
              <ReferenceLine y={70} stroke={c.text} strokeDasharray="4 4" label={{ value: 'Passing 70%', position: 'insideTopRight', fill: c.text, fontSize: 11 }} />
              <Bar dataKey="score" name="Score" fill={c.blue} radius={[4, 4, 0, 0]} maxBarSize={36}>
                <LabelList dataKey="score" position="top" style={{ fontSize: 11, fill: c.text }} />
              </Bar>
            </BarChart>
          </ResponsiveContainer>
        </ChartCard>
      </div>

      <ChartCard
        title="Mastery by topic"
        subtitle="Weakest topics first. A topic needs 50% or more to count as understood"
        empty={topics.length === 0}
        emptyText="Practise a topic in Learn to see how well you know it."
        table={{ head: ['Subject', 'Topic', 'Mastery', 'Status'], rows: data.topics.map((t) => [t.subject, t.topic, `${t.mastery}%`, t.status.replace('_', ' ')]) }}
      >
        <ResponsiveContainer width="100%" height={Math.max(180, topics.length * 36 + 40)}>
          <BarChart data={topics} layout="vertical" margin={{ top: 5, right: 40, left: 10, bottom: 5 }}>
            <CartesianGrid stroke={c.grid} horizontal={false} />
            <XAxis type="number" domain={[0, 100]} tick={axis} tickLine={false} axisLine={{ stroke: c.grid }} unit="%" />
            <YAxis type="category" dataKey="label" tick={axis} tickLine={false} axisLine={false} width={170} />
            <Tooltip content={<Tip />} cursor={{ fill: c.grid, opacity: 0.4 }} />
            <ReferenceLine x={50} stroke={c.text} strokeDasharray="4 4" />
            <Legend
              verticalAlign="top"
              payload={[
                { value: '50% or more', type: 'rect', color: c.blue, id: 'ok' },
                { value: 'Below 50%', type: 'rect', color: c.orange, id: 'low' }
              ]}
              wrapperStyle={{ fontSize: 12, color: c.text }}
            />
            <Bar dataKey="mastery" name="Mastery" radius={[0, 4, 4, 0]} maxBarSize={22}>
              {topics.map((t, i) => (
                <Cell key={i} fill={t.below ? c.orange : c.blue} />
              ))}
              <LabelList dataKey="mastery" position="right" formatter={(v: any) => `${v}%`} style={{ fontSize: 11, fill: c.text }} />
            </Bar>
          </BarChart>
        </ResponsiveContainer>
      </ChartCard>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <ChartCard
          title="School report average"
          subtitle="The average of each report you added (rejected reports are left out)"
          empty={reports.length === 0}
          emptyText="Add a school report in Reports to see your marks over time."
          table={{ head: ['Report', 'Average', 'Status'], rows: data.reports.map((r) => [`${r.classLevel} ${r.schoolYear} term ${r.term}`, `${r.average}%`, r.status]) }}
        >
          <ResponsiveContainer width="100%" height={260}>
            <LineChart data={reports} margin={{ top: 20, right: 20, left: 0, bottom: 0 }}>
              <CartesianGrid stroke={c.grid} vertical={false} />
              <XAxis dataKey="label" tick={axis} tickLine={false} axisLine={{ stroke: c.grid }} />
              <YAxis domain={[0, 100]} tick={axis} tickLine={false} axisLine={false} width={36} unit="%" />
              <Tooltip content={<Tip />} cursor={{ stroke: c.text, strokeDasharray: '3 3' }} />
              <Line type="monotone" dataKey="average" name="Report average" stroke={c.blue} strokeWidth={2} dot={{ r: 4, stroke: c.surface, strokeWidth: 2, fill: c.blue }} activeDot={{ r: 6 }}>
                <LabelList dataKey="average" position="top" style={{ fontSize: 11, fill: c.text }} />
              </Line>
            </LineChart>
          </ResponsiveContainer>
        </ChartCard>

        <ChartCard
          title="School marks and practice"
          subtitle="Your latest school mark next to your practice average in the same subject"
          empty={subjects.length === 0}
          emptyText="This appears after you add a verified report and practise the same subjects."
          table={{ head: ['Subject', 'School mark', 'Practice average'], rows: subjects.map((x) => [x.fullLabel, `${x.school}%`, x.practice === null ? 'not enough practice' : `${x.practice}%`]) }}
        >
          <ResponsiveContainer width="100%" height={260}>
            <BarChart data={subjects} margin={{ top: 20, right: 20, left: 0, bottom: 0 }} barGap={2}>
              <CartesianGrid stroke={c.grid} vertical={false} />
              <XAxis dataKey="label" tick={axis} tickLine={false} axisLine={{ stroke: c.grid }} interval={0} />
              <YAxis domain={[0, 100]} tick={axis} tickLine={false} axisLine={false} width={36} unit="%" />
              <Tooltip content={<Tip />} cursor={{ fill: c.grid, opacity: 0.4 }} />
              <Legend wrapperStyle={{ fontSize: 12, color: c.text }} />
              <Bar dataKey="school" name="School mark" fill={c.blue} radius={[4, 4, 0, 0]} maxBarSize={24}>
                <LabelList dataKey="school" position="top" style={{ fontSize: 10, fill: c.text }} />
              </Bar>
              <Bar dataKey="practice" name="Practice average" fill={c.orange} radius={[4, 4, 0, 0]} maxBarSize={24}>
                <LabelList dataKey="practice" position="top" style={{ fontSize: 10, fill: c.text }} />
              </Bar>
            </BarChart>
          </ResponsiveContainer>
        </ChartCard>
      </div>
    </div>
  );
};

export default ProgressPage;
