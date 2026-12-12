import React, { useEffect, useMemo, useState } from 'react';
import { motion } from 'motion/react';
import { IosSheet } from '../components/IosSheet';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp, type FlashcardSourceMode } from '../context/AppContext';
import type { FlashcardItem } from '../types';
import { getIntervalLabels, type SrsRating } from '../utils/srsEngine';
import { speakUtterance } from '../utils/speech';

export function FlashcardsView() {
  const {
    activeTrack,
    currentTrackLevel,
    isGrammarUnlocked,
    isItemLevelUnlocked,
    curriculum,
    grammarPoints,
    savedGrammarIds,
    customFlashcards,
    addCustomFlashcard,
    deleteCustomFlashcard,
    flashcardSourceMode,
    setFlashcardSourceMode,
    srsMultiplier,
    goBack,
    navigate,
    voicePreset,
    addXp,
    addStudyHistory,
    haptic,
    showToast,
  } = useApp();

  const meta = curriculum.trackMeta[activeTrack];
  const intervals = getIntervalLabels(4, srsMultiplier);

  const unlockedSavedIds = useMemo(
    () =>
      grammarPoints
        .filter((g) => savedGrammarIds.includes(g.id) && isGrammarUnlocked(g))
        .map((g) => g.id),
    [grammarPoints, isGrammarUnlocked, savedGrammarIds]
  );

  const cards = useMemo<FlashcardItem[]>(() => {
    const customForTrack = customFlashcards.filter((c) => c.track === activeTrack);
    if (flashcardSourceMode === 'custom') {
      return customForTrack;
    }
    if (flashcardSourceMode === 'saved') {
      return grammarPoints
        .filter((g) => savedGrammarIds.includes(g.id) && isGrammarUnlocked(g))
        .map((g) => ({
          id: `saved-${g.id}`,
          track: g.track,
          lang: curriculum.trackMeta[g.track].langCode,
          level: g.level,
          stage: `${g.level} · Saved`,
          pattern: g.title,
          pos: g.pos,
          meaning: g.nuance,
          nuance: g.usage,
          jp: g.examples[0] || g.title,
          en: g.meaningShort,
        }));
    }
    const unlockedDeck = (curriculum.flashcardsByTrack[activeTrack] || []).filter((c) =>
      isItemLevelUnlocked(activeTrack, c.level)
    );
    return [...customForTrack, ...unlockedDeck];
  }, [
    activeTrack,
    curriculum.flashcardsByTrack,
    curriculum.trackMeta,
    customFlashcards,
    flashcardSourceMode,
    grammarPoints,
    isGrammarUnlocked,
    isItemLevelUnlocked,
    savedGrammarIds,
  ]);

  const [idx, setIdx] = useState(0);
  const [flipped, setFlipped] = useState(false);
  const [newSheetOpen, setNewSheetOpen] = useState(false);

  // New card form state
  const [pattern, setPattern] = useState('');
  const [pos, setPos] = useState('');
  const [meaning, setMeaning] = useState('');
  const [example, setExample] = useState('');
  const [formError, setFormError] = useState('');

  useEffect(() => {
    setIdx(0);
    setFlipped(false);
  }, [activeTrack, currentTrackLevel, flashcardSourceMode, cards.length]);

  const isEmpty = cards.length === 0;
  const isComplete = !isEmpty && idx >= cards.length;
  const currentCard = cards[idx] || cards[0];
  const progressPct = isEmpty
    ? 0
    : isComplete
      ? 100
      : Math.round(((idx + 1) / Math.max(1, cards.length)) * 100);

  const handleRate = (rating: SrsRating) => {
    if (isEmpty || isComplete) return;
    haptic(rating === 'Again' ? 'warning' : 'success');
    addXp(10);
    const nextIdx = idx + 1;
    if (nextIdx >= cards.length) {
      addStudyHistory({
        track: activeTrack,
        title: `${currentTrackLevel} Flashcard Deck`,
        subtitle: `Reviewed ${cards.length} cards`,
        xp: cards.length * 10,
        kind: 'flashcard',
      });
      showToast('Flashcard deck complete!');
    }
    setIdx(nextIdx);
    setFlipped(false);
  };

  const handleCreateCard = (e: React.FormEvent) => {
    e.preventDefault();
    if (!pattern.trim() || !meaning.trim()) {
      setFormError('Please enter both a pattern/word and its meaning.');
      return;
    }
    addCustomFlashcard({
      track: activeTrack,
      lang: meta.langCode,
      level: currentTrackLevel,
      stage: `${currentTrackLevel} · Custom`,
      pattern: pattern.trim(),
      pos: pos.trim() || 'Custom Card',
      meaning: meaning.trim(),
      nuance: 'Created by you',
      jp: example.trim() || pattern.trim(),
      en: meaning.trim(),
    });
    setPattern('');
    setPos('');
    setMeaning('');
    setExample('');
    setFormError('');
    setNewSheetOpen(false);
    setIdx(0);
    setFlipped(false);
    showToast('Custom flashcard added!');
  };

  return (
    <div className="flex flex-col min-h-[100dvh]">
      {/* Focused iOS Task Header */}
      <header className="sticky top-0 z-20 ios-glass-header ios-safe-top px-4 md:px-6 pb-3 border-b border-line/50 flex items-center justify-between gap-2.5">
        <button
          type="button"
          onClick={goBack}
          aria-label="Exit flashcard study"
          className="inline-flex items-center justify-center w-10 h-10 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft transition-colors shrink-0 cursor-pointer ios-press"
        >
          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">close</span>
        </button>

        <div className="flex-1 flex flex-col gap-1 max-w-md min-w-0">
          <div className="flex items-center justify-between gap-2">
            <span className="font-label text-label-sm text-ink-2 truncate">{currentTrackLevel} Flashcards</span>
            <span className="font-label text-label-md text-ink tabular-nums shrink-0">
              {isEmpty ? '0 / 0' : isComplete ? `${cards.length} / ${cards.length}` : `${idx + 1} / ${cards.length}`}
            </span>
          </div>
          <div className="w-full h-2.5 bg-surface-2 rounded-full overflow-hidden border border-line">
            <div
              className="h-full bg-primary rounded-full transition-all duration-200"
              style={{ width: `${progressPct}%` }}
            />
          </div>
        </div>

        <div className="flex items-center gap-1.5 shrink-0">
          <button
            type="button"
            onClick={() => setNewSheetOpen(true)}
            aria-label="Create custom flashcard"
            className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-primary text-on-primary hover:opacity-95 transition-opacity cursor-pointer ios-press"
          >
            <span className="material-symbols-outlined text-[16px]" aria-hidden="true">add</span>
            <span className="font-label text-label-sm">New</span>
          </button>
          <button
            type="button"
            onClick={() => navigate('srs-session')}
            aria-label="Switch to typed SRS"
            className="inline-flex items-center justify-center w-9 h-9 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft transition-colors cursor-pointer ios-press"
          >
            <span className="material-symbols-outlined text-[18px]" aria-hidden="true">keyboard</span>
          </button>
        </div>
      </header>

      <div className="px-4 md:px-6 pt-3 pb-2 max-w-2xl w-full mx-auto flex flex-col gap-2.5">
        <TrackSwitcher ariaLabel="Flashcard language track" />

        {/* iOS Segmented Deck Source Control */}
        <div
          role="tablist"
          aria-label="Flashcard deck source"
          className="grid grid-cols-3 bg-surface-2 p-1 rounded-full border border-line gap-1"
        >
          {(
            [
              { id: 'deck', label: 'Track Deck' },
              { id: 'saved', label: `Saved (${unlockedSavedIds.length})` },
              {
                id: 'custom',
                label: `Custom (${customFlashcards.filter((c) => c.track === activeTrack).length})`,
              },
            ] as Array<{ id: FlashcardSourceMode; label: string }>
          ).map((seg) => {
            const active = flashcardSourceMode === seg.id;
            return (
              <button
                key={seg.id}
                type="button"
                role="tab"
                aria-selected={active}
                onClick={() => setFlashcardSourceMode(seg.id)}
                className={`py-1.5 px-2 rounded-full font-label text-label-sm transition-colors cursor-pointer whitespace-nowrap ${
                  active ? 'bg-surface text-ink shadow-xs' : 'text-ink-2 hover:text-ink'
                }`}
              >
                {seg.label}
              </button>
            );
          })}
        </div>
      </div>

      <main className="px-4 md:px-6 pb-6 ios-safe-bottom flex-1 flex flex-col justify-between gap-4 max-w-2xl w-full mx-auto">
        {/* Interactive Swipeable Flashcard */}
        <section aria-label="Flashcard" className="flex-1 flex flex-col justify-center gap-2">
          {isEmpty ? (
            <article className="bg-surface border border-line rounded-3xl p-6 shadow-sm flex flex-col items-center text-center gap-3">
              <div className="w-14 h-14 rounded-full bg-surface-2 text-ink-2 flex items-center justify-center">
                <span className="material-symbols-outlined text-[28px]" aria-hidden="true">style</span>
              </div>
              <h2 className="font-headline text-headline-sm text-ink">No Cards Here Yet</h2>
              <p className="font-body text-body-md text-ink-2 text-pretty">
                {flashcardSourceMode === 'custom'
                  ? 'Tap New above to create your own flashcard, or save words from Daily News and Kanji.'
                  : 'Bookmark grammar points to cram them here.'}
              </p>
              <button
                type="button"
                onClick={() => setNewSheetOpen(true)}
                className="px-5 py-2.5 rounded-full bg-primary text-on-primary font-label text-label-md cursor-pointer ios-press"
              >
                Create Flashcard
              </button>
            </article>
          ) : !isComplete ? (
            <motion.div
              key={`${currentCard.id}-${flipped ? 'back' : 'front'}`}
              drag="x"
              dragConstraints={{ left: 0, right: 0 }}
              dragElastic={0.22}
              onDragEnd={(_e, info) => {
                if (info.offset.x > 95) {
                  handleRate('Good');
                } else if (info.offset.x < -95) {
                  handleRate('Again');
                }
              }}
              initial={{ opacity: 0.7, scale: 0.97, rotateY: flipped ? -8 : 8 }}
              animate={{ opacity: 1, scale: 1, rotateY: 0 }}
              transition={{ type: 'spring', stiffness: 420, damping: 30 }}
              className="bg-surface border border-line rounded-3xl p-5 shadow-sm min-h-[320px] flex flex-col justify-between gap-4 hover:border-primary select-none"
            >
              <div className="flex items-center justify-between gap-2">
                <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full">
                  {currentCard.stage}
                </span>
                <div className="flex items-center gap-1.5">
                  {currentCard.isCustom && (
                    <button
                      type="button"
                      aria-label={`Delete custom card ${currentCard.pattern}`}
                      onClick={() => {
                        deleteCustomFlashcard(currentCard.id);
                        showToast('Deleted custom card');
                      }}
                      className="inline-flex items-center justify-center w-9 h-9 rounded-full bg-surface-2 text-danger hover:bg-danger/10 transition-colors cursor-pointer ios-press"
                    >
                      <span className="material-symbols-outlined text-[18px]" aria-hidden="true">delete</span>
                    </button>
                  )}
                  <button
                    type="button"
                    aria-label="Play audio"
                    onClick={() => {
                      const text = flipped ? currentCard.jp : currentCard.pattern;
                      speakUtterance(text, currentCard.lang, voicePreset);
                      showToast(`Playing ${currentCard.lang} audio…`);
                    }}
                    className="inline-flex items-center justify-center w-9 h-9 rounded-full bg-surface-2 text-on-surface-2 hover:bg-primary-soft transition-colors cursor-pointer ios-press"
                  >
                    <span className="material-symbols-outlined text-[20px]" aria-hidden="true">volume_up</span>
                  </button>
                </div>
              </div>

              <button
                type="button"
                aria-label="Flip flashcard"
                onClick={() => {
                  haptic('light');
                  setFlipped((f) => !f);
                }}
                className="flex-1 flex flex-col justify-center w-full text-left cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-primary rounded-2xl"
              >
                {!flipped ? (
                  <div className="flex flex-col items-center text-center gap-3 py-5 w-full">
                    <span className="font-label text-label-sm text-primary uppercase tracking-wider">
                      Grammar Pattern
                    </span>
                    <h2 className="font-display text-display-lg-mobile text-ink text-balance">
                      {currentCard.pattern}
                    </h2>
                    <p className="font-body text-body-md text-ink-2">{currentCard.pos}</p>
                  </div>
                ) : (
                  <div className="flex flex-col gap-3 w-full">
                    <div className="flex flex-col gap-1">
                      <span className="font-label text-label-sm text-primary uppercase tracking-wider">
                        Meaning
                      </span>
                      <h2 className="font-headline text-headline-md text-ink text-balance">
                        {currentCard.meaning}
                      </h2>
                      <p className="font-body text-body-sm text-ink-2 text-pretty">
                        {currentCard.nuance}
                      </p>
                    </div>

                    <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1">
                      <span className="font-label text-label-sm text-ink">Example</span>
                      <p className="font-body text-body-md text-ink">{currentCard.jp}</p>
                      <p className="font-body text-body-sm text-ink-2">{currentCard.en}</p>
                    </div>
                  </div>
                )}
              </button>

              <div className="flex items-center justify-between gap-2 pt-2 border-t border-line text-ink-2">
                <span className="font-label text-label-sm">← Swipe Again</span>
                <span className="inline-flex items-center gap-1 font-label text-label-sm">
                  <span className="material-symbols-outlined text-[16px]" aria-hidden="true">flip</span>
                  {flipped ? 'Tap front' : 'Tap to flip'}
                </span>
                <span className="font-label text-label-sm">Swipe Good →</span>
              </div>
            </motion.div>
          ) : (
            <article className="bg-surface border border-line rounded-3xl p-6 shadow-sm flex flex-col items-center text-center gap-3">
              <div className="w-14 h-14 rounded-full bg-secondary text-on-secondary flex items-center justify-center">
                <span className="material-symbols-outlined text-[28px]" aria-hidden="true">celebration</span>
              </div>
              <h2 className="font-headline text-headline-md text-ink">Deck Complete!</h2>
              <p className="font-body text-body-md text-ink-2 text-pretty">
                You reviewed all {cards.length} {currentTrackLevel} flashcards in this session.
              </p>
              <button
                type="button"
                onClick={() => {
                  setIdx(0);
                  setFlipped(false);
                }}
                className="w-full py-3 px-5 rounded-full bg-primary text-on-primary font-label text-label-lg hover:opacity-95 cursor-pointer ios-press"
              >
                Study Again
              </button>
            </article>
          )}
        </section>

        {/* Bottom Controls */}
        <section aria-label="Flashcard controls" className="flex flex-col gap-2.5">
          <button
            type="button"
            disabled={isEmpty || isComplete}
            onClick={() => {
              haptic('light');
              setFlipped((f) => !f);
            }}
            className="w-full py-3 px-5 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 font-label text-label-lg transition-colors disabled:opacity-50 cursor-pointer ios-press"
          >
            {flipped ? 'Show Front' : 'Flip Card'}
          </button>

          <div className="grid grid-cols-4 gap-2">
            {(
              [
                { r: 'Again', cls: 'bg-surface border border-line hover:border-danger', txt: 'text-danger', sub: 'text-ink-2' },
                { r: 'Hard', cls: 'bg-surface border border-line hover:border-warning', txt: 'text-ink', sub: 'text-ink-2' },
                { r: 'Good', cls: 'bg-primary text-on-primary shadow-sm hover:opacity-95', txt: '', sub: '' },
                { r: 'Easy', cls: 'bg-surface border border-line hover:border-success', txt: 'text-success', sub: 'text-ink-2' },
              ] as Array<{ r: SrsRating; cls: string; txt: string; sub: string }>
            ).map((btn) => (
              <button
                key={btn.r}
                type="button"
                disabled={isEmpty || isComplete}
                onClick={() => handleRate(btn.r)}
                className={`rounded-2xl py-3 px-1 flex flex-col items-center gap-0.5 transition-colors disabled:opacity-50 cursor-pointer ios-press ${btn.cls}`}
              >
                <span className={`font-label text-label-md ${btn.txt}`}>{btn.r}</span>
                <span className={`font-label text-label-sm tabular-nums ${btn.sub}`}>
                  {intervals[btn.r]}
                </span>
              </button>
            ))}
          </div>
        </section>
      </main>

      {/* New Custom Flashcard iOS Sheet */}
      <IosSheet
        open={newSheetOpen}
        onClose={() => {
          setNewSheetOpen(false);
          setFormError('');
        }}
        title="New Flashcard"
        subtitle={`Added to ${currentTrackLevel} deck`}
      >
        <form onSubmit={handleCreateCard} className="flex flex-col gap-3">
          {formError && (
            <p className="bg-danger/10 border border-danger/30 text-danger rounded-2xl px-3 py-2 font-body text-body-sm">
              {formError}
            </p>
          )}
          <div className="flex flex-col gap-1">
            <label htmlFor="fc-pattern" className="font-label text-label-sm text-ink-2">
              Pattern or Word *
            </label>
            <input
              id="fc-pattern"
              type="text"
              value={pattern}
              onChange={(e) => {
                setPattern(e.target.value);
                if (formError) setFormError('');
              }}
              placeholder="e.g. ～にちがいない"
              className="bg-surface-2 border border-line rounded-2xl px-3.5 py-2.5 font-body text-body-md text-ink focus:outline-none focus:border-primary"
            />
          </div>
          <div className="flex flex-col gap-1">
            <label htmlFor="fc-pos" className="font-label text-label-sm text-ink-2">
              Grammar Rule / Reading
            </label>
            <input
              id="fc-pos"
              type="text"
              value={pos}
              onChange={(e) => setPos(e.target.value)}
              placeholder="e.g. Plain Form + にちがいない"
              className="bg-surface-2 border border-line rounded-2xl px-3.5 py-2.5 font-body text-body-md text-ink focus:outline-none focus:border-primary"
            />
          </div>
          <div className="flex flex-col gap-1">
            <label htmlFor="fc-meaning" className="font-label text-label-sm text-ink-2">
              Meaning *
            </label>
            <input
              id="fc-meaning"
              type="text"
              value={meaning}
              onChange={(e) => {
                setMeaning(e.target.value);
                if (formError) setFormError('');
              }}
              placeholder="e.g. Must be / No doubt that..."
              className="bg-surface-2 border border-line rounded-2xl px-3.5 py-2.5 font-body text-body-md text-ink focus:outline-none focus:border-primary"
            />
          </div>
          <div className="flex flex-col gap-1">
            <label htmlFor="fc-example" className="font-label text-label-sm text-ink-2">
              Example Sentence
            </label>
            <input
              id="fc-example"
              type="text"
              value={example}
              onChange={(e) => setExample(e.target.value)}
              placeholder="Optional example sentence"
              className="bg-surface-2 border border-line rounded-2xl px-3.5 py-2.5 font-body text-body-md text-ink focus:outline-none focus:border-primary"
            />
          </div>
          <button
            type="submit"
            className="mt-2 w-full py-3 rounded-full bg-primary text-on-primary font-label text-label-lg cursor-pointer ios-press"
          >
            Save Flashcard
          </button>
        </form>
      </IosSheet>
    </div>
  );
}
