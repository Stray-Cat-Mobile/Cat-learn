import React, { useEffect, useState } from 'react';
import { SubPageHeader } from '../components/AppBar';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import { TRACK_META } from '../data/tracksData';
import type { NewsSegment, QuizQuestion, RouteId } from '../types';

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

export function AiTutorView() {
  const {
    activeTrack,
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
  } = useApp();

  const meta = TRACK_META[activeTrack];
  const [tab, setTab] = useState<AiTab>('ask');
  const [chatInput, setChatInput] = useState('');
  const [chatLoading, setChatLoading] = useState(false);

  const [genType, setGenType] = useState<GenType>('flashcards');
  const [genLevel, setGenLevel] = useState<string>(meta.aiDefaultLevel);
  const [genTopic, setGenTopic] = useState<string>('Daily Life & Work');
  const [genLoading, setGenLoading] = useState(false);
  const [genPreview, setGenPreview] = useState<{
    badge: string;
    targetRoute: RouteId;
    body: string;
  } | null>(null);

  useEffect(() => {
    setGenLevel(meta.aiDefaultLevel);
  }, [activeTrack, meta.aiDefaultLevel]);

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
      const res = await fetch('/api/ai/chat', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          track: activeTrack,
          message: text,
          translationLang,
          history: updatedHistory.slice(-6).map((m) => ({
            sender: m.isUser ? 'user' : 'ai',
            text: m.text,
          })),
        }),
      });
      const payload = (await res.json()) as { reply?: string; error?: string };
      if (!res.ok) {
        throw new Error(payload.error || `Request failed (${res.status})`);
      }

      setChatMessages((prev) => [
        ...prev,
        {
          id: `ai-${Date.now()}`,
          sender: 'Bunpro AI',
          text: payload.reply || 'No response received.',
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
      const res = await fetch('/api/ai/generate', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          track: activeTrack,
          type: genType,
          level: genLevel,
          topic,
          translationLang,
        }),
      });

      const payload = (await res.json()) as {
        type: GenType;
        level: string;
        topic: string;
        data?: unknown;
        error?: string;
      };

      if (!res.ok) {
        throw new Error(payload.error || `Generation failed (${res.status})`);
      }

      if (genType === 'flashcards') {
        const cards = ((payload.data as { cards?: GeneratedCardPayload[] })?.cards || []);
        cards
          .slice()
          .reverse()
          .forEach((c) => {
            addCustomFlashcard({
              track: activeTrack,
              lang: meta.langCode,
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
        const questions =
          ((payload.data as { questions?: QuizQuestion[] })?.questions || []);
        if (questions.length > 0) {
          addCustomQuiz(activeTrack, questions);
        }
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
        const article = payload.data as GeneratedNewsPayload;
        const title = article?.title || `${topic} (${genLevel})`;
        const paras = article?.paragraphs || [];
        const highlights = article?.highlights || [];
        addCustomNews({
          track: activeTrack,
          lang: meta.langCode,
          badge: `AI Read · ${genLevel}`,
          date: 'Just now',
          readTime: '2 min',
          titleSegments: [{ text: title }],
          paragraphs: paras.map((p) => buildSegmentsWithHighlights(p, highlights)),
          translation: article?.translation || '',
          speech: `${title}。${paras.join(' ')}`,
          grammarIds: [],
        });

        setGenPreview({
          badge: `${genLevel} · Daily News Saved`,
          targetRoute: 'daily-news',
          body: `${title}\n\n${paras.join('\n\n')}\n\n${article?.translation || ''}`,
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
          <span className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full shrink-0 whitespace-nowrap">
            {meta.levelBadge}
          </span>
        }
      />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-4 max-w-3xl w-full mx-auto">
        <TrackSwitcher ariaLabel="AI language track" />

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
                    {meta.aiLevels.map((lv) => (
                      <option key={lv} value={lv}>
                        {lv}
                      </option>
                    ))}
                  </select>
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
    </div>
  );
}
