import React, { useCallback, useEffect, useState } from 'react';
import learningService from '../../services/learningService';
import StudyAssistant from '../ai/StudyAssistant';

type View = 'subjects' | 'subject' | 'lesson' | 'practice' | 'result';

const statusStyle: Record<string, string> = {
  not_started: 'bg-gray-100 text-gray-700',
  needs_teaching: 'bg-red-100 text-red-700',
  improving: 'bg-yellow-100 text-yellow-800',
  mastered: 'bg-green-100 text-green-700'
};
const statusLabel: Record<string, string> = {
  not_started: 'Not started',
  needs_teaching: 'Needs more teaching',
  improving: 'Improving',
  mastered: 'Mastered'
};

const Badge: React.FC<{ status: string }> = ({ status }) => (
  <span className={`text-xs font-medium px-2 py-1 rounded-full ${statusStyle[status] || statusStyle.not_started}`}>
    {statusLabel[status] || status}
  </span>
);

const Bar: React.FC<{ value: number; target?: number }> = ({ value, target }) => (
  <div className="relative h-2 w-full bg-gray-200 rounded-full overflow-hidden">
    <div className="h-2 bg-blue-600" style={{ width: `${Math.min(100, Math.max(0, value))}%` }} />
    {target !== undefined && <div className="absolute top-0 h-2 w-0.5 bg-gray-700" style={{ left: `${target}%` }} />}
  </div>
);

const TIPS = [
  'Study in short blocks of 25 minutes, then rest for 5. Short breaks help memory.',
  'After reading a lesson, close it and explain the idea in your own words.',
  'Practise the topics you find hardest first, while your mind is fresh.',
  'Mistakes are useful: read the explanation for every wrong answer.',
  'Revise a topic again after one day, one week and one month to remember it for good.',
  'Sleep well before an exam. Your brain organises what you learned while you sleep.',
  'Write a short summary of each lesson in your own notebook.'
];

const store = {
  read: <T,>(key: string, fallback: T): T => {
    try {
      const v = localStorage.getItem(key);
      return v ? (JSON.parse(v) as T) : fallback;
    } catch {
      return fallback;
    }
  },
  write: (key: string, value: unknown) => {
    try {
      localStorage.setItem(key, JSON.stringify(value));
    } catch {
      /* storage not available */
    }
  }
};

// First sentence of each paragraph, shown as quick key points
const keyPoints = (text: string): string[] =>
  (text || '')
    .split(/\n\s*\n/)
    .map((p) => (p.trim().match(/^.*?[.!?](\s|$)/)?.[0] || p.trim()).trim())
    .filter(Boolean)
    .slice(0, 5);

type Bookmark = { id: string; title: string; topic: string };

