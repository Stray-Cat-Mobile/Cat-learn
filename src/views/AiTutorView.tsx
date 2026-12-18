import React, { useEffect, useState } from 'react';
import { SubPageHeader } from '../components/AppBar';
import { IosSheet } from '../components/IosSheet';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import type { NewsSegment, QuizQuestion, RouteId } from '../types';
import { buildApiHeaders, buildApiUrl, fetchWithTimeout } from '../utils/apiBase';

type AiTab = 'ask' | 'gen';
type GenType = 'flashcards' | 'quiz' | 'news';

interface GeneratedCardPayload {
  pattern: string;
  pos: string;
  meaning: string;
  nuance: string;
  example: string;
  exampleTranslation: string;
}

interface GeneratedNewsPayload {
  title: string;
  paragraphs: string[];
  translation: string;
  highlights: Array<{ word: string; reading: string; meaning: string }>;
}

function buildSegmentsWithHighlights(
  text: string,
  highlights: Array<{ word: string; reading: string; meaning: string }>
): NewsSegment[] {
  const valid = highlights.filter((h) => h.word && text.includes(h.word));
  if (valid.length === 0) return [{ text }];

  let segments: NewsSegment[] = [{ text }];
  for (const h of valid) {
    const nextSegments: NewsSegment[] = [];
    for (const seg of segments) {
      if (seg.dictWord || !seg.text.includes(h.word)) {
        nextSegments.push(seg);
        continue;
      }
      const parts = seg.text.split(h.word);
      parts.forEach((part, idx) => {
        if (part) nextSegments.push({ text: part });
        if (idx < parts.length - 1) {
          nextSegments.push({
            text: h.word,
            dictWord: {
              word: h.word,
              reading: h.reading,
              meaning: h.meaning,
            },
          });
        }
      });
    }
    segments = nextSegments;
  }
  return segments;
}

const GEMINI_MODELS = ['gemini-2.5-flash', 'gemini-2.5-pro', 'gemini-2.0-flash'] as const;

function isPlainRecord(value: unknown): value is Record<string, unknown> {
  return Boolean(value && typeof value === 'object' && !Array.isArray(value));
}

function shouldFallbackToDirectGemini(serverStatus: number | null, apiKey: string): boolean {
  if (!apiKey.trim()) return false;
  return serverStatus === null || serverStatus === 503 || serverStatus === 404;
}

async function callDirectGeminiApi(params: {
  apiKey: string;
  model: string;
  systemInstruction: string;
  prompt: string;
  responseSchema?: Record<string, unknown>;
}): Promise<string> {
  const model = params.model.trim() || 'gemini-2.5-flash';
  if (model.includes('/') || model.includes('?') || model.includes('#') || model.includes('..')) {
    throw new Error('Invalid Gemini model.');
  }
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const body: Record<string, unknown> = {
    systemInstruction: { parts: [{ text: params.systemInstruction }] },
    contents: [{ role: 'user', parts: [{ text: params.prompt }] }],
  };
  if (params.responseSchema) {
    body.generationConfig = {
      responseMimeType: 'application/json',
      responseSchema: params.responseSchema,
    };
  }
  const res = await fetchWithTimeout(
    url,
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': params.apiKey.trim(),
      },
      body: JSON.stringify(body),
    },
    30_000
  );
  const json = (await res.json().catch(() => ({}))) as {
    candidates?: Array<{ content?: { parts?: Array<{ text?: string; thought?: boolean }> } }>;
    error?: { message?: string };
  };
  if (!res.ok) {
    throw new Error(json.error?.message || `Gemini HTTP ${res.status}`);
  }
  const parts = json.candidates?.[0]?.content?.parts ?? [];
  const text = parts
    .filter((p) => p && p.thought !== true && typeof p.text === 'string' && p.text.trim())
    .map((p) => p.text!.trim())
    .join('\n')
    .trim();
  if (!text) {
    throw new Error('Empty response from Gemini API.');
  }
  return text;
}

