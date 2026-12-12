import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { SubPageHeader } from '../components/AppBar';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import { speakUtterance } from '../utils/speech';

interface StrokePoint {
  x: number;
  y: number;
}

export function KanjiVocabView() {
  const {
    activeTrack,
    currentTrackLevel,
    isItemLevelUnlocked,
    curriculum,
    voicePreset,
    practicedChars,
    markCharPracticed,
    addCustomFlashcard,
    addXp,
    addStudyHistory,
    haptic,
    showToast,
  } = useApp();
  const meta = curriculum.trackMeta[activeTrack];
  const trackData = curriculum.kanjiVocabByTrack[activeTrack];

  const visibleChars = useMemo(() => {
    const filtered = trackData.chars.filter((c) => isItemLevelUnlocked(activeTrack, c.level));
    return filtered.length > 0 ? filtered : trackData.chars;
  }, [activeTrack, isItemLevelUnlocked, trackData.chars]);

  const visibleVocab = useMemo(() => {
    const filtered = trackData.vocab.filter((v) => isItemLevelUnlocked(activeTrack, v.level));
    return filtered.length > 0 ? filtered : trackData.vocab;
  }, [activeTrack, isItemLevelUnlocked, trackData.vocab]);

  const [tab, setTab] = useState<'writing' | 'vocab'>('writing');
  const [charIdx, setCharIdx] = useState(0);
  const [showGuide, setShowGuide] = useState(true);
  const [strokeCount, setStrokeCount] = useState(0);
  const [vocabSearch, setVocabSearch] = useState('');

  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const drawingRef = useRef(false);
  const strokesRef = useRef<StrokePoint[][]>([]);
  const currentStrokeRef = useRef<StrokePoint[]>([]);

  const selectedChar = visibleChars[charIdx] || visibleChars[0];
  const charKey = `${activeTrack}:${selectedChar.ch}`;
  const isPracticed = practicedChars.includes(charKey);

  const redrawStrokes = useCallback(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    ctx.clearRect(0, 0, canvas.width, canvas.height);

    const inkColor =
      getComputedStyle(document.documentElement).getPropertyValue('--bp-ink').trim() || '#331820';
    ctx.lineWidth = 6;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.strokeStyle = inkColor;

    for (const stroke of strokesRef.current) {
      if (stroke.length === 0) continue;
      ctx.beginPath();
      ctx.moveTo(stroke[0].x, stroke[0].y);
      for (let i = 1; i < stroke.length; i++) {
        ctx.lineTo(stroke[i].x, stroke[i].y);
      }
      ctx.stroke();
    }
  }, []);

  const clearCanvas = useCallback(() => {
    strokesRef.current = [];
    currentStrokeRef.current = [];
    setStrokeCount(0);
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (ctx) ctx.clearRect(0, 0, canvas.width, canvas.height);
  }, []);

  const undoStroke = () => {
    if (strokesRef.current.length === 0) return;
    haptic('light');
    strokesRef.current = strokesRef.current.slice(0, -1);
    setStrokeCount(strokesRef.current.length);
    redrawStrokes();
  };

  useEffect(() => {
    setCharIdx(0);
    setVocabSearch('');
    clearCanvas();
  }, [activeTrack, currentTrackLevel, clearCanvas]);

  useEffect(() => {
    clearCanvas();
  }, [charIdx, clearCanvas]);

  const getPos = (e: React.MouseEvent<HTMLCanvasElement> | React.TouchEvent<HTMLCanvasElement>) => {
    const canvas = canvasRef.current;
    if (!canvas) return { x: 0, y: 0 };
    const rect = canvas.getBoundingClientRect();
    let clientX = 0;
    let clientY = 0;
    if ('touches' in e && e.touches.length > 0) {
      clientX = e.touches[0].clientX;
      clientY = e.touches[0].clientY;
    } else if ('clientX' in e) {
      clientX = e.clientX;
      clientY = e.clientY;
    }
    return {
      x: (clientX - rect.left) * (canvas.width / rect.width),
      y: (clientY - rect.top) * (canvas.height / rect.height),
    };
  };

  const startDraw = (e: React.MouseEvent<HTMLCanvasElement> | React.TouchEvent<HTMLCanvasElement>) => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    drawingRef.current = true;
    const inkColor =
      getComputedStyle(document.documentElement).getPropertyValue('--bp-ink').trim() || '#331820';
    ctx.lineWidth = 6;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.strokeStyle = inkColor;
    const p = getPos(e);
    currentStrokeRef.current = [p];
    ctx.beginPath();
    ctx.moveTo(p.x, p.y);
  };

  const moveDraw = (e: React.MouseEvent<HTMLCanvasElement> | React.TouchEvent<HTMLCanvasElement>) => {
    if (!drawingRef.current) return;
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    const p = getPos(e);
    currentStrokeRef.current.push(p);
    ctx.lineTo(p.x, p.y);
    ctx.stroke();
  };

  const endDraw = () => {
    if (!drawingRef.current) return;
    drawingRef.current = false;
    if (currentStrokeRef.current.length > 0) {
      strokesRef.current = [...strokesRef.current, currentStrokeRef.current];
      currentStrokeRef.current = [];
      setStrokeCount(strokesRef.current.length);
    }
  };

  const saveCard = (pattern: string, pos: string, meaning: string) => {
    addCustomFlashcard({
      track: activeTrack,
      lang: meta.langCode,
      stage: `${meta.kvBadge} · Writing & Vocab`,
      pattern,
      pos,
      meaning,
      nuance: `Added from ${meta.kvTitle}`,
      jp: pattern,
      en: meaning,
    });
    showToast(`Added "${pattern}" to Flashcards`);
  };

  const handleMarkPracticed = () => {
    markCharPracticed(charKey);
    if (!isPracticed) {
      addXp(15);
      addStudyHistory({
        track: activeTrack,
        title: `${selectedChar.ch} · ${selectedChar.meaning}`,
        subtitle: `Writing practice (${Math.max(1, strokeCount)} strokes)`,
        xp: 15,
        kind: 'writing',
      });
    }
    showToast(`Practiced "${selectedChar.ch}" · +15 XP`);
  };

  const filteredVocab = useMemo(() => {
    const q = vocabSearch.trim().toLowerCase();
    if (!q) return visibleVocab;
    return visibleVocab.filter(
      (v) =>
        v.word.toLowerCase().includes(q) ||
        v.sub.toLowerCase().includes(q) ||
        v.meaning.toLowerCase().includes(q)
    );
  }, [visibleVocab, vocabSearch]);

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title={meta.kvTitle}
        subtitle={`${currentTrackLevel} · ${meta.kvSub}`}
        rightSlot={
          <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full">
            {currentTrackLevel}
          </span>
        }
      />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-5 max-w-3xl w-full mx-auto">
        <TrackSwitcher ariaLabel="Writing and Vocab track" />

        {/* Mode Switcher */}
        <div
          role="tablist"
          aria-label="Kanji and Vocab tabs"
          className="grid grid-cols-2 bg-surface-2 p-1 rounded-full border border-line gap-1"
        >
          <button
            type="button"
            role="tab"
            aria-selected={tab === 'writing'}
            onClick={() => setTab('writing')}
            className={`py-2 px-3 rounded-full font-label text-label-md transition-colors cursor-pointer ios-press ${
              tab === 'writing' ? 'bg-primary text-on-primary' : 'text-ink-2 hover:text-ink'
            }`}
          >
            {meta.kvTabLabel}
          </button>
          <button
            type="button"
            role="tab"
            aria-selected={tab === 'vocab'}
            onClick={() => setTab('vocab')}
            className={`py-2 px-3 rounded-full font-label text-label-md transition-colors cursor-pointer ios-press ${
              tab === 'vocab' ? 'bg-primary text-on-primary' : 'text-ink-2 hover:text-ink'
            }`}
          >
            Vocabulary
          </button>
        </div>

        {tab === 'writing' ? (
          <section aria-label="Writing Practice" className="flex flex-col gap-4">
            {/* Character Selector with practiced badge */}
            <div className="grid grid-cols-4 gap-2">
              {visibleChars.map((c, i) => {
                const active = i === charIdx;
                const done = practicedChars.includes(`${activeTrack}:${c.ch}`);
                return (
                  <button
                    key={c.ch}
                    type="button"
                    onClick={() => {
                      haptic('light');
                      setCharIdx(i);
                    }}
                    className={`relative py-2.5 rounded-2xl border font-headline text-headline-md transition-colors cursor-pointer ios-press ${
                      active
                        ? 'bg-primary-soft text-on-primary-soft border-primary'
                        : 'bg-surface text-ink border-line hover:border-primary'
                    }`}
                  >
                    {c.ch}
                    {done && (
                      <span
                        className="absolute top-1.5 right-1.5 w-4 h-4 rounded-full bg-success text-on-success flex items-center justify-center"
                        aria-label="Practiced"
                      >
                        <span className="material-symbols-outlined text-[12px]" aria-hidden="true">
                          check
                        </span>
                      </span>
                    )}
                  </button>
                );
              })}
            </div>

            {/* Details & Drawing Pad */}
            <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-4">
              <div className="flex items-start justify-between gap-3">
                <div className="flex flex-col gap-1">
                  <div className="flex items-center gap-2 flex-wrap">
                    <h2 className="font-headline text-headline-md text-ink">
                      {selectedChar.meaning}
                    </h2>
                    {isPracticed && (
                      <span className="font-label text-label-sm bg-success text-on-success px-2.5 py-0.5 rounded-full">
                        Practiced
                      </span>
                    )}
                  </div>
                  <span className="font-body text-body-sm text-ink-2">
                    {selectedChar.readings} · {strokeCount} strokes drawn
                  </span>
                </div>
                <div className="flex items-center gap-1.5 shrink-0">
                  <button
                    type="button"
                    aria-label={showGuide ? 'Hide ghost guide' : 'Show ghost guide'}
                    aria-pressed={showGuide}
                    onClick={() => {
                      haptic('light');
                      setShowGuide((v) => !v);
                    }}
                    className={`inline-flex items-center justify-center w-10 h-10 rounded-full border transition-colors cursor-pointer ios-press ${
                      showGuide
                        ? 'bg-primary-soft border-primary text-primary'
                        : 'bg-surface-2 border-line text-ink-2'
                    }`}
                  >
                    <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                      {showGuide ? 'visibility' : 'visibility_off'}
                    </span>
                  </button>
                  <button
                    type="button"
                    aria-label="Play character reading"
                    onClick={() => {
                      speakUtterance(selectedChar.speak, meta.langCode, voicePreset);
                      showToast(`Playing: ${selectedChar.speak}`);
                    }}
                    className="inline-flex items-center justify-center w-10 h-10 rounded-full bg-surface-2 text-on-surface-2 hover:bg-primary-soft cursor-pointer ios-press"
                  >
                    <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                      volume_up
                    </span>
                  </button>
                </div>
              </div>

              {/* Drawing Canvas with Toggleable Ghost Guide */}
              <div className="relative w-full aspect-square max-h-[260px] max-w-[260px] mx-auto bg-surface-2 border border-line rounded-3xl overflow-hidden flex items-center justify-center">
                {showGuide && (
                  <div className="absolute inset-0 pointer-events-none flex items-center justify-center">
                    <span
                      className="font-headline text-ink-2 opacity-20 select-none"
                      style={{
                        fontSize: selectedChar.ch.length > 1 ? '92px' : '160px',
                        lineHeight: 1,
                      }}
                    >
                      {selectedChar.ch}
                    </span>
                  </div>
                )}
                <div className="absolute inset-x-0 top-1/2 border-t border-dashed border-line pointer-events-none" />
                <div className="absolute inset-y-0 left-1/2 border-l border-dashed border-line pointer-events-none" />
                <canvas
                  ref={canvasRef}
                  data-testid="writing-canvas"
                  width={260}
                  height={260}
                  onMouseDown={startDraw}
                  onMouseMove={moveDraw}
                  onMouseUp={endDraw}
                  onMouseLeave={endDraw}
                  onTouchStart={startDraw}
                  onTouchMove={moveDraw}
                  onTouchEnd={endDraw}
                  className="relative z-10 w-full h-full touch-none cursor-crosshair"
                />
              </div>

              <div className="flex items-center justify-between gap-2 flex-wrap">
                <div className="flex items-center gap-1.5">
                  <button
                    type="button"
                    onClick={undoStroke}
                    disabled={strokeCount === 0}
                    className="inline-flex items-center gap-1 px-3 py-2 rounded-full bg-surface-2 text-on-surface-2 hover:bg-primary-soft disabled:opacity-40 font-label text-label-sm cursor-pointer ios-press"
                  >
                    <span className="material-symbols-outlined text-[16px]" aria-hidden="true">undo</span>
                    <span>Undo</span>
                  </button>
                  <button
                    type="button"
                    onClick={clearCanvas}
                    className="px-3.5 py-2 rounded-full bg-surface-2 text-on-surface-2 hover:bg-primary-soft font-label text-label-sm cursor-pointer ios-press"
                  >
                    Clear
                  </button>
                </div>
                <div className="flex items-center gap-1.5">
                  <button
                    type="button"
                    onClick={handleMarkPracticed}
                    className="px-3.5 py-2 rounded-full bg-secondary text-on-secondary hover:opacity-95 font-label text-label-sm cursor-pointer ios-press"
                  >
                    {isPracticed ? 'Practiced ✓' : 'Mark Practiced'}
                  </button>
                  <button
                    type="button"
                    onClick={() =>
                      saveCard(selectedChar.ch, selectedChar.readings, selectedChar.meaning)
                    }
                    className="px-3.5 py-2 rounded-full bg-primary text-on-primary hover:opacity-95 font-label text-label-sm cursor-pointer ios-press"
                  >
                    + Card
                  </button>
                </div>
              </div>
            </article>
          </section>
        ) : (
          <section aria-label="Track Vocabulary" className="flex flex-col gap-3">
            <div className="relative flex items-center">
              <span
                className="material-symbols-outlined text-ink-2 text-[20px] absolute left-4 pointer-events-none"
                aria-hidden="true"
              >
                search
              </span>
              <input
                type="search"
                value={vocabSearch}
                onChange={(e) => setVocabSearch(e.target.value)}
                placeholder="Filter vocabulary..."
                aria-label="Filter vocabulary"
                className="w-full bg-surface border border-line rounded-full pl-11 pr-4 py-2.5 font-body text-body-md text-ink placeholder:text-ink-2 focus:outline-none focus:border-primary"
              />
            </div>

            <ul className="flex flex-col gap-2">
              {filteredVocab.map((v) => (
                <li
                  key={v.raw}
                  className="bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3"
                >
                  <div className="flex flex-col gap-0.5 min-w-0">
                    <span className="font-title text-title-lg text-ink">{v.word}</span>
                    <span className="font-body text-body-sm text-ink-2">{v.sub}</span>
                  </div>
                  <div className="flex items-center gap-1.5 shrink-0">
                    <button
                      type="button"
                      aria-label={`Play ${v.raw}`}
                      onClick={() => {
                        speakUtterance(v.speak, meta.langCode, voicePreset);
                        showToast(`Playing: ${v.speak}`);
                      }}
                      className="w-9 h-9 rounded-full bg-surface-2 text-on-surface-2 hover:bg-primary-soft flex items-center justify-center cursor-pointer ios-press"
                    >
                      <span className="material-symbols-outlined text-[18px]" aria-hidden="true">volume_up</span>
                    </button>
                    <button
                      type="button"
                      aria-label={`Add ${v.raw} to flashcards`}
                      onClick={() => saveCard(v.raw, v.reading, v.meaning)}
                      className="w-9 h-9 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 flex items-center justify-center cursor-pointer ios-press"
                    >
                      <span className="material-symbols-outlined text-[18px]" aria-hidden="true">add</span>
                    </button>
                  </div>
                </li>
              ))}
            </ul>
          </section>
        )}
      </main>
    </div>
  );
}
