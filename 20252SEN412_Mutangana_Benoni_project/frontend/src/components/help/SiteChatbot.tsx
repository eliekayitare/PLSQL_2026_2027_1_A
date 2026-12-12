import React, { useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';

type Msg = { role: 'user' | 'assistant'; content: string; link?: { label: string; to: string } };

const OLLAMA_URL = 'http://localhost:11434';
const MODEL = 'mistral:latest';

// Instant answers for common questions (no AI needed, so they appear immediately)
const FAQ: { keys: string[]; answer: string; link?: { label: string; to: string } }[] = [
  {
    keys: ['register', 'sign up', 'signup', 'create account', 'new account'],
    answer:
      'To create an account, open the Register page and fill in your name, email and a password (at least 8 characters with an uppercase letter, a number and a special character). Choose the role Student or Teacher, then click Create account.',
    link: { label: 'Go to Register', to: '/register' },
  },
  {
    keys: ['login', 'log in', 'sign in', 'signin'],
    answer: 'Use the Sign in page with your email and password. If you have no account yet, register first.',
    link: { label: 'Go to Sign in', to: '/login' },
  },
  {
    keys: ['forgot', 'reset password', 'lost password'],
    answer: 'On the Sign in page click "Forgot password" and enter your email to start a password reset.',
    link: { label: 'Go to Sign in', to: '/login' },
  },
  {
    keys: ['quiz', 'quizzes', 'test', 'exam'],
    answer:
      'Open Quizzes to see the available quizzes and take one. Your score is saved to your progress. You can also generate a quiz with the AI Quiz Generator by choosing a subject, topic, level and number of questions.',
    link: { label: 'Open Quizzes', to: '/quizzes' },
  },
  {
    keys: ['generate quiz', 'ai quiz', 'make a quiz', 'create quiz'],
    answer:
      'In Quizzes, open the AI Quiz Generator, pick a subject and topic, set the number of questions and click generate. It runs on your own computer through Ollama, so a quiz can take a minute or two. Choose 3 to 5 questions for faster results.',
    link: { label: 'Open Quizzes', to: '/quizzes' },
  },
  {
    keys: ['study group', 'group', 'join group', 'chat with friends'],
    answer:
      'Study Groups lets you create a group or join one, then chat with the members in the group room in real time. Open a group from the list to enter its room.',
    link: { label: 'Open Study Groups', to: '/study-groups' },
  },
  {
    keys: ['progress', 'goal', 'achievement', 'streak', 'study session', 'score'],
    answer:
      'The Progress page shows your study sessions, quiz results, goals, achievements and streaks so you can see how you are improving over time.',
    link: { label: 'Open Progress', to: '/progress' },
  },
  {
    keys: ['resource', 'resources', 'material', 'bookmark', 'rate'],
    answer:
      'Resources has study materials you can search, rate and bookmark. Use the filters to find resources by subject or type.',
    link: { label: 'Open Resources', to: '/resources' },
  },
  {
    keys: ['writing', 'essay', 'outline', 'draft', 'prewriting'],
    answer:
      'The Writing section guides you in three steps: Prewriting (ideas), Outline (structure) and Draft (the full text). Start with Prewriting and move forward from there.',
    link: { label: 'Open Writing', to: '/writing' },
  },
  {
    keys: ['teacher', 'rubric', 'classroom', 'assignment'],
    answer:
      'Teacher accounts have a Teacher dashboard where they can manage classrooms, assignments and rubrics. You need to register with the Teacher role to use it.',
    link: { label: 'Open Teacher area', to: '/teacher' },
  },
  {
    keys: ['setting', 'profile', 'theme', 'dark mode', 'change name', 'change password'],
    answer: 'Open Settings to edit your profile, change your password and adjust preferences such as the theme.',
    link: { label: 'Open Settings', to: '/settings' },
  },
  {
    keys: ['ai not', 'ollama', 'assistant not', 'not responding', 'slow', 'delay'],
    answer:
      'The AI features run on your own computer through Ollama. Make sure Ollama is running (http://localhost:11434 should say "Ollama is running") and that the model is installed with: ollama pull mistral. The first answer is slow while the model loads, and long answers such as quizzes can take a few minutes.',
  },
  {
    keys: ['dashboard', 'home'],
    answer: 'The Dashboard is your home page. It summarizes your recent activity, progress and shortcuts to the main sections.',
    link: { label: 'Open Dashboard', to: '/dashboard' },
  },
];

const SYSTEM_PROMPT = `You are the help assistant for "Revision Assistant", a study website. Answer questions about how to use the website, briefly and clearly (under 120 words). If the question is about studying, give short helpful advice.
Website sections: Dashboard (overview), Study Groups (create or join groups and chat in real time), Quizzes (take quizzes, generate quizzes with AI), Progress (study sessions, goals, achievements, streaks), Resources (search, rate and bookmark study materials), Writing (Prewriting, Outline, Draft), Teacher area (classrooms, assignments, rubrics, for teacher accounts only), Settings (profile, password, theme), AI Study Assistant (asks an AI that runs locally through Ollama).
Accounts: users register as Student or Teacher, with a password of at least 8 characters containing an uppercase letter, a number and a special character.
If you do not know something about the website, say so and suggest the user check the relevant page. Never invent features.`;

const SUGGESTIONS = ['How do I create an account?', 'How do I join a study group?', 'How do I take a quiz?', 'Where can I see my progress?'];

const findFaq = (text: string) => {
  const t = text.toLowerCase();
  let best: (typeof FAQ)[number] | null = null;
  let bestScore = 0;
  for (const item of FAQ) {
    const score = item.keys.reduce((n, k) => (t.includes(k) ? n + k.length : n), 0);
    if (score > bestScore) {
      best = item;
      bestScore = score;
    }
  }
  return best;
};

const SiteChatbot: React.FC = () => {
  const navigate = useNavigate();
  const [open, setOpen] = useState(false);
  const [input, setInput] = useState('');
  const [busy, setBusy] = useState(false);
  const [messages, setMessages] = useState<Msg[]>([
    { role: 'assistant', content: 'Hi! I can help you use Revision Assistant. Ask me anything about quizzes, study groups, progress, resources or writing.' },
  ]);
  const endRef = useRef<HTMLDivElement>(null);
  const abortRef = useRef<AbortController | null>(null);

  useEffect(() => {
    endRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages, open]);

  const send = async (raw?: string) => {
    const text = (raw ?? input).trim();
    if (!text || busy) return;
    setInput('');
    const history = [...messages, { role: 'user', content: text } as Msg];
    setMessages(history);

    const faq = findFaq(text);
    if (faq) {
      setMessages([...history, { role: 'assistant', content: faq.answer, link: faq.link }]);
      return;
    }

    setBusy(true);
    setMessages([...history, { role: 'assistant', content: '' }]);
    const controller = new AbortController();
    abortRef.current = controller;
    try {
      const res = await fetch(`${OLLAMA_URL}/api/chat`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        signal: controller.signal,
        body: JSON.stringify({
          model: MODEL,
          stream: true,
          messages: [
            { role: 'system', content: SYSTEM_PROMPT },
            ...history.slice(-6).map((m) => ({ role: m.role, content: m.content })),
          ],
        }),
      });
      if (!res.ok || !res.body) throw new Error('bad response');
      const reader = res.body.getReader();
      const decoder = new TextDecoder();
      let buffer = '';
      let answer = '';
      while (true) {
        const { value, done } = await reader.read();
        if (done) break;
        buffer += decoder.decode(value, { stream: true });
        const lines = buffer.split('\n');
        buffer = lines.pop() || '';
        for (const line of lines) {
          if (!line.trim()) continue;
          try {
            const part = JSON.parse(line);
            answer += part.message?.content || '';
            setMessages([...history, { role: 'assistant', content: answer }]);
          } catch {
            /* ignore partial line */
          }
        }
      }
      if (!answer.trim()) {
        setMessages([...history, { role: 'assistant', content: 'I could not come up with an answer. Please try asking in a different way.' }]);
      }
    } catch (err: any) {
      if (err?.name !== 'AbortError') {
        setMessages([
          ...history,
          {
            role: 'assistant',
            content:
              'I could not reach the AI on this computer. Make sure Ollama is running. You can still ask about quizzes, study groups, progress, resources, writing, settings or your account, and I will answer instantly.',
          },
        ]);
      }
    } finally {
      setBusy(false);
      abortRef.current = null;
    }
  };

  const stop = () => abortRef.current?.abort();

  return (
    <>
      {open && (
        <div className="fixed bottom-24 right-4 sm:right-6 z-50 w-[22rem] max-w-[calc(100vw-2rem)] h-[32rem] max-h-[calc(100vh-8rem)] flex flex-col rounded-xl shadow-2xl border border-gray-200 bg-white dark:bg-gray-800 dark:border-gray-700">
          <div className="flex items-center justify-between px-4 py-3 rounded-t-xl bg-blue-600 text-white">
            <div>
              <p className="font-semibold text-sm">Help Chat</p>
              <p className="text-xs text-blue-100">Ask about the website</p>
            </div>
            <button onClick={() => setOpen(false)} aria-label="Close chat" className="text-blue-100 hover:text-white text-xl leading-none">
              ×
            </button>
          </div>

          <div className="flex-1 overflow-y-auto p-3 space-y-3">
            {messages.map((m, i) => (
              <div key={i} className={m.role === 'user' ? 'flex justify-end' : 'flex justify-start'}>
                <div
                  className={`max-w-[85%] rounded-lg px-3 py-2 text-sm whitespace-pre-wrap ${
                    m.role === 'user' ? 'bg-blue-600 text-white' : 'bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-100'
                  }`}
                >
                  {m.content || (busy && i === messages.length - 1 ? 'Thinking…' : '')}
                  {m.link && (
                    <button
                      onClick={() => {
                        navigate(m.link!.to);
                        setOpen(false);
                      }}
                      className="mt-2 block text-blue-600 dark:text-blue-300 underline text-xs"
                    >
                      {m.link.label}
                    </button>
                  )}
                </div>
              </div>
            ))}
            {messages.length === 1 && (
              <div className="flex flex-wrap gap-2 pt-1">
                {SUGGESTIONS.map((s) => (
                  <button
                    key={s}
                    onClick={() => send(s)}
                    className="text-xs border border-blue-200 text-blue-700 dark:text-blue-300 rounded-full px-3 py-1 hover:bg-blue-50 dark:hover:bg-gray-700"
                  >
                    {s}
                  </button>
                ))}
              </div>
            )}
            <div ref={endRef} />
          </div>

          <form
            onSubmit={(e) => {
              e.preventDefault();
              send();
            }}
            className="p-3 border-t border-gray-200 dark:border-gray-700 flex gap-2"
          >
            <input
              value={input}
              onChange={(e) => setInput(e.target.value)}
              placeholder="Type your question…"
              className="flex-1 rounded-md border border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
            {busy ? (
              <button type="button" onClick={stop} className="px-3 py-2 text-sm rounded-md bg-gray-200 text-gray-800 hover:bg-gray-300">
                Stop
              </button>
            ) : (
              <button type="submit" disabled={!input.trim()} className="px-3 py-2 text-sm rounded-md bg-blue-600 text-white hover:bg-blue-700 disabled:opacity-50">
                Send
              </button>
            )}
          </form>
        </div>
      )}

      <button
        onClick={() => setOpen(!open)}
        aria-label="Open help chat"
        className="fixed bottom-6 right-4 sm:right-6 z-50 h-14 w-14 rounded-full bg-blue-600 text-white shadow-lg hover:bg-blue-700 flex items-center justify-center text-2xl"
      >
        {open ? '×' : '💬'}
      </button>
    </>
  );
};

export default SiteChatbot;
