import React, { useCallback, useEffect, useState } from 'react';
import learningService from '../../services/learningService';

const card = 'bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 p-5 space-y-3';
const input = 'border border-gray-300 rounded-md px-2 py-1 text-sm w-full dark:bg-gray-700';
const btn = 'px-3 py-1 text-sm rounded-md bg-blue-600 text-white hover:bg-blue-700 disabled:opacity-50';
const errText = (e: unknown) => (e instanceof Error ? e.message : 'Something went wrong');

export const ContentManager: React.FC = () => {
  const [subjects, setSubjects] = useState<any[]>([]);
  const [subject, setSubject] = useState<any>(null);
  const [levelId, setLevelId] = useState('');
  const [topicId, setTopicId] = useState('');
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  // new items
  const [sub, setSub] = useState({ code: '', name: '', description: '' });
  const [lvl, setLvl] = useState({ levelNo: '', name: '', requiredMastery: '70' });
  const [topicName, setTopicName] = useState('');
  const [lesson, setLesson] = useState({ title: '', summary: '', content: '', example: '' });
  const [q, setQ] = useState({ question: '', choices: ['', '', '', ''], correctIndex: 0, hint: '', explanation: '' });

  const loadSubjects = useCallback(async () => {
    try {
      setSubjects(await learningService.subjects());
    } catch (e) {
      setError(errText(e));
    }
  }, []);

  const loadSubject = useCallback(async (id: string) => {
    if (!id) {
      setSubject(null);
      return;
    }
    try {
      setSubject(await learningService.subject(id));
    } catch (e) {
      setError(errText(e));
    }
  }, []);

  useEffect(() => {
    loadSubjects();
  }, [loadSubjects]);

  const run = async (fn: () => Promise<unknown>, ok: string, after?: () => void) => {
    setError('');
    setNotice('');
    try {
      await fn();
      setNotice(ok);
      after?.();
    } catch (e) {
      setError(errText(e));
    }
  };

  const levels: any[] = subject?.levels || [];
  const level = levels.find((l) => l._id === levelId);
  const topics: any[] = level?.topics || [];
  const subjectId = subject?._id || '';

  return (
    <div className="max-w-4xl mx-auto space-y-5">
      <div>
        <h1 className="text-2xl font-bold text-gray-900 dark:text-white">Manage learning content</h1>
        <p className="text-sm text-gray-600 dark:text-gray-300">
          Add subjects, levels, topics, short lessons and practice questions. Students see them under Learn straight away.
        </p>
      </div>
      {error && <div className="p-3 rounded-md bg-red-50 text-red-700 text-sm">{error}</div>}
      {notice && <div className="p-3 rounded-md bg-green-50 text-green-700 text-sm">{notice}</div>}

      <div className={card}>
        <h2 className="font-semibold text-gray-900 dark:text-white">1. Subject</h2>
        <select
          className={input}
          value={subjectId}
          onChange={(e) => {
            setLevelId('');
            setTopicId('');
            loadSubject(e.target.value);
          }}
        >
          <option value="">Choose a subject</option>
          {subjects.map((s) => (
            <option key={s._id} value={s._id}>{s.name}</option>
          ))}
        </select>
        <details>
          <summary className="text-sm text-blue-700 cursor-pointer">Add a new subject</summary>
          <div className="grid md:grid-cols-3 gap-2 mt-2">
            <input className={input} placeholder="Code (e.g. MATH)" value={sub.code} onChange={(e) => setSub({ ...sub, code: e.target.value })} />
            <input className={input} placeholder="Name" value={sub.name} onChange={(e) => setSub({ ...sub, name: e.target.value })} />
            <input className={input} placeholder="Short description" value={sub.description} onChange={(e) => setSub({ ...sub, description: e.target.value })} />
          </div>
          <button
            className={`${btn} mt-2`}
            disabled={sub.code.trim().length < 2 || sub.name.trim().length < 2}
            onClick={() =>
              run(() => learningService.createSubject(sub), 'Subject added', () => {
                setSub({ code: '', name: '', description: '' });
                loadSubjects();
              })
            }
          >
            Add subject
          </button>
        </details>
      </div>

      {subject && (
        <div className={card}>
          <h2 className="font-semibold text-gray-900 dark:text-white">2. Level</h2>
          <select className={input} value={levelId} onChange={(e) => { setLevelId(e.target.value); setTopicId(''); }}>
            <option value="">Choose a level</option>
            {levels.map((l) => (
              <option key={l._id} value={l._id}>Level {l.levelNo}: {l.name}</option>
            ))}
          </select>
          <details>
            <summary className="text-sm text-blue-700 cursor-pointer">Add a new level</summary>
            <div className="grid md:grid-cols-3 gap-2 mt-2">
              <input className={input} type="number" min={1} placeholder="Level number" value={lvl.levelNo} onChange={(e) => setLvl({ ...lvl, levelNo: e.target.value })} />
              <input className={input} placeholder="Name (e.g. Foundations)" value={lvl.name} onChange={(e) => setLvl({ ...lvl, name: e.target.value })} />
              <input className={input} type="number" min={1} max={100} placeholder="Mastery needed to advance (%)" value={lvl.requiredMastery} onChange={(e) => setLvl({ ...lvl, requiredMastery: e.target.value })} />
            </div>
            <button
              className={`${btn} mt-2`}
              disabled={!lvl.levelNo || lvl.name.trim().length < 2}
              onClick={() =>
                run(() => learningService.createLevel(subjectId, { levelNo: Number(lvl.levelNo), name: lvl.name, requiredMastery: Number(lvl.requiredMastery) }), 'Level added', () => {
                  setLvl({ levelNo: '', name: '', requiredMastery: '70' });
                  loadSubject(subjectId);
                })
              }
            >
              Add level
            </button>
          </details>
        </div>
      )}

      {level && (
        <div className={card}>
          <h2 className="font-semibold text-gray-900 dark:text-white">3. Topic</h2>
          <select className={input} value={topicId} onChange={(e) => setTopicId(e.target.value)}>
            <option value="">Choose a topic</option>
            {topics.map((t) => (
              <option key={t._id} value={t._id}>{t.name}</option>
            ))}
          </select>
          <div className="flex gap-2">
            <input className={input} placeholder="New topic name" value={topicName} onChange={(e) => setTopicName(e.target.value)} />
            <button
              className={btn}
              disabled={topicName.trim().length < 2}
              onClick={() =>
                run(() => learningService.createTopic(levelId, { name: topicName }), 'Topic added', () => {
                  setTopicName('');
                  loadSubject(subjectId);
                })
              }
            >
              Add
            </button>
          </div>
        </div>
      )}

      {topicId && (
        <>
          <div className={card}>
            <h2 className="font-semibold text-gray-900 dark:text-white">4. Add a short lesson</h2>
            <input className={input} placeholder="Lesson title" value={lesson.title} onChange={(e) => setLesson({ ...lesson, title: e.target.value })} />
            <input className={input} placeholder="One-line summary (optional)" value={lesson.summary} onChange={(e) => setLesson({ ...lesson, summary: e.target.value })} />
            <textarea className={input} rows={6} placeholder="Lesson text (keep it short and clear)" value={lesson.content} onChange={(e) => setLesson({ ...lesson, content: e.target.value })} />
            <textarea className={input} rows={3} placeholder="Worked example (optional)" value={lesson.example} onChange={(e) => setLesson({ ...lesson, example: e.target.value })} />
            <button
              className={btn}
              disabled={lesson.title.trim().length < 2 || lesson.content.trim().length < 10}
              onClick={() =>
                run(() => learningService.createLesson(topicId, lesson), 'Lesson added', () =>
                  setLesson({ title: '', summary: '', content: '', example: '' })
                )
              }
            >
              Add lesson
            </button>
          </div>

          <div className={card}>
            <h2 className="font-semibold text-gray-900 dark:text-white">5. Add a practice question</h2>
            <textarea className={input} rows={2} placeholder="Question" value={q.question} onChange={(e) => setQ({ ...q, question: e.target.value })} />
            {q.choices.map((c, i) => (
              <label key={i} className="flex items-center gap-2 text-sm">
                <input type="radio" name="correct" checked={q.correctIndex === i} onChange={() => setQ({ ...q, correctIndex: i })} />
                <input
                  className={input}
                  placeholder={`Choice ${String.fromCharCode(65 + i)}${q.correctIndex === i ? ' (correct answer)' : ''}`}
                  value={c}
                  onChange={(e) => setQ({ ...q, choices: q.choices.map((x, j) => (j === i ? e.target.value : x)) })}
                />
              </label>
            ))}
            <input className={input} placeholder="Hint (optional)" value={q.hint} onChange={(e) => setQ({ ...q, hint: e.target.value })} />
            <input className={input} placeholder="Explanation shown after answering (optional)" value={q.explanation} onChange={(e) => setQ({ ...q, explanation: e.target.value })} />
            <button
              className={btn}
              disabled={q.question.trim().length < 3 || q.choices.some((c) => !c.trim())}
              onClick={() =>
                run(() => learningService.createQuestion(topicId, { ...q, choices: q.choices.map((c) => c.trim()) }), 'Question added', () =>
                  setQ({ question: '', choices: ['', '', '', ''], correctIndex: 0, hint: '', explanation: '' })
                )
              }
            >
              Add question
            </button>
          </div>
        </>
      )}
    </div>
  );
};

export default ContentManager;
