import React, { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { motion } from 'framer-motion';
import { 
  CpuChipIcon, 
  BookOpenIcon, 
  LightBulbIcon,
  ChatBubbleLeftRightIcon,
  DocumentTextIcon,
  ClipboardDocumentListIcon
} from '@heroicons/react/24/outline';
import OllamaService from '../../services/ollamaService';
import { fetchBalancingStudies } from '../../services/balancingStudiesService';

interface StudyAssistantProps {
  onClose: () => void;
}

type ChatMsg = {
  role: 'user' | 'assistant';
  content: string;
  chips?: string[];
  links?: { label: string; to: string }[];
};

const OLLAMA_BASE = 'http://localhost:11434';
const OLLAMA_CHAT_URL = `${OLLAMA_BASE}/api/chat`;
const PREFERRED_MODEL = 'mistral:latest';
const SUBJECTS = ['Mathematics', 'Biology', 'Chemistry', 'Physics', 'English', 'Geography', 'History'];

const TUTOR_PROMPT =
  'You are a friendly study tutor for secondary school students in Rwanda (S1 to S6). ' +
  'Use simple English and short sentences. Explain step by step with one small example. ' +
  'Never invent facts; if you are unsure, say so. Keep answers under 150 words unless asked for more. ' +
  'End with one short question that checks what the student understood.';

const WELCOME: ChatMsg = {
  role: 'assistant',
  content:
    'Hello! I am your study tutor. Tell me what you want to learn, or choose one of these to begin.',
  chips: ['Start studying', 'Explain a topic', 'Quiz me', 'Make a study plan'],
};

// Answers that need no AI, so the student gets a good reply immediately
const instantReply = (text: string): ChatMsg | null => {
  const t = text.toLowerCase().trim();
  const shortText = t.split(/\s+/).length <= 6;
  if (shortText && /(start|begin|let'?s|want to|ready to).{0,15}(study|revise|revision|learn)|^study$|^start$/.test(t)) {
    return {
      role: 'assistant',
      content:
        'Great, let us begin! Which subject do you want to study first? Pick one below, or type your own subject and topic (for example: "Photosynthesis" or "Quadratic equations").\n\nA good study session: 1) learn one short lesson, 2) answer a few practice questions, 3) check the topics you got wrong.',
      chips: SUBJECTS,
      links: [
        { label: 'Open lessons (Learn)', to: '/learn' },
        { label: 'Take a quiz', to: '/quizzes' },
      ],
    };
  }
  if (/^(hi|hello|hey|good (morning|afternoon|evening)|muraho|mwiriwe)\b/.test(t)) {
    return { ...WELCOME, content: 'Hello! What would you like to study today?' };
  }
  if (/make a study plan|study plan|timetable/.test(t) && t.split(' ').length <= 5) {
    return {
      role: 'assistant',
      content:
        'I can make a plan for you. Tell me: 1) your class, 2) the subjects you want to improve, 3) how many days until your exam, and 4) how many hours you can study each day.',
    };
  }
  if (/^quiz me$|^give me a quiz$/.test(t)) {
    return {
      role: 'assistant',
      content: 'You can take a ready-made quiz now, or tell me a subject and topic and I will ask you questions here.',
      chips: SUBJECTS.slice(0, 4),
      links: [{ label: 'Open quizzes', to: '/quizzes' }],
    };
  }
  if (/^explain a topic$/.test(t)) {
    return {
      role: 'assistant',
      content: 'Which topic should I explain? Type the subject and topic, for example "Chemistry: acids and bases".',
      chips: SUBJECTS,
    };
  }
  return null;
};

const StudyAssistant: React.FC<StudyAssistantProps> = ({ onClose }) => {
  const [activeTab, setActiveTab] = useState<'explain' | 'guide' | 'plan' | 'chat' | 'resources'>('explain');
  const [isLoading, setIsLoading] = useState(false);
  const [response, setResponse] = useState<any>(null);
  const [error, setError] = useState<string | null>(null);

  // Explain concept form
  const [explainForm, setExplainForm] = useState({
    concept: '',
    subject: '',
    level: 'intermediate' as 'beginner' | 'intermediate' | 'advanced',
    context: ''
  });

  // Study guide form
  const [guideForm, setGuideForm] = useState({
    subject: '',
    topic: '',
    level: 'intermediate' as 'beginner' | 'intermediate' | 'advanced',
    format: 'detailed' as 'outline' | 'detailed' | 'summary',
    focusAreas: ''
  });

  // Study plan form
  const [planForm, setPlanForm] = useState({
    subjects: '',
    timeAvailable: 10,
    goals: '',
    deadline: '',
    currentLevel: 'intermediate' as 'beginner' | 'intermediate' | 'advanced'
  });

  // Chat form
  const [chatForm, setChatForm] = useState({
    message: ''
  });
  const [chatHistory, setChatHistory] = useState<ChatMsg[]>([WELCOME]);
  const chatAbort = useRef<AbortController | null>(null);
  const [aiStatus, setAiStatus] = useState<'checking' | 'ready' | 'no-model' | 'offline'>('checking');
  const [chatModel, setChatModel] = useState(PREFERRED_MODEL);

  const checkAi = async () => {
    setAiStatus('checking');
    try {
      const r = await fetch(`${OLLAMA_BASE}/api/tags`);
      if (!r.ok) throw new Error('bad');
      const names: string[] = ((await r.json()).models || []).map((m: any) => m.name);
      if (names.length === 0) {
        setAiStatus('no-model');
      } else {
        setChatModel(names.includes(PREFERRED_MODEL) ? PREFERRED_MODEL : names[0]);
        setAiStatus('ready');
      }
    } catch {
      setAiStatus('offline');
    }
  };
  useEffect(() => {
    if (activeTab === 'chat') checkAi();
  }, [activeTab]);

  // Resources (Balancing Studies) form
  const [resourcesForm, setResourcesForm] = useState({
    path: '',
    query: '' // key=value&key2=value2
  });

  const subjects = [
    'Mathematics', 'Physics', 'Chemistry', 'Biology', 'Computer Science',
    'History', 'Geography', 'Literature', 'Economics', 'Psychology',
    'Philosophy', 'Art', 'Music', 'Languages', 'Engineering'
  ];

  const handleExplainConcept = async () => {
    if (!explainForm.concept || !explainForm.subject) {
      setError('Please fill in all required fields');
      return;
    }

    setIsLoading(true);
    setError(null);
    setResponse(null);

    try {
      const result = await OllamaService.explainConcept(explainForm);
      setResponse(result);
    } catch (err) {
      setError('Failed to get explanation. Please ensure Ollama is running.');
    } finally {
      setIsLoading(false);
    }
  };

  const handleGenerateGuide = async () => {
    if (!guideForm.subject || !guideForm.topic) {
      setError('Please fill in all required fields');
      return;
    }

    setIsLoading(true);
    setError(null);
    setResponse(null);

    try {
      const result = await OllamaService.generateStudyGuide({
        ...guideForm,
        focusAreas: guideForm.focusAreas ? guideForm.focusAreas.split(',').map(s => s.trim()) : undefined
      });
      setResponse(result);
    } catch (err) {
      setError('Failed to generate study guide. Please ensure Ollama is running.');
    } finally {
      setIsLoading(false);
    }
  };

  const handleCreateStudyPlan = async () => {
    if (!planForm.subjects || !planForm.goals) {
      setError('Please fill in all required fields');
      return;
    }

    setIsLoading(true);
    setError(null);
    setResponse(null);

    try {
      const result = await OllamaService.createStudyPlan({
        ...planForm,
        subjects: planForm.subjects.split(',').map(s => s.trim()),
        goals: planForm.goals.split(',').map(s => s.trim())
      });
      setResponse(result);
    } catch (err) {
      setError('Failed to create study plan. Please ensure Ollama is running.');
    } finally {
      setIsLoading(false);
    }
  };

  const handleChat = async (raw?: string) => {
    const userMessage = (raw ?? chatForm.message).trim();
    if (!userMessage || isLoading) return;
    setChatForm({ message: '' });
    const history: ChatMsg[] = [...chatHistory, { role: 'user', content: userMessage }];
    setError(null);

    const quick = instantReply(userMessage);
    if (quick) {
      setChatHistory([...history, quick]);
      return;
    }

    setChatHistory([...history, { role: 'assistant', content: '' }]);
    setIsLoading(true);
    const controller = new AbortController();
    chatAbort.current = controller;
    try {
      const res = await fetch(OLLAMA_CHAT_URL, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        signal: controller.signal,
        body: JSON.stringify({
          model: chatModel,
          stream: true,
          messages: [
            { role: 'system', content: TUTOR_PROMPT },
            ...history.slice(-8).map((m) => ({ role: m.role, content: m.content })),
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
            answer += JSON.parse(line).message?.content || '';
            setChatHistory([...history, { role: 'assistant', content: answer }]);
          } catch {
            /* partial line */
          }
        }
      }
      if (!answer.trim()) {
        setChatHistory([...history, { role: 'assistant', content: 'I could not answer that. Please ask again in different words.' }]);
      }
    } catch (err: any) {
      if (err?.name !== 'AbortError') {
        setChatHistory([
          ...history,
          {
            role: 'assistant',
            content:
              'I cannot reach the AI on this computer right now. Please start Ollama (run "ollama serve" or open the Ollama app) and try again. Meanwhile you can use Learn for lessons and Quizzes for practice.',
            links: [
              { label: 'Open lessons (Learn)', to: '/learn' },
              { label: 'Open quizzes', to: '/quizzes' },
            ],
          },
        ]);
      }
    } finally {
      setIsLoading(false);
      chatAbort.current = null;
    }
  };

  const handleFetchResources = async () => {
    setIsLoading(true);
    setError(null);
    setResponse(null);

    try {
      const params: Record<string, any> = {};
      if (resourcesForm.path) params.path = resourcesForm.path;
      if (resourcesForm.query) {
        resourcesForm.query.split('&').forEach(pair => {
          const [k, v] = pair.split('=');
          if (k) params[k.trim()] = (v || '').trim();
        });
      }
      const data = await fetchBalancingStudies(params);
      setResponse(data);
    } catch (err: any) {
      setError(err?.message || 'Failed to fetch resources.');
    } finally {
      setIsLoading(false);
    }
  };

  const renderExplainTab = () => (
    <div className="space-y-6">
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Concept to Explain *
          </label>
          <input
            type="text"
            value={explainForm.concept}
            onChange={(e) => setExplainForm({...explainForm, concept: e.target.value})}
            placeholder="e.g., Photosynthesis, Derivatives, Supply and Demand"
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Subject *
          </label>
          <select
            value={explainForm.subject}
            onChange={(e) => setExplainForm({...explainForm, subject: e.target.value})}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="">Select a subject</option>
            {subjects.map(subject => (
              <option key={subject} value={subject}>{subject}</option>
            ))}
          </select>
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Level
          </label>
          <select
            value={explainForm.level}
            onChange={(e) => setExplainForm({...explainForm, level: e.target.value as any})}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="beginner">Beginner</option>
            <option value="intermediate">Intermediate</option>
            <option value="advanced">Advanced</option>
          </select>
        </div>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Context (Optional)
          </label>
          <input
            type="text"
            value={explainForm.context}
            onChange={(e) => setExplainForm({...explainForm, context: e.target.value})}
            placeholder="e.g., For a biology exam, In calculus class"
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
      </div>

      <button
        onClick={handleExplainConcept}
        disabled={isLoading || !explainForm.concept || !explainForm.subject}
        className="w-full px-6 py-3 bg-blue-600 text-white rounded-md hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
      >
        {isLoading ? (
          <>
            <div className="animate-spin rounded-full h-4 w-4 border-b-2 border-white mr-2"></div>
            Explaining...
          </>
        ) : (
          <>
            <LightBulbIcon className="h-4 w-4 mr-2" />
            Explain Concept
          </>
        )}
      </button>
    </div>
  );

  const renderResourcesTab = () => (
    <div className="space-y-6">
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Optional Path
          </label>
          <input
            type="text"
            value={resourcesForm.path}
            onChange={(e) => setResourcesForm({...resourcesForm, path: e.target.value})}
            placeholder="e.g., topics or categories/math"
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Query (key=value&key2=value2)
          </label>
          <input
            type="text"
            value={resourcesForm.query}
            onChange={(e) => setResourcesForm({...resourcesForm, query: e.target.value})}
            placeholder="e.g., subject=math&level=beginner"
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
      </div>

      <button
        onClick={handleFetchResources}
        disabled={isLoading}
        className="w-full px-6 py-3 bg-indigo-600 text-white rounded-md hover:bg-indigo-700 disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
      >
        {isLoading ? (
          <>
            <div className="animate-spin rounded-full h-4 w-4 border-b-2 border-white mr-2"></div>
            Fetching...
          </>
        ) : (
          <>
            <DocumentTextIcon className="h-4 w-4 mr-2" />
            Fetch Balancing Studies
          </>
        )}
      </button>
    </div>
  );

  const renderGuideTab = () => (
    <div className="space-y-6">
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Subject *
          </label>
          <select
            value={guideForm.subject}
            onChange={(e) => setGuideForm({...guideForm, subject: e.target.value})}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="">Select a subject</option>
            {subjects.map(subject => (
              <option key={subject} value={subject}>{subject}</option>
            ))}
          </select>
        </div>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Topic *
          </label>
          <input
            type="text"
            value={guideForm.topic}
            onChange={(e) => setGuideForm({...guideForm, topic: e.target.value})}
            placeholder="e.g., Cell Division, World War II, Organic Chemistry"
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Level
          </label>
          <select
            value={guideForm.level}
            onChange={(e) => setGuideForm({...guideForm, level: e.target.value as any})}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="beginner">Beginner</option>
            <option value="intermediate">Intermediate</option>
            <option value="advanced">Advanced</option>
          </select>
        </div>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Format
          </label>
          <select
            value={guideForm.format}
            onChange={(e) => setGuideForm({...guideForm, format: e.target.value as any})}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="outline">Outline</option>
            <option value="detailed">Detailed</option>
            <option value="summary">Summary</option>
          </select>
        </div>
      </div>

      <div>
        <label className="block text-sm font-medium text-gray-700 mb-2">
          Focus Areas (Optional)
        </label>
        <input
          type="text"
          value={guideForm.focusAreas}
          onChange={(e) => setGuideForm({...guideForm, focusAreas: e.target.value})}
          placeholder="e.g., formulas, examples, common mistakes (comma-separated)"
          className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
        />
      </div>

      <button
        onClick={handleGenerateGuide}
        disabled={isLoading || !guideForm.subject || !guideForm.topic}
        className="w-full px-6 py-3 bg-green-600 text-white rounded-md hover:bg-green-700 disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
      >
        {isLoading ? (
          <>
            <div className="animate-spin rounded-full h-4 w-4 border-b-2 border-white mr-2"></div>
            Generating...
          </>
        ) : (
          <>
            <BookOpenIcon className="h-4 w-4 mr-2" />
            Generate Study Guide
          </>
        )}
      </button>
    </div>
  );

  const renderPlanTab = () => (
    <div className="space-y-6">
      <div>
        <label className="block text-sm font-medium text-gray-700 mb-2">
          Subjects *
        </label>
        <input
          type="text"
          value={planForm.subjects}
          onChange={(e) => setPlanForm({...planForm, subjects: e.target.value})}
          placeholder="e.g., Mathematics, Physics, Chemistry (comma-separated)"
          className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
        />
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Time Available (hours/week)
          </label>
          <input
            type="number"
            min="1"
            max="40"
            value={planForm.timeAvailable}
            onChange={(e) => setPlanForm({...planForm, timeAvailable: parseInt(e.target.value)})}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Current Level
          </label>
          <select
            value={planForm.currentLevel}
            onChange={(e) => setPlanForm({...planForm, currentLevel: e.target.value as any})}
            className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <option value="beginner">Beginner</option>
            <option value="intermediate">Intermediate</option>
            <option value="advanced">Advanced</option>
          </select>
        </div>
      </div>

      <div>
        <label className="block text-sm font-medium text-gray-700 mb-2">
          Goals *
        </label>
        <input
          type="text"
          value={planForm.goals}
          onChange={(e) => setPlanForm({...planForm, goals: e.target.value})}
          placeholder="e.g., Pass final exam, Improve grades, Learn new concepts (comma-separated)"
          className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
        />
      </div>

      <div>
        <label className="block text-sm font-medium text-gray-700 mb-2">
          Deadline (Optional)
        </label>
        <input
          type="date"
          value={planForm.deadline}
          onChange={(e) => setPlanForm({...planForm, deadline: e.target.value})}
          className="w-full px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
        />
      </div>

      <button
        onClick={handleCreateStudyPlan}
        disabled={isLoading || !planForm.subjects || !planForm.goals}
        className="w-full px-6 py-3 bg-purple-600 text-white rounded-md hover:bg-purple-700 disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
      >
        {isLoading ? (
          <>
            <div className="animate-spin rounded-full h-4 w-4 border-b-2 border-white mr-2"></div>
            Creating...
          </>
        ) : (
          <>
            <ClipboardDocumentListIcon className="h-4 w-4 mr-2" />
            Create Study Plan
          </>
        )}
      </button>
    </div>
  );

  const renderChatTab = () => (
    <div className="space-y-4">
      {aiStatus === 'checking' && <div className="text-xs text-gray-500">Checking the AI on this computer…</div>}
      {aiStatus === 'ready' && (
        <div className="text-xs text-green-700 bg-green-50 rounded-md px-3 py-2">AI tutor is ready ({chatModel}). The first answer can take up to a minute while the model loads.</div>
      )}
      {aiStatus === 'offline' && (
        <div className="text-sm text-amber-900 bg-amber-50 rounded-md px-3 py-2">
          The AI is not running. Open the Ollama app (or run <code>ollama serve</code> in a terminal), then{' '}
          <button className="underline" onClick={checkAi}>check again</button>. Quick buttons like Start studying still work.
        </div>
      )}
      {aiStatus === 'no-model' && (
        <div className="text-sm text-amber-900 bg-amber-50 rounded-md px-3 py-2">
          Ollama is running but has no model. Run <code>ollama pull mistral</code> in a terminal, then{' '}
          <button className="underline" onClick={checkAi}>check again</button>.
        </div>
      )}
      <div className="h-96 border border-gray-200 rounded-lg p-4 overflow-y-auto bg-gray-50">
        <div className="space-y-4">
          {chatHistory.map((message, index) => (
            <div key={index} className={`flex ${message.role === 'user' ? 'justify-end' : 'justify-start'}`}>
              <div
                className={`max-w-[85%] px-4 py-2 rounded-lg ${
                  message.role === 'user' ? 'bg-blue-600 text-white' : 'bg-white text-gray-900 border border-gray-200'
                }`}
              >
                <p className="text-sm whitespace-pre-wrap">
                  {message.content || (isLoading && index === chatHistory.length - 1 ? 'Thinking… the first answer can take a little while.' : '')}
                </p>
                {message.chips && (
                  <div className="flex flex-wrap gap-2 mt-3">
                    {message.chips.map((c) => (
                      <button
                        key={c}
                        onClick={() => handleChat(SUBJECTS.includes(c) ? `Teach me the basics of ${c} step by step` : c)}
                        disabled={isLoading}
                        className="px-3 py-1 text-xs rounded-full border border-blue-300 text-blue-700 bg-blue-50 hover:bg-blue-100 disabled:opacity-50"
                      >
                        {c}
                      </button>
                    ))}
                  </div>
                )}
                {message.links && (
                  <div className="flex flex-wrap gap-2 mt-3">
                    {message.links.map((l) => (
                      <Link key={l.to} to={l.to} className="px-3 py-1 text-xs rounded-md bg-blue-600 text-white hover:bg-blue-700">
                        {l.label}
                      </Link>
                    ))}
                  </div>
                )}
              </div>
            </div>
          ))}
        </div>
      </div>

      <div className="flex space-x-2">
        <input
          type="text"
          value={chatForm.message}
          onChange={(e) => setChatForm({ ...chatForm, message: e.target.value })}
          onKeyDown={(e) => e.key === 'Enter' && handleChat()}
          placeholder="Ask me anything about your studies..."
          className="flex-1 px-3 py-2 border border-gray-300 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
        />
        {isLoading ? (
          <button onClick={() => chatAbort.current?.abort()} className="px-4 py-2 bg-gray-600 text-white rounded-md hover:bg-gray-700">
            Stop
          </button>
        ) : (
          <button
            onClick={() => handleChat()}
            disabled={!chatForm.message.trim()}
            className="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed"
          >
            Send
          </button>
        )}
      </div>
    </div>
  );

  const renderResponse = () => {
    if (!response) return null;

    return (
      <div className="mt-6 p-6 bg-gray-50 rounded-lg">
        <h3 className="text-lg font-semibold text-gray-900 mb-4">AI Response</h3>
        <div className="prose max-w-none">
          {response.content ? (
            <div className="whitespace-pre-wrap text-gray-700">{response.content}</div>
          ) : (
            <div className="whitespace-pre-wrap text-gray-700">{JSON.stringify(response, null, 2)}</div>
          )}
        </div>
      </div>
    );
  };

  return (
    <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50 p-4">
      <motion.div
        initial={{ opacity: 0, scale: 0.95 }}
        animate={{ opacity: 1, scale: 1 }}
        className="bg-white rounded-lg shadow-xl max-w-4xl w-full max-h-[90vh] overflow-y-auto"
      >
        <div className="p-6">
          <div className="flex items-center justify-between mb-6">
            <div className="flex items-center">
              <CpuChipIcon className="h-8 w-8 text-blue-600 mr-3" />
              <h2 className="text-2xl font-bold text-gray-900">AI Study Assistant</h2>
            </div>
            <button
              onClick={onClose}
              className="text-gray-400 hover:text-gray-600"
            >
              ✕
            </button>
          </div>

          <div className="flex space-x-1 mb-6 bg-gray-100 p-1 rounded-lg">
            {[
              { id: 'explain', label: 'Explain', icon: LightBulbIcon },
              { id: 'guide', label: 'Study Guide', icon: BookOpenIcon },
              { id: 'plan', label: 'Study Plan', icon: ClipboardDocumentListIcon },
              { id: 'resources', label: 'Resources', icon: DocumentTextIcon },
              { id: 'chat', label: 'Chat', icon: ChatBubbleLeftRightIcon }
            ].map(tab => {
              const Icon = tab.icon;
              return (
                <button
                  key={tab.id}
                  onClick={() => setActiveTab(tab.id as any)}
                  className={`flex-1 flex items-center justify-center px-4 py-2 rounded-md transition-colors ${
                    activeTab === tab.id
                      ? 'bg-white text-blue-600 shadow-sm'
                      : 'text-gray-600 hover:text-gray-900'
                  }`}
                >
                  <Icon className="h-4 w-4 mr-2" />
                  {tab.label}
                </button>
              );
            })}
          </div>

          {error && (
            <div className="mb-6 bg-red-50 border border-red-200 rounded-lg p-4">
              <p className="text-sm text-red-800">{error}</p>
            </div>
          )}

          {activeTab === 'explain' && renderExplainTab()}
          {activeTab === 'guide' && renderGuideTab()}
          {activeTab === 'plan' && renderPlanTab()}
          {activeTab === 'resources' && renderResourcesTab()}
          {activeTab === 'chat' && renderChatTab()}

          {renderResponse()}
        </div>
      </motion.div>
    </div>
  );
};

export default StudyAssistant;
