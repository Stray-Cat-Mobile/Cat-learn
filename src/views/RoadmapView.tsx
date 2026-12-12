import { useEffect, useState } from 'react';
import { MainAppBar } from '../components/AppBar';
import { IosSheet } from '../components/IosSheet';
import { useApp } from '../context/AppContext';
import type { TrackKey } from '../types';
import {
  getLevelIndex,
  getNextLevel,
  getTrackLevels,
  LEVEL_DESCRIPTIONS,
  normalizeTrackLevel,
} from '../utils/levelRoadmap';

const TRACK_KEYS: TrackKey[] = ['jlpt', 'toeic', 'hsk', 'topik'];

export function RoadmapView() {
  const {
    activeTrack,
    setActiveTrack,
    currentLevelByTrack,
    currentTrackLevel,
    setCurrentLevelForTrack,
    advanceTrackLevel,
    curriculum,
    grammarPoints,
    setFlashcardSourceMode,
    navigate,
    haptic,
    showToast,
  } = useApp();

  const meta = curriculum.trackMeta[activeTrack];
  const levels = getTrackLevels(activeTrack);
  const currentIdx = Math.max(0, getLevelIndex(activeTrack, currentTrackLevel));
  const nextLevel = getNextLevel(activeTrack, currentTrackLevel);

  const [expandedLevel, setExpandedLevel] = useState<string>(currentTrackLevel);
  const [advanceSheetOpen, setAdvanceSheetOpen] = useState(false);

  useEffect(() => {
    setExpandedLevel(currentTrackLevel);
  }, [activeTrack, currentTrackLevel]);

  const activeLevelDesc =
    LEVEL_DESCRIPTIONS[activeTrack]?.[currentTrackLevel] ||
    `Active proficiency milestone for ${meta.shortName}.`;

  const currentLevelGrammar = grammarPoints.filter(
    (g) =>
      g.track === activeTrack &&
      normalizeTrackLevel(activeTrack, g.level) === currentTrackLevel
  );
  const currentLevelMastered = currentLevelGrammar.filter((g) => g.status === 'mastered').length;

  const handleConfirmAdvance = () => {
    const promoted = advanceTrackLevel(activeTrack);
    setAdvanceSheetOpen(false);
    if (promoted) {
      haptic('success');
      setExpandedLevel(promoted);
      showToast(`Unlocked ${promoted}!`);
    }
  };

  return (
    <div className="flex flex-col">
      <MainAppBar title="Roadmap" />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
        {/* 1. All-Languages Overview Strip */}
        <section aria-label="All-Languages Roadmap Overview" className="flex flex-col gap-2.5">
          <div className="flex items-center justify-between gap-2">
            <h2 className="font-headline text-headline-sm text-ink">All Languages</h2>
            <span className="font-label text-label-sm text-ink-2">
              Tap a language to switch &amp; manage levels
            </span>
          </div>

          <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
            {TRACK_KEYS.map((trackKey) => {
              const tMeta = curriculum.trackMeta[trackKey];
              const tLevels = getTrackLevels(trackKey);
              const tCurrent = normalizeTrackLevel(trackKey, currentLevelByTrack[trackKey]);
              const tIdx = Math.max(0, getLevelIndex(trackKey, tCurrent));
              const unlockedCount = tIdx + 1;
              const tGrammar = grammarPoints.filter((g) => g.track === trackKey);
              const masteredCount = tGrammar.filter((g) => g.status === 'mastered').length;
              const masteryPct =
                tGrammar.length > 0 ? Math.round((masteredCount / tGrammar.length) * 100) : 0;
              const isActive = activeTrack === trackKey;

              return (
                <button
                  key={trackKey}
                  type="button"
                  onClick={() => {
                    if (!isActive) {
                      setActiveTrack(trackKey);
                      showToast(`Switched to ${tMeta.shortName} · ${tCurrent}`);
                    }
                  }}
                  aria-pressed={isActive}
                  className={`text-left rounded-3xl p-3.5 shadow-sm flex flex-col gap-2.5 transition-colors cursor-pointer ios-press ${
                    isActive
                      ? 'bg-primary-soft/50 border-2 border-primary'
                      : 'bg-surface border border-line hover:border-primary'
                  }`}
                >
                  <div className="flex items-center justify-between gap-2">
                    <div className="flex items-center gap-2 min-w-0">
                      <span
                        className="w-3 h-3 rounded-full shrink-0"
                        style={{ backgroundColor: tMeta.swatchColor }}
                        aria-hidden="true"
                      />
                      <span className="font-title text-title-md text-ink truncate">
                        {tMeta.shortName}
                      </span>
                    </div>
                    <span
                      className={`font-label text-label-sm px-2 py-0.5 rounded-full tabular-nums shrink-0 ${
                        isActive
                          ? 'bg-primary text-on-primary'
                          : 'bg-surface-2 text-on-surface-2'
                      }`}
                    >
                      {unlockedCount}/{tLevels.length} lvls
                    </span>
                  </div>

                  <div className="flex flex-col gap-0.5">
                    <span className="font-headline text-headline-sm text-ink truncate">
                      {tCurrent}
                    </span>
                    <span className="font-body text-body-sm text-ink-2 truncate">
                      {tMeta.nativeLabel.split('·')[1]?.trim() || tMeta.shortName}
                    </span>
                  </div>

                  <div className="flex flex-col gap-1">
                    <div className="flex items-center justify-between font-label text-label-sm text-ink-2 tabular-nums">
                      <span>Mastery</span>
                      <span>{masteryPct}%</span>
                    </div>
                    <div className="w-full h-1.5 bg-surface rounded-full overflow-hidden border border-line/70">
                      <div
                        className="h-full bg-primary rounded-full transition-all duration-300"
                        style={{ width: `${masteryPct}%` }}
                      />
                    </div>
                  </div>
                </button>
              );
            })}
          </div>
        </section>

        {/* 2. Current Active Level Control Card */}
        <section aria-label="Current Level Controls">
          <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-4">
            <div className="flex items-start justify-between gap-3 flex-wrap">
              <div className="flex flex-col gap-1 min-w-0 flex-1">
                <div className="flex items-center gap-2 flex-wrap">
                  <span className="font-label text-label-sm bg-primary text-on-primary px-2.5 py-0.5 rounded-full">
                    Current · {meta.shortName}
                  </span>
                  <span className="font-label text-label-sm text-ink-2 tabular-nums">
                    Level {currentIdx + 1} of {levels.length}
                  </span>
                </div>
                <h2 className="font-headline text-headline-md text-ink mt-0.5">
                  {currentTrackLevel}
                </h2>
                <p className="font-body text-body-sm text-ink-2 text-pretty">
                  {activeLevelDesc}
                </p>
              </div>

              {/* Set Level Selector */}
              <div className="flex flex-col gap-1 shrink-0 min-w-[160px]">
                <label
                  htmlFor="roadmap-set-level"
                  className="font-label text-label-sm text-ink-2"
                >
                  Set Level
                </label>
                <select
                  id="roadmap-set-level"
                  value={currentTrackLevel}
                  onChange={(e) => {
                    const chosen = e.target.value;
                    setCurrentLevelForTrack(activeTrack, chosen);
                    setExpandedLevel(chosen);
                    showToast(`${meta.shortName} level set to ${chosen}`);
                  }}
                  className="bg-surface-2 border border-line rounded-2xl px-3 py-2 font-label text-label-md text-ink focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary cursor-pointer"
                >
                  {levels.map((lvl) => (
                    <option key={lvl} value={lvl}>
                      {lvl}
                    </option>
                  ))}
                </select>
              </div>
            </div>

            <div className="bg-surface-2 border border-line rounded-2xl p-3 flex items-center justify-between gap-3 flex-wrap">
              <div className="flex items-center gap-2">
                <span className="material-symbols-outlined text-primary text-[20px]" aria-hidden="true">
                  menu_book
                </span>
                <span className="font-body text-body-sm text-ink">
                  <strong>{currentLevelGrammar.length}</strong> grammar points at {currentTrackLevel} ·{' '}
                  <strong>{currentLevelMastered}</strong> mastered
                </span>
              </div>
              <span className="font-label text-label-sm text-ink-2">
                Higher levels stay locked 🔒
              </span>
            </div>

            <div className="flex flex-wrap items-center gap-2">
              <button
                type="button"
                onClick={() => navigate('srs-session')}
                className="px-4 py-2.5 rounded-full bg-primary text-on-primary font-label text-label-md hover:opacity-95 inline-flex items-center gap-1.5 cursor-pointer ios-press"
              >
                <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                  play_arrow
                </span>
                <span>Start SRS</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  setFlashcardSourceMode('deck');
                  navigate('flashcards');
                }}
                className="px-4 py-2.5 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 font-label text-label-md inline-flex items-center gap-1.5 cursor-pointer ios-press"
              >
                <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                  style
                </span>
                <span>Flashcards</span>
              </button>

              {nextLevel ? (
                <button
                  type="button"
                  onClick={() => setAdvanceSheetOpen(true)}
                  className="ml-auto px-4 py-2.5 rounded-full bg-secondary text-on-secondary hover:opacity-95 font-label text-label-md inline-flex items-center gap-1.5 cursor-pointer ios-press"
                >
                  <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                    upgrade
                  </span>
                  <span>Advance to {nextLevel}</span>
                </button>
              ) : (
                <span className="ml-auto px-3.5 py-2 rounded-full bg-success text-on-success font-label text-label-sm inline-flex items-center gap-1">
                  <span className="material-symbols-outlined text-[16px]" aria-hidden="true">
                    workspace_premium
                  </span>
                  <span>Top Level Unlocked</span>
                </span>
              )}
            </div>
          </article>
        </section>

        {/* 3. Interactive Vertical Level Timeline */}
        <section aria-label={`${meta.shortName} Level Timeline`} className="flex flex-col gap-3">
          <div className="flex items-center justify-between gap-2">
            <h2 className="font-headline text-headline-sm text-ink">
              {meta.shortName} Progression Timeline
            </h2>
            <span className="font-label text-label-sm text-ink-2">
              {levels[0]} → {levels[levels.length - 1]}
            </span>
          </div>

          <ol className="flex flex-col gap-3">
            {levels.map((level, idx) => {
              const isCompleted = idx < currentIdx;
              const isCurrent = idx === currentIdx;
              const isLocked = idx > currentIdx;
              const isExpanded = expandedLevel === level;

              const levelGrammar = grammarPoints.filter(
                (g) =>
                  g.track === activeTrack &&
                  normalizeTrackLevel(activeTrack, g.level) === level
              );
              const levelMastered = levelGrammar.filter((g) => g.status === 'mastered').length;
              const levelFlashcardsCount = (curriculum.flashcardsByTrack[activeTrack] || []).filter(
                (fc) => normalizeTrackLevel(activeTrack, fc.level) === level
              ).length;
              const levelSrsCount = (curriculum.srsItemsByTrack[activeTrack] || []).filter(
                (srs) => {
                  const gp = grammarPoints.find((g) => g.id === srs.grammarId);
                  return normalizeTrackLevel(activeTrack, srs.level ?? gp?.level) === level;
                }
              ).length;

              return (
                <li key={level} className="relative flex gap-3">
                  {/* Vertical Timeline Node & Connector */}
                  <div className="flex flex-col items-center pt-4 shrink-0">
                    <div
                      className={`w-8 h-8 rounded-full flex items-center justify-center font-label text-label-sm shrink-0 ${
                        isCompleted
                          ? 'bg-success text-on-success'
                          : isCurrent
                            ? 'bg-primary text-on-primary shadow-sm'
                            : 'bg-surface-2 text-ink-2 border border-line'
                      }`}
                      aria-hidden="true"
                    >
                      {isCompleted ? (
                        <span className="material-symbols-outlined text-[18px]">check</span>
                      ) : isLocked ? (
                        <span className="material-symbols-outlined text-[16px]">lock</span>
                      ) : (
                        <span>{idx + 1}</span>
                      )}
                    </div>
                    {idx < levels.length - 1 && (
                      <div
                        className={`w-0.5 flex-1 mt-1.5 rounded-full ${
                          isCompleted ? 'bg-success/60' : 'bg-line'
                        }`}
                        aria-hidden="true"
                      />
                    )}
                  </div>

                  {/* Level Card */}
                  <div
                    className={`flex-1 min-w-0 rounded-3xl border shadow-sm overflow-hidden transition-colors ${
                      isCurrent
                        ? 'bg-surface border-2 border-primary'
                        : isLocked
                          ? 'bg-surface/70 border-line opacity-85'
                          : 'bg-surface border-line'
                    }`}
                  >
                    <button
                      type="button"
                      aria-expanded={isExpanded}
                      onClick={() => {
                        haptic('light');
                        setExpandedLevel((prev) => (prev === level ? '' : level));
                      }}
                      className="w-full p-4 text-left flex items-start justify-between gap-3 hover:bg-surface-2/40 transition-colors cursor-pointer"
                    >
                      <div className="flex flex-col gap-1 min-w-0">
                        <div className="flex items-center gap-2 flex-wrap">
                          <span className="font-headline text-headline-sm text-ink">{level}</span>
                          {isCompleted && (
                            <span className="font-label text-label-sm bg-success text-on-success px-2.5 py-0.5 rounded-full">
                              ✓ Completed
                            </span>
                          )}
                          {isCurrent && (
                            <span className="font-label text-label-sm bg-primary text-on-primary px-2.5 py-0.5 rounded-full">
                              Current
                            </span>
                          )}
                          {isLocked && (
                            <span className="font-label text-label-sm bg-surface-2 text-ink-2 px-2.5 py-0.5 rounded-full inline-flex items-center gap-1">
                              <span className="material-symbols-outlined text-[13px]" aria-hidden="true">
                                lock
                              </span>
                              <span>Locked</span>
                            </span>
                          )}
                        </div>
                        <p className="font-body text-body-sm text-ink-2 text-pretty">
                          {LEVEL_DESCRIPTIONS[activeTrack]?.[level] || ''}
                        </p>
                        <div className="flex items-center gap-2 flex-wrap pt-0.5 font-label text-label-sm text-ink-2 tabular-nums">
                          <span>
                            {levelMastered}/{levelGrammar.length} grammar mastered
                          </span>
                          <span>·</span>
                          <span>{levelFlashcardsCount} flashcards</span>
                          <span>·</span>
                          <span>{levelSrsCount} SRS</span>
                        </div>
                      </div>

                      <span
                        className="material-symbols-outlined text-ink-2 text-[22px] shrink-0 mt-0.5"
                        aria-hidden="true"
                      >
                        {isExpanded ? 'expand_less' : 'expand_more'}
                      </span>
                    </button>

                    {isExpanded && (
                      <div className="px-4 pb-4 pt-2 border-t border-line/70 flex flex-col gap-2">
                        {isLocked && (
                          <div className="bg-surface-2 border border-line rounded-2xl px-3 py-2.5 flex items-center justify-between gap-2 flex-wrap">
                            <span className="font-body text-body-sm text-ink-2 flex items-center gap-1.5">
                              <span className="material-symbols-outlined text-[16px]" aria-hidden="true">
                                lock
                              </span>
                              <span>
                                Complete or advance to <strong>{level}</strong> to unlock these lessons.
                              </span>
                            </span>
                          </div>
                        )}

                        {levelGrammar.length > 0 ? (
                          <ul className="flex flex-col gap-2">
                            {levelGrammar.map((gp) =>
                              isLocked ? (
                                <li
                                  key={gp.id}
                                  aria-disabled="true"
                                  className="bg-surface-2/70 border border-line rounded-2xl p-3 flex items-center justify-between gap-3 opacity-75 select-none cursor-not-allowed"
                                >
                                  <div className="flex items-center gap-2.5 min-w-0">
                                    <span
                                      className="material-symbols-outlined text-ink-2 text-[18px] shrink-0"
                                      aria-hidden="true"
                                    >
                                      lock
                                    </span>
                                    <div className="flex flex-col min-w-0">
                                      <span className="font-title text-title-md text-ink truncate">
                                        {gp.title}
                                      </span>
                                      <span className="font-body text-body-sm text-ink-2 truncate">
                                        {gp.meaningShort}
                                      </span>
                                    </div>
                                  </div>
                                  <span className="font-label text-label-sm bg-surface text-ink-2 px-2.5 py-0.5 rounded-full shrink-0">
                                    🔒 {level}
                                  </span>
                                </li>
                              ) : (
                                <li key={gp.id}>
                                  <button
                                    type="button"
                                    onClick={() => {
                                      haptic('selection');
                                      navigate('grammar-point', gp.id);
                                    }}
                                    className="w-full text-left bg-surface-2/60 hover:bg-primary-soft/50 border border-line hover:border-primary rounded-2xl p-3 flex items-center justify-between gap-3 transition-colors cursor-pointer ios-press"
                                  >
                                    <div className="flex flex-col min-w-0">
                                      <span className="font-title text-title-md text-ink truncate">
                                        {gp.title}
                                      </span>
                                      <span className="font-body text-body-sm text-ink-2 truncate">
                                        {gp.meaningShort}
                                      </span>
                                    </div>
                                    <div className="flex items-center gap-1.5 shrink-0">
                                      <span
                                        className={`font-label text-label-sm px-2.5 py-0.5 rounded-full tabular-nums ${
                                          gp.status === 'mastered'
                                            ? 'bg-success text-on-success'
                                            : 'bg-primary-soft text-on-primary-soft'
                                        }`}
                                      >
                                        {gp.status === 'mastered' ? 'Mastered' : `${gp.score}%`}
                                      </span>
                                      <span
                                        className="material-symbols-outlined text-ink-2 text-[18px]"
                                        aria-hidden="true"
                                      >
                                        chevron_right
                                      </span>
                                    </div>
                                  </button>
                                </li>
                              )
                            )}
                          </ul>
                        ) : (
                          <p className="font-body text-body-sm text-ink-2 py-2">
                            No grammar lessons listed for this level yet.
                          </p>
                        )}
                      </div>
                    )}
                  </div>
                </li>
              );
            })}
          </ol>
        </section>
      </main>

      {/* Advance Level Confirmation Sheet */}
      <IosSheet
        open={advanceSheetOpen}
        onClose={() => setAdvanceSheetOpen(false)}
        title={`Advance to ${nextLevel || 'Next Level'}?`}
        subtitle={`${meta.shortName} · Current level: ${currentTrackLevel}`}
      >
        <div className="flex flex-col gap-3">
          <p className="font-body text-body-md text-ink-2 text-pretty">
            You have mastered <strong>{currentLevelMastered}</strong> of{' '}
            <strong>{currentLevelGrammar.length}</strong> grammar points in{' '}
            <strong>{currentTrackLevel}</strong>. Advancing unlocks{' '}
            <strong>{nextLevel}</strong> grammar, flashcards, SRS prompts, quizzes, and reading
            across the app.
          </p>
          <button
            type="button"
            onClick={handleConfirmAdvance}
            className="w-full py-3 rounded-full bg-primary text-on-primary font-label text-label-lg cursor-pointer ios-press"
          >
            Unlock {nextLevel}
          </button>
          <button
            type="button"
            onClick={() => setAdvanceSheetOpen(false)}
            className="w-full py-3 rounded-full bg-surface-2 text-ink font-label text-label-lg cursor-pointer ios-press"
          >
            Stay at {currentTrackLevel}
          </button>
        </div>
      </IosSheet>
    </div>
  );
}
