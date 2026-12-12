import React, { useEffect, useRef, useState } from 'react';
import { apiPost } from '../../services/api';
import learningService from '../../services/learningService';

const KEY = 'rap.activeStudySession';
const FALLBACK_SUBJECTS = ['Mathematics', 'Biology', 'Chemistry', 'Physics', 'English', 'Geography', 'History'];

type Active = { subject: string; topic: string; startedAt: number; pausedMs: number; pausedAt: number | null };

const read = (): Active | null => {
  try {
    const v = localStorage.getItem(KEY);
    return v ? (JSON.parse(v) as Active) : null;
  } catch {
    return null;
  }
};
const write = (a: Active | null) => {
  try {
    if (a) localStorage.setItem(KEY, JSON.stringify(a));
    else localStorage.removeItem(KEY);
  } catch {
    /* storage unavailable: the timer still works until the page is closed */
  }
};
const fmt = (ms: number) => {
  const s = Math.max(0, Math.floor(ms / 1000));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sec = s % 60;
  const two = (n: number) => String(n).padStart(2, '0');
  return h > 0 ? `${h}:${two(m)}:${two(sec)}` : `${two(m)}:${two(sec)}`;
};

// Start / pause / stop a study session. Saving it records the minutes, updates the streak
// and "Today's Study Time" (pkg_progress.add_study_session).
const StudySessionTimer: React.FC<{ onSaved?: () => void; todayMinutes?: number }> = ({ onSaved, todayMinutes = 0 }) => {
  const [subjects, setSubjects] = useState<string[]>(FALLBACK_SUBJECTS);
  const [subject, setSubject] = useState(FALLBACK_SUBJECTS[0]);
  const [topic, setTopic] = useState('');
  const [active, setActive] = useState<Active | null>(read());
  const [now, setNow] = useState(Date.now());
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const tick = useRef<number | undefined>(undefined);
  const [focusMode, setFocusMode] = useState(true); // 25 minutes of work, then a 5 minute break reminder
  const [focusMin, setFocusMin] = useState(25);
  const [goal, setGoal] = useState<number>(() => {
    try {
      return Number(localStorage.getItem('rap.dailyGoalMin')) || 60;
    } catch {
      return 60;
    }
  });
  const [alerted, setAlerted] = useState(false);
  const [breakLeft, setBreakLeft] = useState<number | null>(null); // seconds

  useEffect(() => {
    learningService
      .subjects()
      .then((list) => {
        const names = (list || []).map((s: any) => s.name).filter(Boolean);
        if (names.length) {
          setSubjects(names);
          setSubject((cur) => (names.includes(cur) ? cur : names[0]));
        }
      })
      .catch(() => undefined);
  }, []);

  useEffect(() => {
    if (active) {
      tick.current = window.setInterval(() => setNow(Date.now()), 1000);
      return () => window.clearInterval(tick.current);
    }
    return undefined;
  }, [active]);

  const elapsed = (a: Active) => (a.pausedAt ?? now) - a.startedAt - a.pausedMs;

  const beep = () => {
    try {
      const Ctx = (window as any).AudioContext || (window as any).webkitAudioContext;
      const ctx = new Ctx();
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.frequency.value = 880;
      gain.gain.value = 0.15;
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start();
      osc.stop(ctx.currentTime + 0.35);
    } catch {
      /* sound not available */
    }
  };

  const notify = (text: string) => {
    beep();
    try {
      if ('Notification' in window && Notification.permission === 'granted') new Notification('Revision Assistant', { body: text });
    } catch {
      /* ignore */
    }
  };

  const changeGoal = (v: number) => {
    const g = Math.min(480, Math.max(10, v || 10));
    setGoal(g);
    try {
      localStorage.setItem('rap.dailyGoalMin', String(g));
    } catch {
      /* ignore */
    }
  };

  // Focus mode: when the chosen minutes are reached, alert once and start a 5 minute break countdown
  useEffect(() => {
    if (!active || active.pausedAt || !focusMode || alerted) return;
    if (elapsed(active) >= focusMin * 60000) {
      setAlerted(true);
      setBreakLeft(5 * 60);
      notify(`${focusMin} minutes done. Take a 5 minute break, then continue.`);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [now, active, focusMode, focusMin, alerted]);

  useEffect(() => {
    if (breakLeft === null) return undefined;
    if (breakLeft <= 0) {
      notify('Break over. Ready to study again?');
      setBreakLeft(null);
      return undefined;
    }
    const id = window.setTimeout(() => setBreakLeft((b) => (b === null ? null : b - 1)), 1000);
    return () => window.clearTimeout(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [breakLeft]);

  // Show the running time in the browser tab title
  useEffect(() => {
    const original = document.title;
    if (active) document.title = `${fmt(elapsed(active))} · Studying ${active.subject}`;
    return () => {
      document.title = original;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [now, active]);

  const start = () => {
    setError('');
    setMessage('');
    const a: Active = { subject, topic: topic.trim(), startedAt: Date.now(), pausedMs: 0, pausedAt: null };
    write(a);
    setActive(a);
    setNow(Date.now());
    setAlerted(false);
    setBreakLeft(null);
    try {
      if ('Notification' in window && Notification.permission === 'default') Notification.requestPermission();
    } catch {
      /* ignore */
    }
  };

  const togglePause = () => {
    if (!active) return;
    const t = Date.now();
    const next: Active = active.pausedAt
      ? { ...active, pausedMs: active.pausedMs + (t - active.pausedAt), pausedAt: null }
      : { ...active, pausedAt: t };
    write(next);
    setActive(next);
  };

  const discard = () => {
    write(null);
    setActive(null);
    setAlerted(false);
    setBreakLeft(null);
  };

  const stopAndSave = async () => {
    if (!active) return;
    const minutes = Math.round(elapsed(active) / 60000);
    if (minutes < 1) {
      setError('That session was under a minute, so it was not saved. Study a little longer next time.');
      discard();
      return;
    }
    setBusy(true);
    setError('');
    try {
      await apiPost('/progress/sessions', {
        subject: active.subject,
        topic: active.topic || undefined,
        duration: minutes,
        activityType: 'study'
      });
      discard();
      setMessage(`Saved: ${minutes} minute${minutes === 1 ? '' : 's'} of ${active.subject}. Well done!`);
      onSaved?.();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not save the session. Your timer is still running, try again.');
    } finally {
      setBusy(false);
    }
  };

  // Keyboard: press P to pause or resume while a session is running (not while typing)
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const tag = (e.target as HTMLElement | null)?.tagName;
      if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
      if (active && (e.key === 'p' || e.key === 'P')) togglePause();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [active]);

  const liveMinutes = active ? Math.floor(elapsed(active) / 60000) : 0;
  const totalToday = todayMinutes + liveMinutes;
  const pct = Math.min(100, Math.round((totalToday / goal) * 100));

  return (
    <div className="bg-white rounded-lg shadow-sm border border-gray-200 p-6">
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div>
          <h2 className="text-lg font-semibold text-gray-900">Study session</h2>
          <p className="text-sm text-gray-600">
            {active ? `${active.subject}${active.topic ? ': ' + active.topic : ''}` : 'Pick a subject and start the timer. Your time is saved when you stop.'}
          </p>
        </div>
        {active && (
          <div className="text-4xl font-mono font-bold text-gray-900" aria-live="off">
            {fmt(elapsed(active))}
          </div>
        )}
      </div>

      {!active ? (
        <div className="mt-4 flex flex-wrap items-center gap-2">
          <select className="border border-gray-300 rounded-md px-3 py-2 text-sm" value={subject} onChange={(e) => setSubject(e.target.value)}>
            {subjects.map((s) => (
              <option key={s}>{s}</option>
            ))}
          </select>
          <input
            className="border border-gray-300 rounded-md px-3 py-2 text-sm flex-1 min-w-[180px]"
            placeholder="Topic (optional)"
            maxLength={200}
            value={topic}
            onChange={(e) => setTopic(e.target.value)}
          />
          <button onClick={start} className="px-4 py-2 rounded-md bg-green-600 text-white text-sm font-medium hover:bg-green-700">
            Start study session
          </button>
        </div>
      ) : (
        <div className="mt-4 flex flex-wrap gap-2">
          <button onClick={togglePause} className="px-4 py-2 rounded-md bg-gray-200 text-gray-900 text-sm font-medium hover:bg-gray-300">
            {active.pausedAt ? 'Resume' : 'Pause'}
          </button>
          <button onClick={stopAndSave} disabled={busy} className="px-4 py-2 rounded-md bg-blue-600 text-white text-sm font-medium hover:bg-blue-700 disabled:opacity-50">
            {busy ? 'Saving…' : 'Stop and save'}
          </button>
          <button onClick={discard} className="px-4 py-2 rounded-md text-sm text-red-700 hover:underline">
            Discard
          </button>
        </div>
      )}
      {breakLeft !== null && (
        <div className="mt-4 p-3 rounded-md bg-amber-50 text-amber-900 text-sm flex items-center justify-between">
          <span>Break time: rest your eyes and stretch. Back in {fmt(breakLeft * 1000)}.</span>
          <button className="underline" onClick={() => setBreakLeft(null)}>Skip break</button>
        </div>
      )}

      <div className="mt-5">
        <div className="flex items-center justify-between text-sm text-gray-700">
          <span>
            Daily goal: {totalToday} of{' '}
            <input
              type="number"
              min={10}
              max={480}
              step={5}
              value={goal}
              onChange={(e) => changeGoal(Number(e.target.value))}
              className="w-16 border border-gray-300 rounded px-1 py-0.5 text-sm"
              aria-label="Daily goal in minutes"
            />{' '}
            min
          </span>
          <span className={pct >= 100 ? 'text-green-700 font-medium' : ''}>{pct >= 100 ? 'Goal reached! 🎉' : `${pct}%`}</span>
        </div>
        <div className="mt-1 h-2 bg-gray-200 rounded-full overflow-hidden" role="progressbar" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
          <div className={`h-full transition-all duration-500 ${pct >= 100 ? 'bg-green-600' : 'bg-blue-600'}`} style={{ width: `${pct}%` }} />
        </div>
      </div>

      <div className="mt-4 flex flex-wrap items-center gap-3 text-sm text-gray-700">
        <label className="flex items-center gap-2">
          <input type="checkbox" checked={focusMode} onChange={(e) => setFocusMode(e.target.checked)} />
          Focus mode: remind me to take a break after
        </label>
        <select className="border border-gray-300 rounded px-2 py-1" value={focusMin} onChange={(e) => setFocusMin(Number(e.target.value))} disabled={!focusMode}>
          {[15, 25, 45, 60].map((m) => (
            <option key={m} value={m}>{m} min</option>
          ))}
        </select>
        {active && <span className="text-gray-500">Press P to pause or resume</span>}
      </div>

      {message && <p className="mt-3 text-sm text-green-700">{message}</p>}
      {error && <p className="mt-3 text-sm text-red-700">{error}</p>}
    </div>
  );
};

export default StudySessionTimer;
