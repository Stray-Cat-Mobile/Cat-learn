import { useState } from 'react';
import { MainAppBar } from '../components/AppBar';
import { GamificationHud } from '../components/GamificationHud';
import { IosSheet } from '../components/IosSheet';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import { buildStagesForLevel, findNextPlayableStage } from '../utils/gamificationEngine';
import { getLevelIndex, getTrackLevels } from '../utils/levelRoadmap';
import { calculateRetentionBreakdown } from '../utils/srsEngine';
import { speakUtterance } from '../utils/speech';

type PendingFilter = 'all' | 'focus' | 'near';

export function ReviewView() {
  const {
    activeTrack,
    currentTrackLevel,
    isGrammarUnlocked,
    completedStages,
    startStagePractice,
    curriculum,
    grammarPoints,
    learnerName,
    vacationMode,
    setVacationMode,
    navigate,
    setFlashcardSourceMode,
    voicePreset,
    showToast,
    streakDays,
  } = useApp();
  const meta = curriculum.trackMeta[activeTrack];
  const [filterOpen, setFilterOpen] = useState(false);
  const [pendingFilter, setPendingFilter] = useState<PendingFilter>('all');

  const trackLevels = getTrackLevels(activeTrack);
  const currentLevelIdx = Math.max(0, getLevelIndex(activeTrack, currentTrackLevel));

  const levelStages = buildStagesForLevel(activeTrack, currentTrackLevel, grammarPoints);
  const levelStagesCleared = levelStages.filter(
    (s) => (completedStages[s.id]?.stars ?? 0) >= 1
  ).length;
  const nextStage = findNextPlayableStage(levelStages, completedStages, currentTrackLevel);

  const trackGrammar = grammarPoints.filter(
    (g) => g.track === activeTrack && isGrammarUnlocked(g)
  );
  const breakdown = calculateRetentionBreakdown(trackGrammar);

  const allPending = trackGrammar.filter((g) => g.status === 'pending');
  const pendingItems = allPending
    .filter((g) => {
      if (pendingFilter === 'focus') return g.score < 75;
      if (pendingFilter === 'near') return g.score >= 75;
      return true;
    })
    .slice(0, 4);

  const masteredItems = trackGrammar.filter((g) => g.status === 'mastered').slice(0, 3);

  const remainingItems = breakdown.pendingCount;
  const progressPct =
    trackGrammar.length > 0
      ? Math.round((breakdown.masteredCount / trackGrammar.length) * 100)
      : 0;
  const masteredBadge = breakdown.masteredCount;

  return (
    <div className="flex flex-col">
      <MainAppBar title="Review" />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
        {/* Gamification HUD: Streak, Daily XP, Rank */}
        <GamificationHud />

        {/* Language Track Switcher */}
        <section aria-label="Language Track">
          <TrackSwitcher ariaLabel="Select exam track" />
        </section>

        {/* Roadmap Progress Banner */}
        <section aria-label="Level Roadmap Shortcut">
          <div className="w-full bg-surface border border-line hover:border-primary rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3 transition-colors flex-wrap">
            <button
              type="button"
              onClick={() => navigate('roadmap')}
              className="flex items-center gap-3 min-w-0 flex-1 text-left cursor-pointer ios-press"
            >
              <div className="w-10 h-10 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0">
                <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                  route
                </span>
              </div>
              <div className="flex flex-col gap-0.5 min-w-0">
                <div className="flex items-center gap-2 flex-wrap">
                  <span className="font-title text-title-md text-ink">
                    {currentTrackLevel} Learning Path
                  </span>
                  <span className="font-label text-label-sm bg-primary text-on-primary px-2 py-0.5 rounded-full tabular-nums">
                    Level {currentLevelIdx + 1}/{trackLevels.length}
                  </span>
                </div>
                <span className="font-body text-body-sm text-ink-2 truncate">
                  {levelStagesCleared}/{levelStages.length} stages cleared · {masteredBadge} mastered ({progressPct}%)
                </span>
              </div>
            </button>
            <div className="flex items-center gap-2 shrink-0">
              {nextStage && (
                <button
                  type="button"
                  onClick={() => startStagePractice(nextStage.id)}
                  className="px-3.5 py-2 rounded-2xl bg-primary text-on-primary border-b-4 border-inverse font-label text-label-sm inline-flex items-center gap-1 cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all"
                >
                  <span className="material-symbols-outlined text-[16px]" aria-hidden="true">
                    {nextStage.isBoss ? 'emoji_events' : 'play_arrow'}
                  </span>
                  <span>{nextStage.isBoss ? 'Boss' : `Stage ${nextStage.order}`}</span>
                </button>
              )}
              <button
                type="button"
                onClick={() => navigate('roadmap')}
                aria-label="Open Roadmap"
                className="w-9 h-9 rounded-full bg-surface-2 text-primary hover:bg-primary-soft flex items-center justify-center cursor-pointer ios-press"
              >
                <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                  chevron_right
                </span>
              </button>
            </div>
          </div>
        </section>

        {/* Vacation Mode Banner */}
        {vacationMode && (
          <div className="bg-primary-soft border border-primary/40 rounded-2xl px-4 py-3 flex items-center justify-between gap-3">
            <div className="flex items-center gap-2.5 min-w-0">
              <span className="material-symbols-outlined text-primary text-[20px] shrink-0" aria-hidden="true">
                beach_access
              </span>
              <span className="font-body text-body-sm text-ink text-pretty">
                <strong>Vacation Mode</strong> is active — your {streakDays}-day streak is frozen.
              </span>
            </div>
            <button
              type="button"
              onClick={() => {
                setVacationMode(false);
                showToast('Welcome back! Vacation Mode off');
              }}
              className="px-3 py-1 rounded-full bg-primary text-on-primary font-label text-label-sm shrink-0 cursor-pointer ios-press"
            >
              Resume
            </button>
          </div>
        )}

        {/* Top Row on Desktop: Status Card + Daily Practice */}
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* 1. Status Card */}
          <section aria-label="Daily session status" className="lg:col-span-5">
            <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-3">
              <header className="flex items-start justify-between gap-3">
                <div className="flex flex-col gap-1 min-w-0">
                  <span className="font-label text-label-sm text-ink-2">Bunpro Daily Session</span>
                  <h2 className="font-headline text-headline-md text-ink">SRS Review Queue</h2>
                  <p className="font-body text-body-sm text-ink-2 truncate">
                    {learnerName} · {currentTrackLevel} ({meta.nativeLabel.split('·')[1]?.trim() || meta.shortName})
                  </p>
                </div>
                <div className="flex flex-col items-end gap-1.5 shrink-0">
                  <button
                    type="button"
                    onClick={() => navigate('srs-session')}
                    className="font-label text-label-md bg-primary-soft text-on-primary-soft hover:bg-surface-2 px-3 py-1.5 rounded-full transition-colors cursor-pointer whitespace-nowrap ios-press"
                  >
                    Start Review
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setFlashcardSourceMode('deck');
                      navigate('flashcards');
                    }}
                    className="font-label text-label-sm bg-surface-2 text-on-surface-2 hover:bg-primary-soft px-3 py-1 rounded-full transition-colors cursor-pointer whitespace-nowrap ios-press"
                  >
                    Flashcards
                  </button>
                </div>
              </header>

              <div className="bg-surface-2 border border-line rounded-2xl p-3 flex flex-col gap-2">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-title text-title-md text-ink tabular-nums">
                    {remainingItems} items remaining today
                  </span>
                  <span className="font-label text-label-md text-on-surface-2 tabular-nums">
                    {progressPct}%
                  </span>
                </div>
                <div className="w-full h-2.5 bg-surface rounded-full overflow-hidden border border-line">
                  <div
                    className="h-full bg-primary rounded-full transition-all duration-200"
                    style={{ width: `${progressPct}%` }}
                  />
                </div>
              </div>

              <div className="grid grid-cols-2 gap-2">
                <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1">
                  <span className="font-label text-label-sm text-ink-2">Streak</span>
                  <span className="font-headline text-headline-sm text-ink tabular-nums">
                    {streakDays} {streakDays === 1 ? 'day' : 'days'}
                  </span>
                </div>
                <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1">
                  <span className="font-label text-label-sm text-ink-2">Retention</span>
                  <span className="font-headline text-headline-sm text-on-surface-2 tabular-nums">
                    {breakdown.retentionPct.toFixed(1)}%
                  </span>
                </div>
              </div>
            </article>
          </section>

          {/* Daily Practice: Tests, News, Kanji/Vocab, Listening & AI */}
          <section aria-label="Daily Practice" className="lg:col-span-7 flex flex-col gap-2.5">
            <div className="grid grid-cols-2 gap-2.5 items-stretch">
              <button
                type="button"
                onClick={() => navigate('tests')}
                className="text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex flex-col justify-between gap-2.5 hover:border-primary transition-colors cursor-pointer h-full ios-press"
              >
                <div className="w-10 h-10 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center">
                  <span className="material-symbols-outlined text-[20px]" aria-hidden="true">quiz</span>
                </div>
                <div className="flex flex-col gap-0.5">
                  <span className="font-title text-title-md text-ink">Daily &amp; Mini Tests</span>
                  <span className="font-body text-body-sm text-ink-2">Quizzes &amp; section checks</span>
                </div>
              </button>

              <button
                type="button"
                onClick={() => navigate('daily-news')}
                className="text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex flex-col justify-between gap-2.5 hover:border-primary transition-colors cursor-pointer h-full ios-press"
              >
                <div className="w-10 h-10 rounded-full bg-secondary text-on-secondary flex items-center justify-center">
                  <span className="material-symbols-outlined text-[20px]" aria-hidden="true">newspaper</span>
                </div>
                <div className="flex flex-col gap-0.5">
                  <span className="font-title text-title-md text-ink">Daily News</span>
                  <span className="font-body text-body-sm text-ink-2">{meta.newsCardSub}</span>
                </div>
              </button>

              <button
                type="button"
                onClick={() => navigate('kanji-vocab')}
                className="text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex flex-col justify-between gap-2.5 hover:border-primary transition-colors cursor-pointer h-full ios-press"
              >
                <div className="w-10 h-10 rounded-full bg-tertiary text-on-tertiary flex items-center justify-center">
                  <span className="material-symbols-outlined text-[20px]" aria-hidden="true">draw</span>
                </div>
                <div className="flex flex-col gap-0.5">
                  <span className="font-title text-title-md text-ink">{meta.kvTitle}</span>
                  <span className="font-body text-body-sm text-ink-2">{meta.kvSub}</span>
                </div>
              </button>

              <button
                type="button"
                onClick={() => navigate('listening')}
                className="text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex flex-col justify-between gap-2.5 hover:border-primary transition-colors cursor-pointer h-full ios-press"
              >
                <div className="w-10 h-10 rounded-full bg-surface-2 text-on-surface-2 flex items-center justify-center">
                  <span className="material-symbols-outlined text-[20px]" aria-hidden="true">headphones</span>
                </div>
                <div className="flex flex-col gap-0.5">
                  <span className="font-title text-title-md text-ink">Listening</span>
                  <span className="font-body text-body-sm text-ink-2">{meta.listenCardSub}</span>
                </div>
              </button>
            </div>

            <button
              type="button"
              onClick={() => navigate('ai-studio')}
              className="w-full text-left bg-inverse text-on-inverse rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3 hover:opacity-95 transition-opacity cursor-pointer ios-press"
            >
              <div className="flex items-center gap-3 min-w-0">
                <div className="w-10 h-10 rounded-full bg-primary text-on-primary flex items-center justify-center shrink-0">
                  <span className="material-symbols-outlined text-[20px]" aria-hidden="true">auto_awesome</span>
                </div>
                <div className="flex flex-col min-w-0">
                  <span className="font-title text-title-md">AI Tutor &amp; Lesson Generator</span>
                  <span className="font-body text-body-sm opacity-90 truncate">Ask AI &amp; generate new lessons</span>
                </div>
              </div>
              <span className="material-symbols-outlined text-[20px] shrink-0" aria-hidden="true">chevron_right</span>
            </button>
          </section>
        </div>

        {/* Bottom Lists: Pending & Mastered */}
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 items-start">
          {/* 2. Pending Reviews */}
          <section aria-label="Pending Reviews" className="flex flex-col gap-3">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2 min-w-0">
                <h2 className="font-headline text-headline-sm text-ink truncate">
                  Pending {currentTrackLevel} Reviews
                </h2>
                <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-2 py-0.5 rounded-full tabular-nums shrink-0">
                  {remainingItems}
                </span>
              </div>
              <button
                type="button"
                onClick={() => setFilterOpen(true)}
                className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 transition-colors cursor-pointer shrink-0 ios-press"
              >
                <span className="material-symbols-outlined text-[16px]" aria-hidden="true">tune</span>
                <span className="font-label text-label-md">
                  {pendingFilter === 'all' ? 'Filter' : pendingFilter === 'focus' ? 'Focus' : '75%+'}
                </span>
              </button>
            </div>

            {pendingItems.length > 0 ? (
              <ul className="flex flex-col gap-2">
                {pendingItems.map((item) => (
                  <li key={item.id}>
                    <div className="bg-surface border border-line rounded-2xl p-4 shadow-sm flex items-start gap-3 hover:border-primary transition-colors">
                      <button
                        type="button"
                        aria-label={`Listen to ${item.title}`}
                        onClick={() => {
                          speakUtterance(item.examples[0] || item.title, meta.langCode, voicePreset);
                          showToast(`Playing: ${item.title}`);
                        }}
                        className="w-9 h-9 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 flex items-center justify-center shrink-0 cursor-pointer ios-press"
                      >
                        <span className="material-symbols-outlined text-[20px]" aria-hidden="true">volume_up</span>
                      </button>
                      <button
                        type="button"
                        onClick={() => navigate('grammar-point', item.id)}
                        className="min-w-0 flex-1 flex flex-col gap-1 text-left cursor-pointer"
                      >
                        <div className="flex items-center justify-between gap-2 w-full">
                          <span className="font-title text-title-lg text-ink truncate">{item.title}</span>
                          <span
                            className={`font-label text-label-md px-2 py-0.5 rounded-full tabular-nums shrink-0 ${
                              item.score >= 85
                                ? 'bg-secondary text-on-secondary'
                                : item.score >= 70
                                ? 'bg-primary-soft text-on-primary-soft'
                                : 'bg-surface-2 text-on-surface-2'
                            }`}
                          >
                            {item.score}
                          </span>
                        </div>
                        <p className="font-body text-body-sm text-ink-2 text-pretty">{item.meaningShort}</p>
                      </button>
                    </div>
                  </li>
                ))}
              </ul>
            ) : (
              <div className="bg-surface border border-line rounded-2xl p-5 text-center flex flex-col items-center gap-2">
                <p className="font-body text-body-md text-ink-2">No pending items match this filter.</p>
                <button
                  type="button"
                  onClick={() => setPendingFilter('all')}
                  className="px-3 py-1 rounded-full bg-primary-soft text-on-primary-soft font-label text-label-sm cursor-pointer"
                >
                  Show All Pending
                </button>
              </div>
            )}
          </section>

          {/* 3. Recently Mastered Grammar */}
          <section aria-label="Recently Mastered Grammar" className="flex flex-col gap-3">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2 min-w-0">
                <h2 className="font-headline text-headline-sm text-ink truncate">Recently Mastered Grammar</h2>
                <span className="font-label text-label-md bg-surface-2 text-on-surface-2 px-2 py-0.5 rounded-full tabular-nums shrink-0">
                  {masteredBadge}
                </span>
              </div>
              <button
                type="button"
                onClick={() => navigate('grammar-list')}
                className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 transition-colors cursor-pointer shrink-0 ios-press"
              >
                <span className="font-label text-label-md">View All</span>
              </button>
            </div>

            {masteredItems.length > 0 ? (
              <ul className="flex flex-col gap-2">
                {masteredItems.map((item) => (
                  <li key={item.id}>
                    <button
                      type="button"
                      onClick={() => navigate('grammar-point', item.id)}
                      className="w-full text-left bg-surface border border-line rounded-2xl p-4 shadow-sm flex items-start gap-3 hover:border-primary transition-colors cursor-pointer ios-press"
                    >
                      <div className="w-9 h-9 rounded-full bg-secondary text-on-secondary flex items-center justify-center shrink-0">
                        <span className="material-symbols-outlined text-[20px]" aria-hidden="true">check</span>
                      </div>
                      <div className="min-w-0 flex-1 flex flex-col gap-1">
                        <div className="flex items-center justify-between gap-2 w-full">
                          <span className="font-title text-title-lg text-ink truncate">{item.title}</span>
                          <span className="font-label text-label-md bg-success text-on-success px-2 py-0.5 rounded-full tabular-nums shrink-0">
                            {item.score}
                          </span>
                        </div>
                        <p className="font-body text-body-sm text-ink-2 text-pretty">{item.meaningShort}</p>
                      </div>
                    </button>
                  </li>
                ))}
              </ul>
            ) : (
              <div className="bg-surface border border-line rounded-2xl p-5 text-center flex flex-col items-center gap-2">
                <p className="font-body text-body-md text-ink-2">
                  No mastered grammar points yet. Complete SRS reviews to reach Master stage!
                </p>
              </div>
            )}
          </section>
        </div>
      </main>

      {/* iOS Filter Bottom Sheet */}
      <IosSheet
        open={filterOpen}
        onClose={() => setFilterOpen(false)}
        title="Filter Pending Queue"
        subtitle={`${currentTrackLevel} Grammar Points`}
      >
        <div className="flex flex-col gap-3">
          {(
            [
              { id: 'all', label: 'All Pending Items', desc: 'Show every grammar point due for review' },
              { id: 'focus', label: 'Needs Focus (Score < 75)', desc: 'Prioritize tricky patterns first' },
              { id: 'near', label: 'Near Mastery (Score 75+)', desc: 'Quick wins close to Master stage' },
            ] as const
          ).map((opt) => {
            const active = pendingFilter === opt.id;
            return (
              <button
                key={opt.id}
                type="button"
                onClick={() => {
                  setPendingFilter(opt.id);
                  setFilterOpen(false);
                }}
                className={`w-full text-left p-4 rounded-2xl border flex items-center justify-between gap-3 cursor-pointer ios-press ${
                  active
                    ? 'bg-primary-soft border-primary text-ink'
                    : 'bg-surface-2 border-line text-ink hover:border-primary'
                }`}
              >
                <div className="flex flex-col gap-0.5">
                  <span className="font-title text-title-md">{opt.label}</span>
                  <span className="font-body text-body-sm text-ink-2">{opt.desc}</span>
                </div>
                {active && (
                  <span className="material-symbols-outlined text-primary text-[22px]" aria-hidden="true">
                    check_circle
                  </span>
                )}
              </button>
            );
          })}

          <button
            type="button"
            onClick={() => {
              setFilterOpen(false);
              navigate('grammar-list');
            }}
            className="mt-1 w-full py-3 rounded-full bg-primary text-on-primary font-label text-label-lg cursor-pointer ios-press"
          >
            Browse Full {meta.deckTitle}
          </button>
        </div>
      </IosSheet>
    </div>
  );
}