const LearningPage: React.FC = () => {
  const [view, setView] = useState<View>('subjects');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const [subjects, setSubjects] = useState<any[]>([]);
  const [overview, setOverview] = useState<any>(null);
  const [weak, setWeak] = useState<any>(null);
  const [subject, setSubject] = useState<any>(null);
  const [lesson, setLesson] = useState<any>(null);
  const [practice, setPractice] = useState<any>(null);
  const [answers, setAnswers] = useState<Record<string, number>>({});
  const [hints, setHints] = useState<Record<string, boolean>>({});
  const [result, setResult] = useState<any>(null);

  // extra learning tools
  const [search, setSearch] = useState('');
  const [bookmarks, setBookmarks] = useState<Bookmark[]>(() => store.read<Bookmark[]>('rap.bookmarks', []));
  const [lastLesson, setLastLesson] = useState<Bookmark | null>(() => store.read<Bookmark | null>('rap.lastLesson', null));
  const [textSize, setTextSize] = useState<number>(() => store.read<number>('rap.lessonTextSize', 16));
  const [speaking, setSpeaking] = useState(false);
  const [notes, setNotes] = useState('');
  const [step, setStep] = useState(0); // current question in practice
  const [questionCount, setQuestionCount] = useState(5);
  const [showTutor, setShowTutor] = useState(false);
  const [tip] = useState(() => TIPS[Math.floor(Math.random() * TIPS.length)]);

  const run = useCallback(async (fn: () => Promise<void>) => {
    setLoading(true);
    setError(null);
    try {
      await fn();
    } catch (e: any) {
      setError(e?.message || 'Something went wrong');
    } finally {
      setLoading(false);
    }
  }, []);

  const loadSubjects = useCallback(
    () =>
      run(async () => {
        const [list, ov, wk] = await Promise.all([
          learningService.subjects(),
          learningService.overview(),
          learningService.weakTopics()
        ]);
        setSubjects(list || []);
        setOverview(ov);
        setWeak(wk);
        setView('subjects');
      }),
    [run]
  );

  useEffect(() => {
    loadSubjects();
  }, [loadSubjects]);

  const openSubject = (id: string) =>
    run(async () => {
      setNotice(null);
      setSubject(await learningService.subject(id));
      setView('subject');
    });

  const openLesson = (id: string) =>
    run(async () => {
      const l = await learningService.lesson(id);
      setLesson(l);
      setNotes(store.read<string>(`rap.notes.${id}`, ''));
      const last = { id, title: l.title, topic: l.topicName };
      setLastLesson(last);
      store.write('rap.lastLesson', last);
      setView('lesson');
    });

  const isBookmarked = (id?: string) => !!id && bookmarks.some((b) => b.id === id);
  const toggleBookmark = () => {
    if (!lesson) return;
    const next = isBookmarked(lesson._id)
      ? bookmarks.filter((b) => b.id !== lesson._id)
      : [...bookmarks, { id: lesson._id, title: lesson.title, topic: lesson.topicName }];
    setBookmarks(next);
    store.write('rap.bookmarks', next);
  };

  const changeTextSize = (delta: number) => {
    const v = Math.min(26, Math.max(13, textSize + delta));
    setTextSize(v);
    store.write('rap.lessonTextSize', v);
  };

  const toggleSpeech = () => {
    try {
      if (speaking) {
        window.speechSynthesis.cancel();
        setSpeaking(false);
        return;
      }
      const u = new SpeechSynthesisUtterance(`${lesson.title}. ${lesson.content}`);
      u.rate = 0.95;
      u.onend = () => setSpeaking(false);
      u.onerror = () => setSpeaking(false);
      window.speechSynthesis.cancel();
      window.speechSynthesis.speak(u);
      setSpeaking(true);
    } catch {
      setError('Reading aloud is not available in this browser.');
    }
  };

  // stop speaking when leaving the lesson
  useEffect(() => {
    if (view !== 'lesson') {
      try {
        window.speechSynthesis.cancel();
      } catch {
        /* ignore */
      }
      setSpeaking(false);
    }
  }, [view]);

  const finishLesson = () =>
    run(async () => {
      await learningService.completeLesson(lesson._id);
      setLesson({ ...lesson, completed: true });
      setNotice('Lesson marked as completed.');
    });

  const startPractice = (topicId: string) =>
    run(async () => {
      const data = await learningService.practice(topicId, questionCount);
      setPractice(data);
      setAnswers({});
      setHints({});
      setResult(null);
      setStep(0);
      setView('practice');
    });

  const submit = () =>
    run(async () => {
      const payload = (practice.questions as any[]).map((q) => ({ id: q._id, answer: answers[q._id] }));
      const res = await learningService.submitPractice(practice.topic._id, payload);
      setResult(res);
      setView('result');
    });

  const advance = () =>
    run(async () => {
      const res = await learningService.advance(subject._id);
      setNotice(`Level ${res.currentLevel} unlocked. Well done!`);
      setSubject(await learningService.subject(subject._id));
    });

  const backToSubject = () => (subject ? openSubject(subject._id) : loadSubjects());

  useEffect(() => {
    if (view !== 'practice' || !practice) return undefined;
    const qs = practice.questions as any[];
    const onKey = (e: KeyboardEvent) => {
      const q = qs[step];
      if (!q) return;
      const n = parseInt(e.key, 10);
      if (n >= 1 && n <= (q.choices as string[]).length) setAnswers((a) => ({ ...a, [q._id]: n - 1 }));
      if (e.key === 'ArrowRight' && answers[q._id] !== undefined && step < qs.length - 1) setStep(step + 1);
      if (e.key === 'ArrowLeft' && step > 0) setStep(step - 1);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [view, practice, step, answers]);

  const needle = search.trim().toLowerCase();
  const shownSubjects = subjects.filter((s) => !needle || `${s.name} ${s.description || ''}`.toLowerCase().includes(needle));

  const answeredAll = practice && (practice.questions as any[]).every((q) => answers[q._id] !== undefined);

  return (
    <div className="max-w-4xl mx-auto space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-900 dark:text-white">Learn</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">Short lessons, practice and levels that unlock as you improve.</p>
        </div>
        {view !== 'subjects' && (
          <button
            onClick={view === 'subject' ? loadSubjects : backToSubject}
            className="text-sm px-3 py-2 rounded-md bg-gray-100 text-gray-800 hover:bg-gray-200"
          >
            Back
          </button>
        )}
      </div>

      {error && <div className="p-3 rounded-md bg-red-50 text-red-700 text-sm">{error}</div>}
      {notice && <div className="p-3 rounded-md bg-green-50 text-green-700 text-sm">{notice}</div>}
      {loading && <div className="text-sm text-gray-500">Loading…</div>}

      {/* ---------------- subjects ---------------- */}
      {view === 'subjects' && !loading && (
        <>
          {overview && (
            <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
              {[
                ['Topics mastered', overview.topicsMastered],
                ['Need more teaching', overview.topicsNeedingTeaching],
                ['Lessons completed', overview.lessonsCompleted],
                ['Average score', `${overview.averageScore}%`]
              ].map(([label, value]) => (
                <div key={String(label)} className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-4">
                  <p className="text-xs text-gray-500">{label}</p>
                  <p className="text-xl font-semibold text-gray-900 dark:text-white">{value}</p>
                </div>
              ))}
            </div>
          )}

          <div className="grid md:grid-cols-2 gap-3">
            <div className="bg-blue-50 border border-blue-200 rounded-lg p-4">
              <h2 className="font-semibold text-blue-900 mb-1">Continue learning</h2>
              {lastLesson ? (
                <>
                  <p className="text-sm text-blue-900">
                    {lastLesson.title} <span className="text-blue-700">({lastLesson.topic})</span>
                  </p>
                  <button onClick={() => openLesson(lastLesson.id)} className="mt-2 px-3 py-1 text-sm rounded-md bg-blue-600 text-white hover:bg-blue-700">
                    Open lesson
                  </button>
                </>
              ) : (
                <p className="text-sm text-blue-900">Pick a subject below and open your first lesson.</p>
              )}
            </div>
            <div className="bg-amber-50 border border-amber-200 rounded-lg p-4">
              <h2 className="font-semibold text-amber-900 mb-1">Study tip</h2>
              <p className="text-sm text-amber-900">{tip}</p>
            </div>
          </div>

          {bookmarks.length > 0 && (
            <div className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-4">
              <h2 className="font-semibold text-gray-900 dark:text-white mb-2">Saved lessons</h2>
              <ul className="flex flex-wrap gap-2">
                {bookmarks.map((b) => (
                  <li key={b.id}>
                    <button onClick={() => openLesson(b.id)} className="text-sm px-3 py-1 rounded-full bg-gray-100 text-gray-800 hover:bg-gray-200">
                      {b.title}
                    </button>
                  </li>
                ))}
              </ul>
            </div>
          )}

          <div className="flex flex-wrap items-center gap-3">
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search subjects (for example Biology)"
              className="flex-1 min-w-[220px] border border-gray-300 rounded-md px-3 py-2 text-sm dark:bg-gray-700"
              aria-label="Search subjects"
            />
            <label className="text-sm text-gray-700 dark:text-gray-200 flex items-center gap-2">
              Questions per practice
              <select value={questionCount} onChange={(e) => setQuestionCount(Number(e.target.value))} className="border border-gray-300 rounded-md px-2 py-1 dark:bg-gray-700">
                {[3, 5, 8, 10].map((n) => (
                  <option key={n} value={n}>{n}</option>
                ))}
              </select>
            </label>
            <button onClick={() => setShowTutor(true)} className="px-3 py-2 text-sm rounded-md bg-green-600 text-white hover:bg-green-700">
              Ask the AI tutor
            </button>
          </div>

          {weak && weak.count > 0 && (
            <div className="bg-red-50 border border-red-200 rounded-lg p-4">
              <h2 className="font-semibold text-red-800 mb-2">Topics that need more work</h2>
              <ul className="space-y-2">
                {weak.topics.map((w: any) => (
                  <li key={w.topicId} className="flex items-center justify-between gap-3 text-sm">
                    <span className="text-gray-800">
                      <strong>{w.topic}</strong> ({w.subject}) — {w.masteryScore}% of {w.requiredMastery}%. {w.action}
                    </span>
                    <span className="flex gap-2 shrink-0">
                      {w.firstLessonId && (
                        <button onClick={() => openLesson(w.firstLessonId)} className="px-2 py-1 rounded bg-white border border-gray-300 hover:bg-gray-50">
                          Lesson
                        </button>
                      )}
                      <button onClick={() => startPractice(w.topicId)} className="px-2 py-1 rounded bg-blue-600 text-white hover:bg-blue-700">
                        Practise
                      </button>
                    </span>
                  </li>
                ))}
              </ul>
            </div>
          )}

          <div className="grid md:grid-cols-2 gap-4">
            {shownSubjects.map((s) => (
              <button
                key={s._id}
                onClick={() => openSubject(s._id)}
                className="text-left bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-5 hover:shadow-md transition"
              >
                <div className="flex items-center justify-between mb-1">
                  <h3 className="text-lg font-semibold text-gray-900 dark:text-white">{s.name}</h3>
                  <span className="text-xs text-gray-500">
                    Level {s.currentLevel} of {s.totalLevels}
                  </span>
                </div>
                <p className="text-sm text-gray-600 dark:text-gray-300 mb-3">{s.description}</p>
                <Bar value={s.overallMastery} />
                <p className="text-xs text-gray-500 mt-1">Overall mastery {s.overallMastery}%</p>
                {s.readyForNextLevel ? <p className="text-xs text-green-700 mt-1">Ready to move to the next level</p> : null}
              </button>
            ))}
            {subjects.length === 0 && <p className="text-sm text-gray-500">No subjects have been added yet.</p>}
            {subjects.length > 0 && shownSubjects.length === 0 && <p className="text-sm text-gray-500">No subject matches your search.</p>}
          </div>
        </>
      )}

      {/* ---------------- one subject ---------------- */}
      {view === 'subject' && subject && !loading && (
        <div className="space-y-5">
          <div>
            <h2 className="text-xl font-semibold text-gray-900 dark:text-white">{subject.name}</h2>
            <p className="text-sm text-gray-600 dark:text-gray-300">{subject.description}</p>
          </div>

          {subject.readyForNextLevel && (
            <div className="flex items-center justify-between bg-green-50 border border-green-200 rounded-lg p-4">
              <p className="text-sm text-green-800">You have shown enough understanding to move to the next level.</p>
              <button onClick={advance} className="px-3 py-2 text-sm rounded-md bg-green-600 text-white hover:bg-green-700">
                Move to next level
              </button>
            </div>
          )}

          {(subject.levels as any[]).map((lv) => (
            <div key={lv._id} className={`rounded-lg border p-4 ${lv.unlocked ? 'bg-white dark:bg-gray-800 border-gray-200 dark:border-gray-700' : 'bg-gray-50 border-gray-200 opacity-70'}`}>
              <div className="flex items-center justify-between mb-2">
                <h3 className="font-semibold text-gray-900 dark:text-white">
                  Level {lv.levelNo}: {lv.name} {!lv.unlocked && <span className="text-xs text-gray-500">(locked)</span>}
                </h3>
                <span className="text-xs text-gray-500">Needs {lv.requiredMastery}% average</span>
              </div>
              <Bar value={lv.mastery} target={lv.requiredMastery} />
              <p className="text-xs text-gray-500 mt-1 mb-3">Level mastery {lv.mastery}%</p>

              <ul className="divide-y divide-gray-100">
                {(lv.topics as any[]).map((t) => (
                  <li key={t._id} className="py-3 flex flex-wrap items-center justify-between gap-2">
                    <div>
                      <p className="font-medium text-gray-900 dark:text-white">{t.name}</p>
                      <p className="text-xs text-gray-500">
                        Lessons {t.lessonsCompleted}/{t.lessonCount} · Mastery {t.masteryScore}% · Attempts {t.attempts}
                      </p>
                    </div>
                    <div className="flex items-center gap-2">
                      <Badge status={t.status} />
                      {lv.unlocked && t.firstLessonId && (
                        <button onClick={() => openLesson(t.firstLessonId)} className="px-2 py-1 text-sm rounded border border-gray-300 hover:bg-gray-50">
                          Lesson
                        </button>
                      )}
                      {lv.unlocked && t.questionCount > 0 && (
                        <button onClick={() => startPractice(t._id)} className="px-2 py-1 text-sm rounded bg-blue-600 text-white hover:bg-blue-700">
                          Practise
                        </button>
                      )}
                    </div>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </div>
      )}

      {/* ---------------- lesson ---------------- */}
      {view === 'lesson' && lesson && !loading && (
        <div className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-6 space-y-4">
          <p className="text-xs text-gray-500">{lesson.topicName}</p>
          <h2 className="text-xl font-semibold text-gray-900 dark:text-white">{lesson.title}</h2>
          {lesson.summary && <p className="text-gray-700 dark:text-gray-200 italic">{lesson.summary}</p>}
          <div className="flex flex-wrap items-center gap-2 text-sm">
            <button onClick={() => changeTextSize(-1)} className="px-2 py-1 rounded border border-gray-300 hover:bg-gray-50" aria-label="Smaller text">A-</button>
            <button onClick={() => changeTextSize(1)} className="px-2 py-1 rounded border border-gray-300 hover:bg-gray-50" aria-label="Larger text">A+</button>
            <button onClick={toggleSpeech} className="px-2 py-1 rounded border border-gray-300 hover:bg-gray-50">
              {speaking ? 'Stop reading' : 'Read aloud'}
            </button>
            <button onClick={toggleBookmark} className="px-2 py-1 rounded border border-gray-300 hover:bg-gray-50">
              {isBookmarked(lesson._id) ? 'Saved (remove)' : 'Save lesson'}
            </button>
            <button onClick={() => setShowTutor(true)} className="px-2 py-1 rounded bg-green-600 text-white hover:bg-green-700">
              Ask the AI tutor
            </button>
          </div>

          {keyPoints(lesson.content).length > 0 && (
            <div className="bg-gray-50 border border-gray-200 rounded-md p-3">
              <p className="text-sm font-semibold text-gray-800 mb-1">Key points</p>
              <ul className="list-disc pl-5 text-sm text-gray-700 space-y-1">
                {keyPoints(lesson.content).map((k, i) => (
                  <li key={i}>{k}</li>
                ))}
              </ul>
            </div>
          )}

          <div className="whitespace-pre-wrap text-gray-800 dark:text-gray-100" style={{ fontSize: textSize, lineHeight: 1.6 }}>{lesson.content}</div>
          {lesson.example && (
            <div className="bg-blue-50 border border-blue-200 rounded-md p-3 text-sm text-blue-900">
              <strong>Example:</strong> {lesson.example}
            </div>
          )}
          <div>
            <label className="text-sm font-medium text-gray-800 dark:text-gray-100" htmlFor="lesson-notes">My notes (saved on this device)</label>
            <textarea
              id="lesson-notes"
              rows={4}
              value={notes}
              onChange={(e) => {
                setNotes(e.target.value);
                store.write(`rap.notes.${lesson._id}`, e.target.value);
              }}
              placeholder="Write the main ideas in your own words…"
              className="mt-1 w-full border border-gray-300 rounded-md px-3 py-2 text-sm dark:bg-gray-700"
            />
          </div>
          <div className="flex gap-3 pt-2">
            {!lesson.completed ? (
              <button onClick={finishLesson} className="px-4 py-2 rounded-md bg-green-600 text-white hover:bg-green-700">
                I understood this lesson
              </button>
            ) : (
              <span className="text-sm text-green-700 py-2">Lesson completed</span>
            )}
            <button onClick={() => startPractice(lesson.topicId)} className="px-4 py-2 rounded-md bg-blue-600 text-white hover:bg-blue-700">
              Practise this topic
            </button>
          </div>
        </div>
      )}

      {/* ---------------- practice ---------------- */}
      {view === 'practice' && practice && !loading && (() => {
        const qs = practice.questions as any[];
        const q = qs[step];
        const answeredCount = qs.filter((x) => answers[x._id] !== undefined).length;
        if (!q) return <p className="text-sm text-gray-500">This topic has no practice questions yet.</p>;
        return (
          <div className="space-y-4">
            <div className="flex items-center justify-between">
              <h2 className="text-xl font-semibold text-gray-900 dark:text-white">Practice: {practice.topic.name}</h2>
              <span className="text-sm text-gray-600">Question {step + 1} of {qs.length}</span>
            </div>
            <Bar value={(answeredCount / qs.length) * 100} />
            <p className="text-xs text-gray-500">Tip: press 1 to {(q.choices as string[]).length} to choose, and the arrow keys to move.</p>

            <div className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-4">
              <p className="font-medium text-gray-900 dark:text-white mb-3">{q.question}</p>
              <div className="space-y-2">
                {(q.choices as string[]).map((c, idx) => (
                  <label
                    key={idx}
                    className={`flex items-center gap-3 p-2 rounded-md border cursor-pointer ${
                      answers[q._id] === idx ? 'border-blue-500 bg-blue-50' : 'border-gray-200 hover:bg-gray-50'
                    }`}
                  >
                    <input type="radio" name={q._id} checked={answers[q._id] === idx} onChange={() => setAnswers({ ...answers, [q._id]: idx })} className="h-4 w-4" />
                    <span className="text-xs text-gray-500 w-4">{idx + 1}</span>
                    <span className="text-gray-800 dark:text-gray-100">{c}</span>
                  </label>
                ))}
              </div>
              {q.hint && (
                <div className="mt-2">
                  <button onClick={() => setHints({ ...hints, [q._id]: !hints[q._id] })} className="text-xs text-blue-700 underline">
                    {hints[q._id] ? 'Hide hint' : 'Show hint'}
                  </button>
                  {hints[q._id] && <p className="text-sm text-gray-600 mt-1">{q.hint}</p>}
                </div>
              )}
            </div>

            <div className="flex flex-wrap items-center gap-2">
              <button onClick={() => setStep(step - 1)} disabled={step === 0} className="px-4 py-2 rounded-md bg-gray-100 text-gray-800 hover:bg-gray-200 disabled:opacity-50">
                Previous
              </button>
              {step < qs.length - 1 ? (
                <button onClick={() => setStep(step + 1)} disabled={answers[q._id] === undefined} className="px-4 py-2 rounded-md bg-blue-600 text-white hover:bg-blue-700 disabled:opacity-50">
                  Next
                </button>
              ) : (
                <button onClick={submit} disabled={!answeredAll} className="px-5 py-2 rounded-md bg-blue-600 text-white hover:bg-blue-700 disabled:opacity-50">
                  Submit answers
                </button>
              )}
              <span className="flex gap-1 ml-2" aria-label="Jump to question">
                {qs.map((x, n) => (
                  <button
                    key={x._id}
                    onClick={() => setStep(n)}
                    className={`h-7 w-7 text-xs rounded-full border ${n === step ? 'bg-blue-600 text-white border-blue-600' : answers[x._id] !== undefined ? 'bg-blue-100 border-blue-300' : 'bg-white border-gray-300'}`}
                  >
                    {n + 1}
                  </button>
                ))}
              </span>
            </div>
          </div>
        );
      })()}

      {/* ---------------- result ---------------- */}
      {view === 'result' && result && !loading && (
        <div className="space-y-4">
          <div className="bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-5">
            <div className="flex items-center justify-between mb-2">
              <h2 className="text-xl font-semibold text-gray-900 dark:text-white">
                Score: {result.correct}/{result.total} ({result.score}%)
              </h2>
              <Badge status={result.status} />
            </div>
            <p className="text-sm text-gray-700 dark:text-gray-200 mb-3">
              {result.score >= 80 ? '🎉 Excellent work! ' : result.score >= 50 ? '👍 Good effort. ' : '💪 Keep going, you will improve. '}
              {result.message}
            </p>
            <Bar value={result.masteryScore} target={result.requiredMastery} />
            <p className="text-xs text-gray-500 mt-1">
              Topic mastery {result.masteryScore}% (needs {result.requiredMastery}%)
            </p>
            {result.readyForNextLevel && <p className="text-sm text-green-700 mt-2">You are ready for the next level. Go back to the subject to move on.</p>}
          </div>

          {(result.review as any[]).map((r, i) => {
            const q = (practice?.questions as any[])?.find((x) => x._id === r.questionId);
            return (
              <div key={r.questionId} className={`rounded-lg border p-4 ${r.correct ? 'border-green-300 bg-green-50' : 'border-red-300 bg-red-50'}`}>
                <p className="font-medium text-gray-900">
                  {i + 1}. {q?.question}
                </p>
                <p className="text-sm mt-1">
                  Your answer: {r.chosen !== null && r.chosen !== undefined ? q?.choices?.[r.chosen] : 'none'} {r.correct ? '(correct)' : '(wrong)'}
                </p>
                {!r.correct && <p className="text-sm">Correct answer: {q?.choices?.[r.correctIndex]}</p>}
                {r.explanation && <p className="text-sm text-gray-700 mt-1">{r.explanation}</p>}
              </div>
            );
          })}

          <div className="flex gap-3">
            <button onClick={() => startPractice(practice.topic._id)} className="px-4 py-2 rounded-md bg-blue-600 text-white hover:bg-blue-700">
              Practise again
            </button>
            <button onClick={backToSubject} className="px-4 py-2 rounded-md bg-gray-100 text-gray-800 hover:bg-gray-200">
              Back to subject
            </button>
          </div>
        </div>
      )}

      {showTutor && <StudyAssistant onClose={() => setShowTutor(false)} />}
    </div>
  );
};

export default LearningPage;
