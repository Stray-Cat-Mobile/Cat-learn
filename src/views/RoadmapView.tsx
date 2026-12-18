import { useEffect, useMemo, useState } from 'react';
import { motion } from 'motion/react';
import { MainAppBar } from '../components/AppBar';
import { GamificationHud } from '../components/GamificationHud';
import { IosSheet } from '../components/IosSheet';
import { useApp } from '../context/AppContext';
import type { LessonStage, TrackKey } from '../types';
import {
  buildAllStagesForTrack,
  findNextPlayableStage,
  isStageUnlocked,
} from '../utils/gamificationEngine';
import {
  getLevelIndex,
  getNextLevel,
  getTrackLevels,
  LEVEL_DESCRIPTIONS,
  normalizeTrackLevel,
} from '../utils/levelRoadmap';

const TRACK_KEYS: TrackKey[] = ['jlpt', 'toeic', 'hsk', 'topik'];
const WINDING_OFFSETS = [0, -58, 0, 58];

function getStageOffsetX(stage: LessonStage, idx: number): number {
  if (stage.isBoss) return 0;
  return WINDING_OFFSETS[idx % WINDING_OFFSETS.length];
}

export function RoadmapView() {
  const {
    activeTrack,
    setActiveTrack,
    currentLevelByTrack,
    currentTrackLevel,
    setCurrentLevelForTrack,
    advanceTrackLevel,
    completedStages,
    startStagePractice,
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

  const levelStageGroups = useMemo(
    () => buildAllStagesForTrack(activeTrack, grammarPoints),
    [activeTrack, grammarPoints]
  );

  const [expandedLevel, setExpandedLevel] = useState<string>(currentTrackLevel);
  const [advanceSheetOpen, setAdvanceSheetOpen] = useState(false);

  useEffect(() => {
    setExpandedLevel(currentTrackLevel);
  }, [activeTrack, currentTrackLevel]);

  const activeLevelDesc =
    LEVEL_DESCRIPTIONS[activeTrack]?.[currentTrackLevel] ||
    `Active proficiency milestone for ${meta.shortName}.`;

  const currentLevelGroup = levelStageGroups.find((g) => g.level === currentTrackLevel);
  const currentLevelStages = currentLevelGroup?.stages ?? [];
  const currentLevelClearedCount = currentLevelStages.filter(
    (s) => (completedStages[s.id]?.stars ?? 0) >= 1
  ).length;
  const currentLevelNextStage = findNextPlayableStage(
    currentLevelStages,
    completedStages,
    currentTrackLevel
  );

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
        {/* Gamification HUD: Streak, Daily XP, Rank */}
        <GamificationHud />

        {/* 1. All-Languages Overview Strip */}
        <section aria-label="All-Languages Roadmap Overview" className="flex flex-col gap-2.5">
          <div className="flex items-center justify-between gap-2">
            <h2 className="font-headline text-headline-sm text-ink">All Languages</h2>
            <span className="font-label text-label-sm text-ink-2">
              Tap a language to switch &amp; play stages
            </span>
          </div>

          <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
            {TRACK_KEYS.map((trackKey) => {
              const tMeta = curriculum.trackMeta[trackKey];
              const tLevels = getTrackLevels(trackKey);
              const tCurrent = normalizeTrackLevel(trackKey, currentLevelByTrack[trackKey]);
              const tIdx = Math.max(0, getLevelIndex(trackKey, tCurrent));
              const unlockedCount = tIdx + 1;
              const tGroups = buildAllStagesForTrack(trackKey, grammarPoints);
              const tTotalStages = tGroups.reduce((sum, g) => sum + g.stages.length, 0);
              const tClearedStages = tGroups.reduce(
                (sum, g) =>
                  sum + g.stages.filter((s) => (completedStages[s.id]?.stars ?? 0) >= 1).length,
                0
              );
              const stagePct =
                tTotalStages > 0 ? Math.round((tClearedStages / tTotalStages) * 100) : 0;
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
                      <span>Stages</span>
                      <span>
                        {tClearedStages}/{tTotalStages} ({stagePct}%)
                      </span>
                    </div>
                    <div className="w-full h-1.5 bg-surface rounded-full overflow-hidden border border-line/70">
                      <div
                        className="h-full bg-primary rounded-full transition-all duration-300"
                        style={{ width: `${stagePct}%` }}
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
                  flag
                </span>
                <span className="font-body text-body-sm text-ink">
                  <strong>{currentLevelClearedCount}/{currentLevelStages.length}</strong> stages cleared at {currentTrackLevel} ·{' '}
                  <strong>{currentLevelMastered}</strong> grammar mastered
                </span>
              </div>
              <span className="font-label text-label-sm text-ink-2">
                Beat Boss 🏆 to unlock next level
              </span>
            </div>

            <div className="flex flex-wrap items-center gap-2">
              {currentLevelNextStage && (
                <button
                  type="button"
                  onClick={() => startStagePractice(currentLevelNextStage.id)}
                  className="px-4 py-2.5 rounded-2xl bg-primary text-on-primary border-b-4 border-inverse font-label text-label-md hover:opacity-95 inline-flex items-center gap-1.5 cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all shadow-sm"
                >
                  <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                    {currentLevelNextStage.isBoss ? 'emoji_events' : 'play_arrow'}
                  </span>
                  <span>
                    {currentLevelNextStage.isBoss
                      ? 'Play Boss Challenge'
                      : `Play Stage ${currentLevelNextStage.order}`}
                  </span>
                </button>
              )}
              <button
                type="button"
                onClick={() => navigate('srs-session')}
                className="px-4 py-2.5 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 font-label text-label-md inline-flex items-center gap-1.5 cursor-pointer ios-press"
              >
                <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                  keyboard
                </span>
                <span>SRS Review</span>
              </button>
              <button
                type="button"
                onClick={() => {
                  setFlashcardSourceMode('deck');
                  navigate('flashcards');
                }}
                className="px-4 py-2.5 rounded-full bg-surface-2 text-ink hover:bg-primary-soft font-label text-label-md inline-flex items-center gap-1.5 cursor-pointer ios-press"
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
                  <span>Unlock {nextLevel}</span>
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

        {/* 3. Duolingo-Style Winding Stage-by-Stage Path per Level */}
        <section aria-label={`${meta.shortName} Stage Path`} className="flex flex-col gap-3">
          <div className="flex items-center justify-between gap-2">
            <h2 className="font-headline text-headline-sm text-ink">
              {meta.shortName} Learning Path
            </h2>
            <span className="font-label text-label-sm text-ink-2">
              {levels[0]} → {levels[levels.length - 1]}
            </span>
          </div>

          <ol className="flex flex-col gap-4">
            {levelStageGroups.map((group, idx) => {
              const level = group.level;
              const levelStages = group.stages;
              const isLevelClearedByProgress = idx < currentIdx;
              const isCurrent = idx === currentIdx;
              const isLocked = idx > currentIdx;
              const isExpanded = expandedLevel === level;
              const levelNextTarget = getNextLevel(activeTrack, level);

              const clearedInLevel = levelStages.filter(
                (s) => (completedStages[s.id]?.stars ?? 0) >= 1
              ).length;
              const starsInLevel = levelStages.reduce(
                (sum, s) => sum + (completedStages[s.id]?.stars ?? 0),
                0
              );
              const maxStarsInLevel = levelStages.length * 3;
              const bossStage = levelStages.find((s) => s.isBoss);
              const bossCleared = Boolean(bossStage && (completedStages[bossStage.id]?.stars ?? 0) >= 1);
              const levelCompleted = !isLocked && (isLevelClearedByProgress || bossCleared);

              const nextPlayableInLevel = !isLocked
                ? findNextPlayableStage(levelStages, completedStages, currentTrackLevel)
                : null;
              const hasUnfinishedUnlocked = Boolean(
                nextPlayableInLevel && (completedStages[nextPlayableInLevel.id]?.stars ?? 0) < 1
              );

              const levelPct =
                levelStages.length > 0
                  ? Math.round((clearedInLevel / levelStages.length) * 100)
                  : 0;

              return (
                <li key={level} className="flex flex-col">
                  <div
                    className={`rounded-[30px] border shadow-sm overflow-hidden transition-colors ${
                      isCurrent
                        ? 'bg-surface border-2 border-primary'
                        : isLocked
                          ? 'bg-surface/75 border-line opacity-90'
                          : 'bg-surface border-line'
                    }`}
                  >
                    {/* Level Unit Banner Header */}
                    <button
                      type="button"
                      aria-expanded={isExpanded}
                      onClick={() => {
                        haptic('light');
                        setExpandedLevel((prev) => (prev === level ? '' : level));
                      }}
                      className={`w-full p-4 md:p-5 text-left flex items-start justify-between gap-3 transition-colors cursor-pointer ${
                        isCurrent
                          ? 'bg-gradient-to-r from-primary-soft/65 via-surface to-surface hover:from-primary-soft/80'
                          : 'hover:bg-surface-2/50'
                      }`}
                    >
                      <div className="flex flex-col gap-1.5 min-w-0 flex-1">
                        <div className="flex items-center gap-2 flex-wrap">
                          <span
                            className={`w-7 h-7 rounded-full flex items-center justify-center font-label text-label-sm shrink-0 ${
                              levelCompleted
                                ? 'bg-success text-on-success'
                                : isCurrent
                                  ? 'bg-primary text-on-primary'
                                  : 'bg-surface-2 text-ink-2 border border-line'
                            }`}
                          >
                            {levelCompleted ? (
                              <span className="material-symbols-outlined text-[16px]">check</span>
                            ) : isLocked ? (
                              <span className="material-symbols-outlined text-[15px]">lock</span>
                            ) : (
                              idx + 1
                            )}
                          </span>
                          <span className="font-headline text-headline-sm text-ink">{level}</span>
                          {levelCompleted && (
                            <span className="font-label text-label-sm bg-success text-on-success px-2.5 py-0.5 rounded-full">
                              ✓ Completed
                            </span>
                          )}
                          {isCurrent && !bossCleared && (
                            <span className="font-label text-label-sm bg-primary text-on-primary px-2.5 py-0.5 rounded-full">
                              Current Unit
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

                        <div className="flex items-center gap-3 flex-wrap pt-0.5 font-label text-label-sm text-ink-2 tabular-nums">
                          <span>
                            {clearedInLevel}/{levelStages.length} stages
                          </span>
                          <span>·</span>
                          <span className="text-amber-600 dark:text-amber-400">
                            ★ {starsInLevel}/{maxStarsInLevel}
                          </span>
                          <div className="w-24 h-1.5 rounded-full bg-surface-2 overflow-hidden border border-line/60">
                            <div
                              className={`h-full rounded-full transition-all duration-300 ${
                                levelCompleted ? 'bg-success' : 'bg-primary'
                              }`}
                              style={{ width: `${levelPct}%` }}
                            />
                          </div>
                        </div>
                      </div>

                      <span
                        className="material-symbols-outlined text-ink-2 text-[22px] shrink-0 mt-0.5"
                        aria-hidden="true"
                      >
                        {isExpanded ? 'expand_less' : 'expand_more'}
                      </span>
                    </button>

                    {/* Expanded Winding Vertical Stage Path */}
                    {isExpanded && (
                      <div className="px-4 pb-8 pt-6 border-t border-line/70 bg-gradient-to-b from-background/50 via-surface to-surface flex flex-col items-center">
                        {isLocked && (
                          <div className="w-full max-w-md mb-6 bg-surface-2 border border-line rounded-2xl px-3.5 py-2.5 flex items-center gap-2">
                            <span className="material-symbols-outlined text-ink-2 text-[18px] shrink-0" aria-hidden="true">
                              lock
                            </span>
                            <span className="font-body text-body-sm text-ink-2 text-pretty">
                              Beat the previous Boss Challenge or advance to <strong>{level}</strong> to unlock these stages.
                            </span>
                          </div>
                        )}

                        {levelStages.length > 0 ? (
                          <div className="w-full max-w-sm flex flex-col items-center">
                            {levelStages.map((stage, stageIdx) => {
                              const record = completedStages[stage.id];
                              const stars = record?.stars ?? 0;
                              const isCompleted = stars >= 1;
                              const unlocked = isStageUnlocked(
                                stage,
                                levelStages,
                                completedStages,
                                currentTrackLevel
                              );
                              const isActiveNext =
                                unlocked &&
                                hasUnfinishedUnlocked &&
                                nextPlayableInLevel?.id === stage.id;
                              const offsetX = getStageOffsetX(stage, stageIdx);
                              const nextStage = levelStages[stageIdx + 1];
                              const nextOffsetX = nextStage
                                ? getStageOffsetX(nextStage, stageIdx + 1)
                                : 0;

                              const prevStage = stageIdx > 0 ? levelStages[stageIdx - 1] : null;
                              const lockTooltip = isLocked
                                ? `Unlock ${level} first`
                                : prevStage
                                  ? `Complete Stage ${prevStage.order} first`
                                  : `Unlock ${level} first`;

                              const handleNodeClick = () => {
                                if (!unlocked) {
                                  haptic('warning');
                                  showToast(`🔒 ${lockTooltip}`);
                                  return;
                                }
                                haptic('medium');
                                startStagePractice(stage.id);
                              };

                              // Node visual state classes
                              const nodeSizeClass = stage.isBoss
                                ? 'w-20 h-20'
                                : 'w-[70px] h-[70px]';

                              let nodeStyleClass: string;
                              if (!unlocked) {
                                nodeStyleClass =
                                  'bg-surface-2 border-2 border-b-4 border-line text-ink-2 opacity-80';
                              } else if (isCompleted) {
                                nodeStyleClass =
                                  stage.isBoss || stars === 3
                                    ? 'bg-amber-400 border-2 border-amber-500 border-b-[5px] border-b-amber-600 text-amber-950 shadow-md'
                                    : 'bg-success border-2 border-emerald-600 border-b-[5px] border-b-emerald-900 text-on-success shadow-md';
                              } else if (isActiveNext) {
                                nodeStyleClass = stage.isBoss
                                  ? 'bg-gradient-to-br from-amber-400 to-primary border-2 border-amber-500 border-b-[5px] border-b-inverse text-on-primary shadow-[0_0_26px_color-mix(in_srgb,var(--bp-primary)_48%,transparent)]'
                                  : 'bg-primary border-2 border-primary border-b-[5px] border-b-inverse text-on-primary shadow-[0_0_24px_color-mix(in_srgb,var(--bp-primary)_45%,transparent)]';
                              } else {
                                nodeStyleClass =
                                  'bg-primary-soft border-2 border-primary/50 border-b-[5px] border-b-primary/70 text-primary shadow-sm';
                              }

                              return (
                                <div key={stage.id} className="flex flex-col items-center w-full">
                                  {/* Winding Node Wrapper */}
                                  <div
                                    className="relative flex flex-col items-center"
                                    style={{ transform: `translateX(${offsetX}px)` }}
                                  >
                                    {/* Animated Floating START / LUYỆN TẬP Pill on Active Next Stage */}
                                    {isActiveNext && (
                                      <motion.div
                                        animate={{ y: [0, -5, 0] }}
                                        transition={{
                                          duration: 1.8,
                                          repeat: Infinity,
                                          ease: 'easeInOut',
                                        }}
                                        className="mb-2 relative z-10"
                                      >
                                        <span className="inline-flex items-center gap-1 px-3 py-1 rounded-xl bg-surface border-2 border-primary text-primary font-label text-label-sm font-extrabold uppercase tracking-wide shadow-md whitespace-nowrap">
                                          {stage.isBoss ? '🏆 BOSS START' : 'START · LUYỆN TẬP'}
                                        </span>
                                        <span
                                          className="block w-2.5 h-2.5 bg-surface border-r-2 border-b-2 border-primary rotate-45 mx-auto -mt-1.5"
                                          aria-hidden="true"
                                        />
                                      </motion.div>
                                    )}

                                    {/* Tactile Circular Node Button + Active Progress Ring */}
                                    <div className="relative flex items-center justify-center">
                                      {isActiveNext && (
                                        <svg
                                          viewBox="0 0 100 100"
                                          className={`absolute pointer-events-none -rotate-90 ${
                                            stage.isBoss ? 'w-[98px] h-[98px]' : 'w-[88px] h-[88px]'
                                          }`}
                                          aria-hidden="true"
                                        >
                                          <circle
                                            cx="50"
                                            cy="50"
                                            r="45"
                                            fill="none"
                                            stroke="var(--bp-primary-soft)"
                                            strokeWidth="5"
                                          />
                                          <circle
                                            cx="50"
                                            cy="50"
                                            r="45"
                                            fill="none"
                                            stroke="var(--bp-primary)"
                                            strokeWidth="5"
                                            strokeDasharray="195 283"
                                            strokeLinecap="round"
                                          />
                                        </svg>
                                      )}

                                      <button
                                        type="button"
                                        onClick={handleNodeClick}
                                        title={
                                          unlocked
                                            ? `${stage.title} (+${stage.baseXp} XP)`
                                            : lockTooltip
                                        }
                                        aria-label={
                                          unlocked
                                            ? `Start ${stage.title}${isCompleted ? `, ${stars} stars earned` : ''}`
                                            : `${stage.title} locked: ${lockTooltip}`
                                        }
                                        className={`relative rounded-full flex flex-col items-center justify-center transition-all cursor-pointer active:translate-y-0.5 active:border-b-2 ${nodeSizeClass} ${nodeStyleClass} ${
                                          !unlocked ? 'cursor-not-allowed active:translate-y-0 active:border-b-4' : ''
                                        }`}
                                      >
                                        <span
                                          className={`material-symbols-outlined ${
                                            isCompleted || isActiveNext ? 'material-symbols-filled' : ''
                                          } ${stage.isBoss ? 'text-[34px]' : 'text-[28px]'}`}
                                          aria-hidden="true"
                                        >
                                          {!unlocked
                                            ? 'lock'
                                            : stage.isBoss
                                              ? 'emoji_events'
                                              : isCompleted
                                                ? 'check'
                                                : stage.icon}
                                        </span>

                                        {/* Stage Number Pill Corner */}
                                        {!stage.isBoss && (
                                          <span
                                            className={`absolute -top-1 -right-1 w-6 h-6 rounded-full font-label text-[11px] font-bold flex items-center justify-center border-2 border-surface tabular-nums ${
                                              unlocked && isCompleted
                                                ? 'bg-amber-400 text-amber-950'
                                                : isActiveNext
                                                  ? 'bg-inverse text-on-inverse'
                                                  : 'bg-surface-2 text-ink-2'
                                            }`}
                                          >
                                            {stage.order}
                                          </span>
                                        )}
                                      </button>
                                    </div>

                                    {/* Stars Row (1-3 ★) */}
                                    {unlocked && isCompleted && (
                                      <div
                                        className="flex items-center justify-center gap-0.5 mt-1.5"
                                        aria-label={`${stars} of 3 stars`}
                                      >
                                        {[1, 2, 3].map((sNum) => (
                                          <span
                                            key={sNum}
                                            className={`text-[15px] leading-none ${
                                              sNum <= stars ? 'text-amber-400' : 'text-line'
                                            }`}
                                          >
                                            ★
                                          </span>
                                        ))}
                                      </div>
                                    )}

                                    {/* Stage Caption + Grammar Notes Shortcut */}
                                    <div className="mt-1.5 flex flex-col items-center text-center max-w-[200px] gap-0.5">
                                      {stage.isBoss ? (
                                        <>
                                          <span
                                            className={`px-2.5 py-0.5 rounded-full font-label text-[11px] font-bold ${
                                              unlocked && isCompleted
                                                ? 'bg-amber-400/25 text-amber-800 dark:text-amber-200'
                                                : unlocked
                                                  ? 'bg-primary-soft text-primary'
                                                  : 'bg-surface-2 text-ink-2'
                                            }`}
                                          >
                                            🏆 Boss Challenge · +{stage.baseXp} XP
                                          </span>
                                          <span className="font-body text-[11px] text-ink-2">
                                            {levelNextTarget
                                              ? `Unlocks ${levelNextTarget}`
                                              : `${level} Final Mastery`}
                                          </span>
                                        </>
                                      ) : (
                                        <>
                                          <span
                                            className={`font-title text-title-md leading-tight ${
                                              unlocked ? 'text-ink' : 'text-ink-2'
                                            }`}
                                          >
                                            {stage.title}
                                          </span>
                                          <span className="font-body text-[11px] text-ink-2 line-clamp-1">
                                            {unlocked ? stage.subtitle : `🔒 ${lockTooltip}`}
                                          </span>
                                          {unlocked && stage.grammarIds[0] && (
                                            <button
                                              type="button"
                                              onClick={() => {
                                                haptic('light');
                                                navigate('grammar-point', stage.grammarIds[0]);
                                              }}
                                              className="mt-0.5 inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-surface-2/90 hover:bg-primary-soft text-ink-2 hover:text-primary font-label text-[10px] transition-colors cursor-pointer"
                                            >
                                              <span
                                                className="material-symbols-outlined text-[12px]"
                                                aria-hidden="true"
                                              >
                                                menu_book
                                              </span>
                                              <span>Grammar Notes</span>
                                            </button>
                                          )}
                                        </>
                                      )}
                                    </div>
                                  </div>

                                  {/* Curved Sakura SVG Path Connector to Next Stage */}
                                  {nextStage && (
                                    <svg
                                      width="240"
                                      height="44"
                                      viewBox="-120 0 240 44"
                                      className="overflow-visible my-0.5 pointer-events-none"
                                      aria-hidden="true"
                                    >
                                      <path
                                        d={`M ${offsetX} 2 C ${offsetX} 22, ${nextOffsetX} 22, ${nextOffsetX} 42`}
                                        fill="none"
                                        stroke={
                                          isCompleted ? 'var(--bp-primary)' : 'var(--bp-line)'
                                        }
                                        strokeWidth={isCompleted ? '4' : '3'}
                                        strokeLinecap="round"
                                        strokeDasharray={isCompleted ? undefined : '6 6'}
                                        opacity={isCompleted ? 0.85 : 0.9}
                                      />
                                    </svg>
                                  )}
                                </div>
                              );
                            })}
                          </div>
                        ) : (
                          <p className="font-body text-body-sm text-ink-2 py-2">
                            No stages listed for this level yet.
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
            You have cleared <strong>{currentLevelClearedCount}</strong> of{' '}
            <strong>{currentLevelStages.length}</strong> stages in{' '}
            <strong>{currentTrackLevel}</strong>. You can clear the Boss Challenge to auto-promote,
            or unlock <strong>{nextLevel}</strong> manually right now.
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
