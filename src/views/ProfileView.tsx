import React, { useState } from 'react';
import { MainAppBar } from '../components/AppBar';
import { IosSheet } from '../components/IosSheet';
import { getTodayWeekdayIndex, useApp } from '../context/AppContext';
import type { TrackKey } from '../types';
import { calculateXpLevelInfo } from '../utils/gamificationEngine';
import { calculateRetentionBreakdown } from '../utils/srsEngine';

const TRACK_LIST: TrackKey[] = ['jlpt', 'toeic', 'hsk', 'topik'];
const DAY_LABELS = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const GOAL_OPTIONS = [10, 20, 30, 45];
const DAILY_XP_OPTIONS = [30, 50, 100, 150];

export function ProfileView() {
  const {
    activeTrack,
    setActiveTrack,
    currentLevelByTrack,
    currentTrackLevel,
    isGrammarUnlocked,
    curriculum,
    grammarPoints,
    learnerName,
    setLearnerName,
    dailyGoalMinutes,
    setDailyGoalMinutes,
    dailyXpGoal,
    setDailyXpGoal,
    xpToday,
    longestStreak,
    streakFreezes,
    streakCompletedToday,
    completedStages,
    weeklyCheckins,
    toggleTodayCheckin,
    studyHistory,
    navigate,
    srsMultiplier,
    xpEarned,
    showToast,
    isFreshStart,
    streakDays,
    customNews,
  } = useApp();

  const meta = curriculum.trackMeta[activeTrack];
  const levelInfo = calculateXpLevelInfo(xpEarned);
  const trackGrammar = grammarPoints.filter(
    (g) => g.track === activeTrack && isGrammarUnlocked(g)
  );
  const breakdown = calculateRetentionBreakdown(trackGrammar);
  const todayIdx = getTodayWeekdayIndex();

  const safeDailyGoal = Math.max(10, dailyXpGoal);
  const dailyXpPct = Math.min(100, Math.round((xpToday / safeDailyGoal) * 100));
  const dailyGoalHit = xpToday >= safeDailyGoal;
  const completedStageRecords = Object.values(completedStages).filter((r) => r.stars >= 1);
  const stagesCleared = completedStageRecords.length;
  const totalStageStars = completedStageRecords.reduce((sum, r) => sum + r.stars, 0);
  const bestStreak = Math.max(longestStreak, streakDays);

  const [avatarError, setAvatarError] = useState(false);
  const [showAllMilestones, setShowAllMilestones] = useState(false);
  const [editSheetOpen, setEditSheetOpen] = useState(false);
  const [nameDraft, setNameDraft] = useState(learnerName);

  const completedDays = weeklyCheckins.filter(Boolean).length;
  const recentHistory = studyHistory.slice(0, 5);

  const handleSaveProfile = (e: React.FormEvent) => {
    e.preventDefault();
    if (!nameDraft.trim()) return;
    setLearnerName(nameDraft.trim());
    setEditSheetOpen(false);
    showToast('Profile updated');
  };

  return (
    <div className="flex flex-col">
      <MainAppBar title="Profile" />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* Left column */}
          <div className="lg:col-span-6 flex flex-col gap-6">
            {/* 1. Learner Profile Card */}
            <section aria-label="Learner profile">
              <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-4">
                <div className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3 min-w-0">
                    {!avatarError ? (
                      <img
                        src={curriculum.assets.kenjiAvatarImage}
                        alt={`${learnerName} avatar`}
                        referrerPolicy="no-referrer"
                        onError={() => setAvatarError(true)}
                        className="w-16 h-16 rounded-full object-cover border-2 border-primary-soft shrink-0"
                      />
                    ) : (
                      <div className="w-16 h-16 rounded-full bg-primary-soft text-on-primary-soft border-2 border-primary flex items-center justify-center font-display text-headline-md shrink-0">
                        {learnerName.charAt(0).toUpperCase()}
                      </div>
                    )}
                    <div className="flex flex-col gap-1 min-w-0">
                      <h2 className="font-headline text-headline-md text-ink truncate">
                        {learnerName}
                      </h2>
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-3 py-0.5 rounded-full w-fit">
                          {currentTrackLevel}
                        </span>
                        <span className="font-label text-label-sm text-primary font-bold tabular-nums">
                          Lv.{levelInfo.level} · {levelInfo.title}
                        </span>
                      </div>
                    </div>
                  </div>

                  <button
                    type="button"
                    aria-label="Edit learner profile"
                    onClick={() => {
                      setNameDraft(learnerName);
                      setEditSheetOpen(true);
                    }}
                    className="px-3 py-1.5 rounded-full bg-surface-2 text-ink hover:bg-primary-soft font-label text-label-sm shrink-0 cursor-pointer ios-press"
                  >
                    Edit
                  </button>
                </div>

                {/* XP Level Progress */}
                <div className="flex flex-col gap-1">
                  <div className="flex items-center justify-between font-label text-label-sm text-ink-2 tabular-nums">
                    <span>
                      Lv.{levelInfo.level} · {levelInfo.title} ({xpEarned.toLocaleString()} XP)
                    </span>
                    <span>
                      {levelInfo.xpIntoLevel} / {levelInfo.xpForNextLevel} XP
                    </span>
                  </div>
                  <div className="w-full h-2 bg-surface-2 rounded-full overflow-hidden">
                    <div
                      className="h-full bg-primary rounded-full transition-all duration-300"
                      style={{ width: `${levelInfo.progressPct}%` }}
                    />
                  </div>
                </div>

                {/* Daily XP Bar */}
                <div className="bg-surface-2/80 rounded-2xl p-3 flex flex-col gap-1.5">
                  <div className="flex items-center justify-between font-label text-label-sm tabular-nums">
                    <span className={dailyGoalHit ? 'text-success font-bold' : 'text-ink-2'}>
                      {dailyGoalHit ? '✨ Daily XP Goal Hit!' : '⚡ Today’s XP Goal'}
                    </span>
                    <span className="text-ink font-bold">
                      {xpToday} / {safeDailyGoal} XP
                    </span>
                  </div>
                  <div className="w-full h-1.5 bg-surface rounded-full overflow-hidden border border-line/60">
                    <div
                      className={`h-full rounded-full transition-all duration-300 ${
                        dailyGoalHit ? 'bg-success' : 'bg-primary'
                      }`}
                      style={{ width: `${dailyXpPct}%` }}
                    />
                  </div>
                </div>

                <div className="grid grid-cols-3 gap-2 pt-3 border-t border-line">
                  <div className="flex flex-col gap-0.5">
                    <span className="font-headline text-headline-sm text-ink tabular-nums">
                      {stagesCleared}
                    </span>
                    <span className="font-label text-label-sm text-ink-2">
                      Stages ({totalStageStars}★)
                    </span>
                  </div>
                  <div className="flex flex-col gap-0.5">
                    <span className="font-headline text-headline-sm text-ink tabular-nums">
                      🔥 {streakDays}d
                    </span>
                    <span className="font-label text-label-sm text-ink-2">
                      Best {bestStreak}d · ❄️{streakFreezes}
                    </span>
                  </div>
                  <div className="flex flex-col gap-0.5">
                    <span className="font-headline text-headline-sm text-primary tabular-nums">
                      {breakdown.retentionPct.toFixed(1)}%
                    </span>
                    <span className="font-label text-label-sm text-ink-2">Retention</span>
                  </div>
                </div>
              </article>
            </section>

            {/* Study Language & Warm Theme Switcher */}
            <section aria-label="Study Language and Warm Theme" className="flex flex-col gap-3">
              <div className="flex items-center justify-between gap-2">
                <h2 className="font-headline text-headline-sm text-ink">Study Language &amp; Theme</h2>
                <span className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full">
                  {meta.themeName}
                </span>
              </div>
              <div className="grid grid-cols-2 gap-2">
                {TRACK_LIST.map((key) => {
                  const t = curriculum.trackMeta[key];
                  const on = activeTrack === key;
                  const trackLvl = currentLevelByTrack[key] || t.levelBadge;
                  return (
                    <button
                      key={key}
                      type="button"
                      onClick={() => {
                        setActiveTrack(key);
                        showToast(`Switched to ${trackLvl} (${t.themeName})`);
                      }}
                      className={`text-left bg-surface rounded-2xl p-3 shadow-sm flex items-center gap-2.5 transition-colors cursor-pointer ios-press ${
                        on
                          ? 'border-2 border-primary'
                          : 'border border-line hover:border-primary'
                      }`}
                    >
                      <span
                        className="w-4 h-4 rounded-full shrink-0"
                        style={{ backgroundColor: t.swatchColor }}
                        aria-hidden="true"
                      />
                      <div className="flex flex-col min-w-0">
                        <span className="font-title text-title-md text-ink truncate">{t.nativeLabel}</span>
                        <span className="font-body text-body-sm text-ink-2 truncate">
                          {trackLvl} · {t.themeName}
                        </span>
                      </div>
                    </button>
                  );
                })}
              </div>
            </section>

            {/* Study Roadmap */}
            <section aria-label="Study Roadmap" className="flex flex-col gap-3">
              <div className="flex items-center justify-between gap-2">
                <h2 className="font-headline text-headline-sm text-ink">Weekly Study Roadmap</h2>
                <span className="font-label text-label-sm bg-secondary text-on-secondary px-3 py-1 rounded-full tabular-nums">
                  Day {completedDays} / 7
                </span>
              </div>
              <article className="bg-surface border border-line rounded-3xl p-4 shadow-sm flex flex-col gap-2.5">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-title text-title-md text-ink">
                    {currentTrackLevel} · {dailyGoalMinutes} min/day
                  </span>
                  <button
                    type="button"
                    onClick={() => navigate('roadmap')}
                    className="font-label text-label-sm text-primary underline cursor-pointer"
                  >
                    Open Roadmap
                  </button>
                </div>
                <div className="grid grid-cols-7 gap-1 pt-1">
                  {DAY_LABELS.map((label, i) => {
                    const done = weeklyCheckins[i];
                    const isToday = i === todayIdx;
                    if (isToday) {
                      return (
                        <button
                          key={i}
                          type="button"
                          onClick={() => {
                            toggleTodayCheckin();
                            showToast(done ? 'Unchecked today' : 'Today checked off!');
                          }}
                          aria-label="Toggle today check-in"
                          className={`py-1.5 rounded-xl text-center font-label text-label-sm cursor-pointer ios-press ${
                            done
                              ? 'bg-primary text-on-primary'
                              : 'bg-primary-soft text-on-primary-soft border border-primary'
                          }`}
                        >
                          {label}
                        </button>
                      );
                    }
                    return (
                      <span
                        key={i}
                        className={`py-1.5 rounded-xl text-center font-label text-label-sm ${
                          done ? 'bg-primary text-on-primary' : 'bg-surface-2 text-ink-2'
                        }`}
                      >
                        {label}
                      </span>
                    );
                  })}
                </div>
              </article>
            </section>
          </div>

          {/* Right column */}
          <div className="lg:col-span-6 flex flex-col gap-6">
            {/* 2. Stat Tiles */}
            <section aria-label="Study metrics">
              <div className="bg-surface border border-line rounded-3xl grid grid-cols-3 divide-x divide-line shadow-sm">
                <div className="p-3 flex flex-col gap-0.5">
                  <span className="font-label text-label-sm text-ink-2">Daily XP</span>
                  <span className="font-headline text-headline-sm text-ink tabular-nums">
                    {xpToday}/{safeDailyGoal}
                  </span>
                  <span
                    className={`font-label text-label-sm tabular-nums ${
                      dailyGoalHit ? 'text-success' : 'text-primary'
                    }`}
                  >
                    {dailyGoalHit ? 'Goal hit! ✨' : `${dailyXpPct}% today`}
                  </span>
                  <span className="font-body text-body-sm text-ink-2">
                    {xpEarned.toLocaleString()} total XP
                  </span>
                </div>
                <div className="p-3 flex flex-col gap-0.5">
                  <span className="font-label text-label-sm text-ink-2">Study Streak</span>
                  <span className="font-headline text-headline-sm text-ink tabular-nums">
                    {streakDays} {streakDays === 1 ? 'day' : 'days'}
                  </span>
                  <span className="font-label text-label-sm text-success tabular-nums">
                    Best: {bestStreak}d
                  </span>
                  <span className="font-body text-body-sm text-ink-2">
                    ❄️ {streakFreezes} {streakFreezes === 1 ? 'freeze' : 'freezes'}
                  </span>
                </div>
                <div className="p-3 flex flex-col gap-0.5">
                  <span className="font-label text-label-sm text-ink-2">Stages Cleared</span>
                  <span className="font-headline text-headline-sm text-ink tabular-nums">
                    {stagesCleared}
                  </span>
                  <span className="font-label text-label-sm text-amber-600 dark:text-amber-400 tabular-nums">
                    ★ {totalStageStars} stars
                  </span>
                  <span className="font-body text-body-sm text-ink-2">
                    {breakdown.retentionPct.toFixed(1)}% retention
                  </span>
                </div>
              </div>
            </section>

            {/* 3. Recent Milestones */}
            <section aria-label="Recent Milestones" className="flex flex-col gap-3">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2">
                  <h2 className="font-headline text-headline-sm text-ink">Recent Milestones</h2>
                  <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-2 py-0.5 rounded-full tabular-nums">
                    {showAllMilestones ? 4 : 3}
                  </span>
                </div>
                <button
                  type="button"
                  onClick={() => setShowAllMilestones((v) => !v)}
                  className="inline-flex items-center gap-1 px-3 py-1 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 transition-colors cursor-pointer ios-press"
                >
                  <span className="font-label text-label-md">{showAllMilestones ? 'Less' : 'View All'}</span>
                </button>
              </div>

              <ul className="bg-surface border border-line rounded-3xl divide-y divide-line shadow-sm">
                <li className="p-4 flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3 min-w-0">
                    <div className="w-9 h-9 rounded-full bg-secondary text-on-secondary flex items-center justify-center shrink-0">
                      <span className="material-symbols-outlined text-[20px]" aria-hidden="true">emoji_events</span>
                    </div>
                    <div className="flex flex-col min-w-0">
                      <span className="font-title text-title-md text-ink">
                        Stages &amp; {currentTrackLevel} Mastery
                      </span>
                      <span className="font-body text-body-sm text-ink-2">
                        {stagesCleared} stages cleared (★ {totalStageStars}) · {breakdown.masteredCount}/{trackGrammar.length} mastered
                      </span>
                    </div>
                  </div>
                  <span className="font-label text-label-md text-ink tabular-nums shrink-0">
                    {breakdown.masteredPct}%
                  </span>
                </li>

                <li className="p-4 flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3 min-w-0">
                    <div className="w-9 h-9 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0">
                      <span className="material-symbols-outlined text-[20px]" aria-hidden="true">local_fire_department</span>
                    </div>
                    <div className="flex flex-col min-w-0">
                      <span className="font-title text-title-md text-ink">
                        {streakDays}-Day Bunpro Streak
                      </span>
                      <span className="font-body text-body-sm text-ink-2">
                        Best: {bestStreak}d · {streakFreezes} freezes · {streakCompletedToday ? 'Done today ✓' : 'Study today'}
                      </span>
                    </div>
                  </div>
                  <span className="font-label text-label-md text-ink tabular-nums shrink-0">{streakDays}d</span>
                </li>

                <li className="p-4 flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3 min-w-0">
                    <div className="w-9 h-9 rounded-full bg-tertiary text-on-tertiary flex items-center justify-center shrink-0">
                      <span className="material-symbols-outlined text-[20px]" aria-hidden="true">workspace_premium</span>
                    </div>
                    <div className="flex flex-col min-w-0">
                      <span className="font-title text-title-md text-ink">
                        {levelInfo.title}
                      </span>
                      <span className="font-body text-body-sm text-ink-2">
                        Sakura rank · {xpEarned.toLocaleString()} XP total
                      </span>
                    </div>
                  </div>
                  <span className="font-label text-label-md text-ink tabular-nums shrink-0">
                    Lv.{levelInfo.level}
                  </span>
                </li>

                {showAllMilestones && (
                  <li className="p-4 flex items-center justify-between gap-3">
                    <div className="flex items-center gap-3 min-w-0">
                      <div className="w-9 h-9 rounded-full bg-surface-2 text-on-surface-2 flex items-center justify-center shrink-0">
                        <span className="material-symbols-outlined text-[20px]" aria-hidden="true">newspaper</span>
                      </div>
                      <div className="flex flex-col min-w-0">
                        <span className="font-title text-title-md text-ink">Daily News Reader</span>
                        <span className="font-body text-body-sm text-ink-2">
                          {isFreshStart ? 'Graded articles read' : '10 graded articles finished'}
                        </span>
                      </div>
                    </div>
                    <span className="font-label text-label-md text-ink tabular-nums shrink-0">
                      {isFreshStart ? customNews.length : 10}
                    </span>
                  </li>
                )}
              </ul>
            </section>

            {/* 4. Real Persisted Study History */}
            <section aria-label="Study History" className="flex flex-col gap-3">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2">
                  <h2 className="font-headline text-headline-sm text-ink">Study History</h2>
                  <span className="font-label text-label-md bg-surface-2 text-on-surface-2 px-2 py-0.5 rounded-full tabular-nums">
                    {studyHistory.length}
                  </span>
                </div>
                <button
                  type="button"
                  onClick={() => navigate('grammar-list')}
                  className="inline-flex items-center gap-1 px-3 py-1 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft transition-colors cursor-pointer ios-press"
                >
                  <span className="font-label text-label-md">Deck</span>
                </button>
              </div>

              {recentHistory.length > 0 ? (
                <ul className="bg-surface border border-line rounded-3xl divide-y divide-line shadow-sm">
                  {recentHistory.map((item) => (
                    <li key={item.id}>
                      <button
                        type="button"
                        onClick={() => {
                          if (item.grammarId) {
                            navigate('grammar-point', item.grammarId);
                          } else {
                            navigate('stats');
                          }
                        }}
                        className="w-full text-left p-4 flex items-center justify-between gap-3 hover:bg-surface-2 transition-colors cursor-pointer first:rounded-t-3xl last:rounded-b-3xl"
                      >
                        <div className="flex items-center gap-3 min-w-0">
                          <div className="w-9 h-9 rounded-full bg-surface-2 text-on-surface-2 flex items-center justify-center shrink-0">
                            <span className="material-symbols-outlined text-[20px]" aria-hidden="true">history</span>
                          </div>
                          <div className="flex flex-col min-w-0">
                            <span className="font-title text-title-md text-ink truncate">{item.title}</span>
                            <span className="font-body text-body-sm text-ink-2 truncate">{item.subtitle}</span>
                          </div>
                        </div>
                        <div className="flex items-center gap-1 shrink-0">
                          <span className="font-label text-label-sm text-primary tabular-nums">
                            +{item.xp} XP
                          </span>
                          <span className="font-label text-label-sm text-ink-2 tabular-nums ml-1">
                            {item.dateLabel}
                          </span>
                        </div>
                      </button>
                    </li>
                  ))}
                </ul>
              ) : (
                <div className="bg-surface border border-line rounded-3xl p-6 text-center shadow-sm">
                  <p className="font-body text-body-md text-ink-2">
                    No study history yet. Play a stage on your Roadmap or start an SRS review!
                  </p>
                </div>
              )}
            </section>

            {/* 5. Account Settings Summary */}
            <section aria-label="Account Settings" className="flex flex-col gap-3">
              <h2 className="font-headline text-headline-sm text-ink">Account Settings</h2>
              <dl className="bg-surface border border-line rounded-3xl divide-y divide-line shadow-sm">
                <div className="p-4 flex items-center justify-between gap-3">
                  <dt className="font-body text-body-md text-ink-2">Product</dt>
                  <dd className="font-title text-title-md text-ink">Bunpro iOS</dd>
                </div>
                <div className="p-4 flex items-center justify-between gap-3">
                  <dt className="font-body text-body-md text-ink-2">Current Level</dt>
                  <dd className="font-title text-title-md text-ink">{currentTrackLevel}</dd>
                </div>
                <div className="p-4 flex items-center justify-between gap-3">
                  <dt className="font-body text-body-md text-ink-2">Daily XP Goal</dt>
                  <dd className="font-title text-title-md text-ink tabular-nums">
                    {safeDailyGoal} XP / day
                  </dd>
                </div>
                <div className="p-4 flex items-center justify-between gap-3">
                  <dt className="font-body text-body-md text-ink-2">SRS Interval</dt>
                  <dd className="font-title text-title-md text-ink">Standard ({srsMultiplier})</dd>
                </div>
              </dl>
            </section>
          </div>
        </div>
      </main>

      {/* Edit Profile & Goal iOS Sheet */}
      <IosSheet
        open={editSheetOpen}
        onClose={() => setEditSheetOpen(false)}
        title="Edit Learner Profile"
        subtitle="Personalize your study & XP goals"
      >
        <form onSubmit={handleSaveProfile} className="flex flex-col gap-4">
          <div className="flex flex-col gap-1">
            <label htmlFor="learner-name-input" className="font-label text-label-sm text-ink-2">
              Display Name
            </label>
            <input
              id="learner-name-input"
              type="text"
              value={nameDraft}
              onChange={(e) => setNameDraft(e.target.value)}
              className="bg-surface-2 border border-line rounded-2xl px-4 py-3 font-body text-body-md text-ink focus:outline-none focus:border-primary"
            />
          </div>

          <div className="flex flex-col gap-1.5">
            <span className="font-label text-label-sm text-ink-2">Daily XP Goal</span>
            <div className="grid grid-cols-4 gap-2">
              {DAILY_XP_OPTIONS.map((xpGoal) => (
                <button
                  key={xpGoal}
                  type="button"
                  onClick={() => setDailyXpGoal(xpGoal)}
                  className={`py-2.5 rounded-2xl border font-label text-label-md tabular-nums cursor-pointer ios-press ${
                    dailyXpGoal === xpGoal
                      ? 'bg-primary text-on-primary border-primary'
                      : 'bg-surface-2 text-ink border-line hover:border-primary'
                  }`}
                >
                  {xpGoal} XP
                </button>
              ))}
            </div>
          </div>

          <div className="flex flex-col gap-1.5">
            <span className="font-label text-label-sm text-ink-2">Daily Time Goal</span>
            <div className="grid grid-cols-4 gap-2">
              {GOAL_OPTIONS.map((mins) => (
                <button
                  key={mins}
                  type="button"
                  onClick={() => setDailyGoalMinutes(mins)}
                  className={`py-2.5 rounded-2xl border font-label text-label-md tabular-nums cursor-pointer ios-press ${
                    dailyGoalMinutes === mins
                      ? 'bg-primary text-on-primary border-primary'
                      : 'bg-surface-2 text-ink border-line hover:border-primary'
                  }`}
                >
                  {mins}m
                </button>
              ))}
            </div>
          </div>

          <button
            type="submit"
            className="w-full py-3 rounded-full bg-primary text-on-primary font-label text-label-lg cursor-pointer ios-press"
          >
            Save Changes
          </button>
        </form>
      </IosSheet>
    </div>
  );
}