export function AiTutorView() {
  const {
    activeTrack,
    currentTrackLevel,
    isItemLevelUnlocked,
    geminiConfigured,
    curriculum,
    learnerName,
    translationLang,
    chatMessages,
    setChatMessages,
    addCustomFlashcard,
    addCustomQuiz,
    addCustomNews,
    addXp,
    haptic,
    navigate,
    showToast,
    backendServerUrl,
    apiAuthToken,
    geminiApiKey,
    setGeminiApiKey,
    geminiModel,
    setGeminiModel,
  } = useApp();

  const meta = curriculum.trackMeta[activeTrack];
  const unlockedLevels = meta.aiLevels.filter((lv) =>
    isItemLevelUnlocked(activeTrack, lv)
  );
  const availableLevels = unlockedLevels.length > 0 ? unlockedLevels : [currentTrackLevel];

  const [tab, setTab] = useState<AiTab>('ask');
  const [chatInput, setChatInput] = useState('');
  const [chatLoading, setChatLoading] = useState(false);

  const [genType, setGenType] = useState<GenType>('flashcards');
  const [genLevel, setGenLevel] = useState<string>(currentTrackLevel);
  const [genTopic, setGenTopic] = useState<string>('Daily Life & Work');
  const [genLoading, setGenLoading] = useState(false);
  const [genPreview, setGenPreview] = useState<{
    badge: string;
    targetRoute: RouteId;
    body: string;
  } | null>(null);
  const [configSheetOpen, setConfigSheetOpen] = useState(false);
  const [showGeminiKey, setShowGeminiKey] = useState(false);

  useEffect(() => {
    setGenLevel(currentTrackLevel);
  }, [activeTrack, currentTrackLevel]);

  const sendChat = async (rawText: string) => {
    const text = rawText.trim();
    if (!text || chatLoading) return;

    haptic('light');
    const userMsg = {
      id: `u-${Date.now()}`,
      sender: learnerName.split(' ')[0] || 'You',
      text,
      isUser: true,
    };

    const updatedHistory = [...chatMessages, userMsg];
    setChatMessages(updatedHistory);
    setChatInput('');
    setChatLoading(true);

    try {
      let replyText = '';
      let serverStatus: number | null = null;
      try {
        const res = await fetchWithTimeout(
          buildApiUrl('/api/ai/chat', backendServerUrl),
          {
            method: 'POST',
            headers: buildApiHeaders({ 'Content-Type': 'application/json' }, apiAuthToken),
            body: JSON.stringify({
              track: activeTrack,
              message: text,
              translationLang,
              apiKey: geminiApiKey.trim() || undefined,
              model: geminiModel,
              history: updatedHistory.slice(-6).map((m) => ({
                sender: m.isUser ? 'user' : 'ai',
                text: m.text,
              })),
            }),
          },
          35_000
        );
        serverStatus = res.status;
        const contentType = (res.headers.get('content-type') || '').toLowerCase();
        const payload = (await res.json().catch(() => null)) as { reply?: unknown; error?: unknown } | null;
        if (!res.ok) {
          const errMsg = isPlainRecord(payload) && typeof payload.error === 'string' ? payload.error : '';
          throw new Error(errMsg || `Request failed (${res.status})`);
        }
        if (!isPlainRecord(payload)) {
          if (!contentType.includes('application/json')) {
            serverStatus = null;
          }
          throw new Error('Invalid JSON response from AI server.');
        }
        if (typeof payload.reply !== 'string' || !payload.reply.trim()) {
          throw new Error('Empty response from AI server.');
        }
        replyText = payload.reply;
      } catch (serverErr) {
        if (!shouldFallbackToDirectGemini(serverStatus, geminiApiKey)) {
          throw serverErr;
        }
        const recentHistory = updatedHistory
          .slice(-6)
          .map((m) => `${m.isUser ? 'Learner' : 'Tutor'}: ${m.text}`)
          .join('\n');
        replyText = await callDirectGeminiApi({
          apiKey: geminiApiKey,
          model: geminiModel,
          systemInstruction: `You are Bunpro AI, a warm, concise, expert ${meta.aiTrackName} grammar and vocabulary tutor. Explain nuances clearly, provide 2-3 natural example sentences with ${translationLang} translations and readings where helpful, and keep formatting clean and easy to scan on mobile and desktop.`,
          prompt: recentHistory
            ? `Recent conversation:\n${recentHistory}\n\nLearner's new question: ${text}`
            : text,
        });
      }

      setChatMessages((prev) => [
        ...prev,
        {
          id: `ai-${Date.now()}`,
          sender: 'Bunpro AI',
          text: replyText || 'No response received.',
          isUser: false,
        },
      ]);
      addXp(10);
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Unable to reach AI Tutor';
      setChatMessages((prev) => [
        ...prev,
        {
          id: `err-${Date.now()}`,
          sender: 'Bunpro AI',
          text: `Could not reach the AI service: ${msg}`,
          isUser: false,
        },
      ]);
    } finally {
      setChatLoading(false);
    }
  };

  const handleChatSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    void sendChat(chatInput);
  };

  const handleGenerate = async () => {
    if (genLoading) return;
    const topic = genTopic.trim() || 'Daily Life & Work';
    setGenLoading(true);
    setGenPreview(null);

    try {
      let generatedData: unknown;
      let serverStatus: number | null = null;
      try {
        const res = await fetchWithTimeout(
          buildApiUrl('/api/ai/generate', backendServerUrl),
          {
            method: 'POST',
            headers: buildApiHeaders({ 'Content-Type': 'application/json' }, apiAuthToken),
            body: JSON.stringify({
              track: activeTrack,
              type: genType,
              level: genLevel,
              topic,
              translationLang,
              apiKey: geminiApiKey.trim() || undefined,
              model: geminiModel,
            }),
          },
          35_000
        );
        serverStatus = res.status;
        const contentType = (res.headers.get('content-type') || '').toLowerCase();
        const payload = (await res.json().catch(() => null)) as {
          type?: GenType;
          level?: string;
          topic?: string;
          data?: unknown;
          error?: unknown;
        } | null;

        if (!res.ok) {
          const errMsg = isPlainRecord(payload) && typeof payload.error === 'string' ? payload.error : '';
          throw new Error(errMsg || `Generation failed (${res.status})`);
        }
        if (!isPlainRecord(payload)) {
          if (!contentType.includes('application/json')) {
            serverStatus = null;
          }
          throw new Error('Invalid JSON response from AI server.');
        }
        generatedData = payload.data;
      } catch (serverErr) {
        if (!shouldFallbackToDirectGemini(serverStatus, geminiApiKey)) {
          throw serverErr;
        }
        const sys =
          genType === 'flashcards'
            ? `You create concise, accurate ${meta.aiTrackName} grammar/vocabulary flashcards. Return valid JSON matching the schema.`
            : genType === 'quiz'
            ? `You create accurate ${meta.aiTrackName} exam-style multiple choice questions. Return valid JSON matching the schema.`
            : `You are a graded news editor for ${meta.aiTrackName} learners. Return valid JSON matching the schema.`;
        const promptText =
          genType === 'flashcards'
            ? `Generate 3 high-yield ${meta.aiTrackName} study flashcards at level "${genLevel}" about topic "${topic}". Provide meanings and translations in ${translationLang}.`
            : genType === 'quiz'
            ? `Generate 3 multiple-choice ${meta.aiTrackName} mini-test questions at level "${genLevel}" on topic "${topic}". Include a fill-in-the-blank prompt, ${translationLang} hint, and 4 options with 1 correct answer index (0-3).`
            : `Write a short graded news article in ${meta.aiTrackName} at level "${genLevel}" about "${topic}". Include 2 short paragraphs, a ${translationLang} translation, and 2 key highlighted words/grammar points with readings and meanings.`;
        const schema =
          genType === 'flashcards'
            ? {
                type: 'OBJECT',
                properties: {
                  cards: {
                    type: 'ARRAY',
                    items: {
                      type: 'OBJECT',
                      properties: {
                        pattern: { type: 'STRING' },
                        pos: { type: 'STRING' },
                        meaning: { type: 'STRING' },
                        nuance: { type: 'STRING' },
                        example: { type: 'STRING' },
                        exampleTranslation: { type: 'STRING' },
                      },
                      required: ['pattern', 'pos', 'meaning', 'nuance', 'example', 'exampleTranslation'],
                    },
                  },
                },
                required: ['cards'],
              }
            : genType === 'quiz'
            ? {
                type: 'OBJECT',
                properties: {
                  questions: {
                    type: 'ARRAY',
                    items: {
                      type: 'OBJECT',
                      properties: {
                        cat: { type: 'STRING' },
                        prompt: { type: 'STRING' },
                        en: { type: 'STRING' },
                        options: { type: 'ARRAY', items: { type: 'STRING' } },
                        answer: { type: 'INTEGER' },
                      },
                      required: ['cat', 'prompt', 'en', 'options', 'answer'],
                    },
                  },
                },
                required: ['questions'],
              }
            : {
                type: 'OBJECT',
                properties: {
                  title: { type: 'STRING' },
                  paragraphs: { type: 'ARRAY', items: { type: 'STRING' } },
                  translation: { type: 'STRING' },
                  highlights: {
                    type: 'ARRAY',
                    items: {
                      type: 'OBJECT',
                      properties: {
                        word: { type: 'STRING' },
                        reading: { type: 'STRING' },
                        meaning: { type: 'STRING' },
                      },
                      required: ['word', 'reading', 'meaning'],
                    },
                  },
                },
                required: ['title', 'paragraphs', 'translation', 'highlights'],
              };
        const rawJson = await callDirectGeminiApi({
          apiKey: geminiApiKey,
          model: geminiModel,
          systemInstruction: sys,
          prompt: promptText,
          responseSchema: schema,
        });
        const cleanedJson = rawJson
          .replace(/^```(?:json)?\s*/i, '')
          .replace(/\s*```$/i, '')
          .trim();
        generatedData = JSON.parse(cleanedJson);
      }

      if (genType === 'flashcards') {
        const rawCards = isPlainRecord(generatedData) && Array.isArray(generatedData.cards)
          ? generatedData.cards
          : [];
        const cards: GeneratedCardPayload[] = rawCards
          .filter(
            (c): c is Record<string, unknown> =>
              isPlainRecord(c) &&
              typeof c.pattern === 'string' &&
              Boolean(c.pattern.trim()) &&
              typeof c.meaning === 'string' &&
              Boolean(c.meaning.trim())
          )
          .map((c) => ({
            pattern: (c.pattern as string).trim(),
            pos: typeof c.pos === 'string' ? c.pos.trim() : '',
            meaning: (c.meaning as string).trim(),
            nuance: typeof c.nuance === 'string' ? c.nuance.trim() : '',
            example: typeof c.example === 'string' ? c.example.trim() : '',
            exampleTranslation:
              typeof c.exampleTranslation === 'string' ? c.exampleTranslation.trim() : '',
          }));
        if (cards.length === 0) {
          throw new Error('AI returned no valid flashcards. Try refining your topic.');
        }
        cards
          .slice()
          .reverse()
          .forEach((c) => {
            addCustomFlashcard({
              track: activeTrack,
              lang: meta.langCode,
              level: genLevel,
              stage: `${genLevel} · AI Generated`,
              pattern: c.pattern,
              pos: c.pos,
              meaning: c.meaning,
              nuance: c.nuance,
              jp: c.example,
              en: c.exampleTranslation,
            });
          });

        const formatted = cards
          .map(
            (c, idx) =>
              `${idx + 1}. ${c.pattern} — ${c.meaning}\n   ${c.example}\n   (${c.exampleTranslation})`
          )
          .join('\n\n');

        setGenPreview({
          badge: `${genLevel} · ${cards.length} Flashcards Saved`,
          targetRoute: 'flashcards',
          body: formatted || 'Flashcards generated and added to your deck.',
        });
        addXp(25);
        showToast(`Added ${cards.length} AI flashcards!`);
      } else if (genType === 'quiz') {
        const rawQuestions =
          isPlainRecord(generatedData) && Array.isArray(generatedData.questions)
            ? generatedData.questions
            : [];
        const questions: QuizQuestion[] = rawQuestions
          .filter(
            (q): q is Record<string, unknown> =>
              isPlainRecord(q) &&
              typeof q.prompt === 'string' &&
              Boolean(q.prompt.trim()) &&
              Array.isArray(q.options) &&
              q.options.length >= 2 &&
              q.options.every((opt) => typeof opt === 'string') &&
              typeof q.answer === 'number' &&
              Number.isInteger(q.answer) &&
              q.answer >= 0 &&
              q.answer < q.options.length
          )
          .map((q) => ({
            cat: typeof q.cat === 'string' && q.cat.trim() ? q.cat.trim() : genLevel,
            prompt: (q.prompt as string).trim(),
            en: typeof q.en === 'string' ? q.en.trim() : '',
            options: (q.options as string[]).map((opt) => opt.trim()),
            answer: q.answer as number,
            level: genLevel,
          }));
        if (questions.length === 0) {
          throw new Error('AI returned no valid quiz questions. Try refining your topic.');
        }
        addCustomQuiz(activeTrack, questions);
        const formatted = questions
          .map(
            (q, idx) =>
              `Q${idx + 1}: ${q.prompt}\n${q.options
                .map((opt, i) => `${String.fromCharCode(65 + i)}) ${opt}`)
                .join('   ')}\nAnswer: ${q.options[q.answer] || ''}`
          )
          .join('\n\n');

        setGenPreview({
          badge: `${genLevel} · ${questions.length} Quiz Questions Saved`,
          targetRoute: 'tests',
          body: formatted || 'Mini test generated and ready in Daily & Mini Tests.',
        });
        addXp(25);
        showToast(`Saved ${questions.length} AI quiz questions!`);
      } else {
        const rawArticle = isPlainRecord(generatedData) ? generatedData : {};
        const paras = Array.isArray(rawArticle.paragraphs)
          ? rawArticle.paragraphs
              .filter((p): p is string => typeof p === 'string' && Boolean(p.trim()))
              .map((p) => p.trim())
          : [];
        if (paras.length === 0) {
          throw new Error('AI returned no valid news paragraphs. Try refining your topic.');
        }
        const highlights = Array.isArray(rawArticle.highlights)
          ? rawArticle.highlights
              .filter(
                (h): h is Record<string, unknown> =>
                  isPlainRecord(h) && typeof h.word === 'string' && Boolean(h.word.trim())
              )
              .map((h) => ({
                word: (h.word as string).trim(),
                reading: typeof h.reading === 'string' ? h.reading.trim() : '',
                meaning: typeof h.meaning === 'string' ? h.meaning.trim() : '',
              }))
          : [];
        const article: GeneratedNewsPayload = {
          title:
            typeof rawArticle.title === 'string' && rawArticle.title.trim()
              ? rawArticle.title.trim()
              : `${topic} (${genLevel})`,
          paragraphs: paras,
          translation: typeof rawArticle.translation === 'string' ? rawArticle.translation.trim() : '',
          highlights,
        };
        const title = article.title;
        addCustomNews({
          track: activeTrack,
          lang: meta.langCode,
          level: genLevel,
          badge: `AI Read · ${genLevel}`,
          date: 'Just now',
          readTime: '2 min',
          titleSegments: [{ text: title }],
          paragraphs: paras.map((p) => buildSegmentsWithHighlights(p, highlights)),
          translation: article.translation,
          speech: `${title}。${paras.join(' ')}`,
          grammarIds: [],
        });

        setGenPreview({
          badge: `${genLevel} · Daily News Saved`,
          targetRoute: 'daily-news',
          body: `${title}\n\n${paras.join('\n\n')}\n\n${article.translation}`,
        });
        addXp(25);
        showToast('Saved AI article to Daily News!');
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Generation failed';
      setGenPreview({
        badge: 'Error',
        targetRoute: 'ai-studio',
        body: `Could not generate lesson: ${msg}`,
      });
    } finally {
      setGenLoading(false);
    }
  };

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title="AI Tutor & Gen"
        subtitle={`Powered by Gemini · ${meta.aiTrackName}`}
        rightSlot={
          <div className="flex items-center gap-1.5 shrink-0">
            {geminiConfigured && (
              <span className="hidden sm:inline-flex font-label text-label-sm bg-success text-on-success px-2.5 py-1 rounded-full shrink-0 whitespace-nowrap">
                Server Gemini Key Active
              </span>
            )}
            <span className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full shrink-0 whitespace-nowrap">
              {currentTrackLevel}
            </span>
            <button
              type="button"
              onClick={() => setConfigSheetOpen(true)}
              aria-label="AI API settings"
              className="w-8 h-8 rounded-full bg-surface border border-line text-ink hover:bg-surface-2 flex items-center justify-center shrink-0 cursor-pointer ios-press"
            >
              <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                settings
              </span>
            </button>
          </div>
        }
      />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-4 max-w-3xl w-full mx-auto">
        <TrackSwitcher ariaLabel="AI language track" />

        {geminiConfigured && (
          <div className="sm:hidden flex items-center justify-between gap-2 bg-surface border border-line rounded-2xl px-3.5 py-2">
            <span className="font-body text-body-sm text-ink-2">Gemini Server Status</span>
            <span className="font-label text-label-sm bg-success text-on-success px-2.5 py-0.5 rounded-full">
              Server Gemini Key Active
            </span>
          </div>
        )}

        {/* Mode Switcher: Ask AI vs Generate Lesson */}
        <div
          role="tablist"
          aria-label="AI Studio modes"
          className="grid grid-cols-2 bg-surface-2 p-1 rounded-full border border-line gap-1"
        >
          <button
            type="button"
            role="tab"
            aria-selected={tab === 'ask'}
            onClick={() => setTab('ask')}
            className={`py-2 px-3 rounded-full font-label text-label-md transition-colors cursor-pointer ${
              tab === 'ask' ? 'bg-primary text-on-primary' : 'text-ink-2 hover:text-ink'
            }`}
          >
            Ask AI
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={tab === 'gen'}
            onClick={() => setTab('gen')}
            className={`py-2 px-3 rounded-full font-label text-label-md transition-colors cursor-pointer ${
              tab === 'gen' ? 'bg-primary text-on-primary' : 'text-ink-2 hover:text-ink'
            }`}
          >
            Generate Lesson
          </button>
        </div>

        {/* Panel 1: Ask AI */}
        {tab === 'ask' ? (
          <section aria-label="Ask AI Tutor" className="flex flex-col gap-3">
            <div className="flex items-center gap-2 overflow-x-auto pb-1">
              {meta.aiPromptChips.map((chip) => (
                <button
                  key={chip}
                  type="button"
                  onClick={() => void sendChat(chip)}
                  className="px-3 py-1.5 rounded-full bg-surface border border-line text-ink hover:border-primary shrink-0 cursor-pointer transition-colors"
                >
                  <span className="font-label text-label-sm whitespace-nowrap">{chip}</span>
                </button>
              ))}
            </div>

            <div className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-3 min-h-[260px] max-h-[460px] overflow-y-auto">
              {chatMessages.map((msg) => (
                <div
                  key={msg.id}
                  className={`rounded-2xl p-3 flex flex-col gap-1 ${
                    msg.isUser
                      ? 'bg-primary-soft self-end max-w-[85%]'
                      : 'bg-surface-2 self-start max-w-[92%]'
                  }`}
                >
                  <span
                    className={`font-label text-label-sm ${
                      msg.isUser ? 'text-on-primary-soft' : 'text-primary'
                    }`}
                  >
                    {msg.sender}
                  </span>
                  <p className="font-body text-body-md text-ink whitespace-pre-wrap text-pretty">
                    {msg.text}
                  </p>
                </div>
              ))}
              {chatLoading && (
                <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1 self-start max-w-[80%]">
                  <span className="font-label text-label-sm text-primary">Bunpro AI</span>
                  <p className="font-body text-body-md text-ink-2">Thinking…</p>
                </div>
              )}
            </div>

            <form onSubmit={handleChatSubmit} className="flex items-center gap-2">
              <input
                type="text"
                value={chatInput}
                onChange={(e) => setChatInput(e.target.value)}
                placeholder="Ask about any grammar point..."
                aria-label="Ask AI question"
                className="flex-1 min-w-0 bg-surface border border-line rounded-full px-4 py-3 font-body text-body-md text-ink placeholder:text-ink-2 focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
              />
              <button
                type="submit"
                disabled={chatLoading || !chatInput.trim()}
                aria-label="Send message"
                className="w-11 h-11 rounded-full bg-primary text-on-primary flex items-center justify-center shadow-sm hover:opacity-95 disabled:opacity-50 shrink-0 cursor-pointer"
              >
                <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                  send
                </span>
              </button>
            </form>
          </section>
        ) : (
          /* Panel 2: Generate Lesson */
          <section aria-label="Generate new lesson" className="flex flex-col gap-4">
            <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-4">
              <div className="flex flex-col gap-1.5">
                <span className="font-label text-label-md text-ink">
                  What do you want to generate?
                </span>
                <div className="grid grid-cols-3 gap-2">
                  {(
                    [
                      { id: 'flashcards', label: 'Flashcards' },
                      { id: 'quiz', label: 'Mini Test' },
                      { id: 'news', label: 'Daily News' },
                    ] as const
                  ).map((item) => {
                    const active = genType === item.id;
                    return (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => setGenType(item.id)}
                        className={`py-2 px-2 rounded-2xl border font-label text-label-sm transition-colors cursor-pointer ${
                          active
                            ? 'bg-primary-soft text-on-primary-soft border-primary'
                            : 'bg-surface-2 text-ink border-line hover:border-primary'
                        }`}
                      >
                        {item.label}
                      </button>
                    );
                  })}
                </div>
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div className="flex flex-col gap-1">
                  <label htmlFor="gen-level" className="font-label text-label-sm text-ink-2">
                    Level
                  </label>
                  <select
                    id="gen-level"
                    value={genLevel}
                    onChange={(e) => setGenLevel(e.target.value)}
                    className="bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
                  >
                    {availableLevels.map((lv) => (
                      <option key={lv} value={lv}>
                        {lv}
                      </option>
                    ))}
                  </select>
                  <span className="font-body text-body-sm text-ink-2">
                    Unlocked up to {currentTrackLevel}
                  </span>
                </div>
                <div className="flex flex-col gap-1">
                  <label htmlFor="gen-topic" className="font-label text-label-sm text-ink-2">
                    Topic
                  </label>
                  <input
                    id="gen-topic"
                    type="text"
                    value={genTopic}
                    onChange={(e) => setGenTopic(e.target.value)}
                    className="bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
                  />
                </div>
              </div>

              <button
                type="button"
                disabled={genLoading}
                onClick={() => void handleGenerate()}
                className="w-full py-3 px-5 rounded-full bg-primary text-on-primary font-label text-label-lg flex items-center justify-center gap-2 hover:opacity-95 disabled:opacity-60 cursor-pointer"
              >
                <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                  auto_awesome
                </span>
                <span>{genLoading ? 'Generating lesson…' : 'Generate with Gemini'}</span>
              </button>
            </article>

            {genPreview && (
              <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-3">
                <div className="flex items-center justify-between gap-2 flex-wrap">
                  <span
                    className={`font-label text-label-sm px-3 py-1 rounded-full ${
                      genPreview.badge === 'Error'
                        ? 'bg-danger text-on-danger'
                        : 'bg-secondary text-on-secondary'
                    }`}
                  >
                    {genPreview.badge}
                  </span>
                  {genPreview.targetRoute !== 'ai-studio' && (
                    <button
                      type="button"
                      onClick={() => navigate(genPreview.targetRoute)}
                      className="font-label text-label-sm text-primary underline cursor-pointer"
                    >
                      Open in Study Mode
                    </button>
                  )}
                </div>
                <div className="font-body text-body-md text-ink whitespace-pre-wrap text-pretty">
                  {genPreview.body}
                </div>
              </article>
            )}
          </section>
        )}
      </main>

      <IosSheet
        open={configSheetOpen}
        onClose={() => setConfigSheetOpen(false)}
        title="Gemini API Settings"
        subtitle="Configure your Google Gemini key & model"
      >
        <div className="flex flex-col gap-3.5">
          {geminiConfigured && (
            <div className="bg-success/10 border border-success/30 text-ink rounded-2xl px-3.5 py-2.5 flex items-center justify-between gap-2">
              <span className="font-body text-body-sm">
                Project server key is configured and ready.
              </span>
              <span className="font-label text-label-sm bg-success text-on-success px-2.5 py-0.5 rounded-full shrink-0">
                Server Gemini Key Active
              </span>
            </div>
          )}
          <div className="flex flex-col gap-1">
            <label htmlFor="ai-sheet-gemini-key" className="font-label text-label-sm text-ink-2">
              Gemini API Key
            </label>
            <div className="flex items-center gap-2">
              <input
                id="ai-sheet-gemini-key"
                type={showGeminiKey ? 'text' : 'password'}
                value={geminiApiKey}
                onChange={(e) => setGeminiApiKey(e.target.value)}
                placeholder="AIza..."
                className="flex-1 min-w-0 bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary"
              />
              <button
                type="button"
                onClick={() => setShowGeminiKey((v) => !v)}
                aria-label={showGeminiKey ? 'Hide Gemini API key' : 'Show Gemini API key'}
                className="w-9 h-9 rounded-xl bg-surface-2 border border-line text-ink-2 flex items-center justify-center shrink-0 cursor-pointer"
              >
                <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                  {showGeminiKey ? 'visibility_off' : 'visibility'}
                </span>
              </button>
            </div>
          </div>

          <div className="flex flex-col gap-1">
            <label htmlFor="ai-sheet-gemini-model" className="font-label text-label-sm text-ink-2">
              Gemini Model
            </label>
            <select
              id="ai-sheet-gemini-model"
              value={geminiModel}
              onChange={(e) => setGeminiModel(e.target.value)}
              className="bg-surface-2 border border-line rounded-xl px-3 py-2 font-body text-body-sm text-ink focus:outline-none focus:border-primary"
            >
              {GEMINI_MODELS.map((m) => (
                <option key={m} value={m}>
                  {m}
                </option>
              ))}
            </select>
          </div>

          <button
            type="button"
            onClick={() => {
              setConfigSheetOpen(false);
              navigate('settings');
            }}
            className="w-full py-2.5 rounded-full bg-surface-2 border border-line text-ink font-label text-label-md cursor-pointer ios-press"
          >
            Open Settings for ElevenLabs (11Labs) &amp; API Keys
          </button>

          <button
            type="button"
            onClick={() => {
              setConfigSheetOpen(false);
              showToast(geminiApiKey.trim() ? 'Gemini API settings saved' : 'Using default server key');
            }}
            className="w-full py-3 rounded-full bg-primary text-on-primary font-label text-label-lg cursor-pointer ios-press"
          >
            Done
          </button>
        </div>
      </IosSheet>
    </div>
  );
}
