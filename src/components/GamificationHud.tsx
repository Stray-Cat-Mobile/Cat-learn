import { useState } from 'react';
import { getTodayWeekdayIndex, useApp } from '../context/AppContext';
import { calculateXpLevelInfo } from '../utils/gamificationEngine';
import { IosSheet } from './IosSheet';

const DAY_LABELS = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const DAILY_XP_PRESETS = [30, 50, 100, 150];

export function GamificationHud({ className = '' }: { className?: string }) {
  const {
    streakDays,
    longestStreak,
    streakFreezes,
    streakCompletedToday,
    vacationMode,
    xpToday,
    dailyXpGoal,
    setDailyXpGoal,
    xpEarned,
    weeklyCheckins,
    completedStages,
    haptic,
    showToast,
  } = useApp();

  const [sheetOpen, setSheetOpen] = useState(false);

  const safeGoal = Math.max(10, dailyXpGoal);
  const dailyPct = Math.min(100, Math.round((xpToday / safeGoal) * 100));
  const dailyGoalHit = xpToday >= safeGoal;
  const levelInfo = calculateXpLevelInfo(xpEarned);
  const todayIdx = getTodayWeekdayIndex();
  const stagesCleared = Object.values(completedStages).filter((r) => r.stars >= 1).length;
  const totalStars = Object.values(completedStages).reduce((sum, r) => sum + (r.stars || 0), 0);

  // SVG Ring geometry (r=38 -> circumference ~238.76)
  const ringRadius = 38;
  const ringCirc = 2 * Math.PI * ringRadius;
  const ringDash = (dailyPct / 100) * ringCirc;

  const handleOpenSheet = () => {
    haptic('light');
    setSheetOpen(true);
  };

  return (
    <>
      <section
        aria-label="Daily streak, XP goal, and learner rank"
        className={`flex items-center gap-2 overflow-x-auto no-scrollbar py-0.5 ${className}`}
      >
        {/* 1. Streak Chip */}
        <button
          type="button"
          onClick={handleOpenSheet}
          aria-label={`Streak: ${streakDays} days. Tap for details.`}
          className={`inline-flex items-center gap-1.5 px-3 py-2 rounded-2xl border-2 border-b-4 font-label text-label-md tabular-nums shrink-0 transition-all cursor-pointer active:translate-y-0.5 active:border-b-2 ${
            streakCompletedToday
              ? 'bg-amber-500/15 border-amber-500/50 text-amber-700 dark:text-amber-300 shadow-[0_2px_12px_rgba(245,158,11,0.22)]'
              : vacationMode
                ? 'bg-sky-500/15 border-sky-500/40 text-sky-700 dark:text-sky-300'
                : 'bg-surface border-line text-ink-2 hover:border-primary/50'
          }`}
        >
          <span
            className={`text-[15px] leading-none ${
              streakCompletedToday ? 'drop-shadow-[0_0_6px_rgba(245,158,11,0.75)]' : 'opacity-65 grayscale'
            }`}
            aria-hidden="true"
          >
            🔥
          </span>
          <span className="font-bold">{streakDays}</span>
          {streakCompletedToday && (
            <span
              className="w-1.5 h-1.5 rounded-full bg-amber-500 animate-pulse"
              aria-hidden="true"
            />
          )}
        </button>

        {/* 2. Daily XP Chip */}
        <button
          type="button"
          onClick={handleOpenSheet}
          aria-label={`Daily XP: ${xpToday} of ${safeGoal} XP. Tap for details.`}
          className={`inline-flex items-center gap-2 px-3 py-2 rounded-2xl border-2 border-b-4 font-label text-label-md tabular-nums shrink-0 transition-all cursor-pointer active:translate-y-0.5 active:border-b-2 ${
            dailyGoalHit
              ? 'bg-emerald-500/15 border-emerald-500/50 text-emerald-700 dark:text-emerald-300 shadow-[0_2px_12px_rgba(16,185,129,0.2)]'
              : 'bg-primary-soft/65 border-primary/35 text-on-primary-soft hover:border-primary/60'
          }`}
        >
          <span className="text-[14px] leading-none" aria-hidden="true">
            {dailyGoalHit ? '✨' : '⚡'}
          </span>
          <span className="font-bold whitespace-nowrap">
            {xpToday}/{safeGoal} XP
          </span>
          <span
            className="hidden sm:inline-block w-10 h-1.5 rounded-full bg-surface/80 overflow-hidden border border-line/60"
            aria-hidden="true"
          >
            <span
              className={`block h-full rounded-full transition-all duration-300 ${
                dailyGoalHit ? 'bg-success' : 'bg-primary'
              }`}
              style={{ width: `${dailyPct}%` }}
            />
          </span>
        </button>

        {/* 3. Rank / Total XP Chip */}
        <button
          type="button"
          onClick={handleOpenSheet}
          aria-label={`Level ${levelInfo.level} ${levelInfo.title}, ${xpEarned} total XP`}
          className="ml-auto inline-flex items-center gap-1.5 px-3 py-2 rounded-2xl border-2 border-b-4 bg-surface border-line hover:border-primary/60 text-ink font-label text-label-md tabular-nums shrink-0 transition-all cursor-pointer active:translate-y-0.5 active:border-b-2"
        >
          <span
            className="material-symbols-outlined material-symbols-filled text-primary text-[16px]"
            aria-hidden="true"
          >
            workspace_premium
          </span>
          <span className="font-bold whitespace-nowrap">Lv.{levelInfo.level}</span>
          <span className="text-ink-2">·</span>
          <span className="text-ink-2 whitespace-nowrap">{xpEarned.toLocaleString()} XP</span>
        </button>
      </section>

      {/* Streak & Daily XP Sheet */}
      <IosSheet
        open={sheetOpen}
        onClose={() => setSheetOpen(false)}
        title="Streak & Daily XP"
        subtitle={`Lv.${levelInfo.level} ${levelInfo.title} · ${stagesCleared} stages cleared`}
      >
        <div className="flex flex-col gap-4">
          {/* Streak Hero + 7-Day Check-In Dots */}
          <div className="bg-surface-2/80 border border-line rounded-3xl p-4 flex flex-col gap-4">
            <div className="flex items-center justify-between gap-3">
              <div className="flex items-center gap-3">
                <div
                  className={`w-14 h-14 rounded-2xl flex items-center justify-center text-[28px] shrink-0 border-2 ${
                    streakCompletedToday
                      ? 'bg-amber-500/20 border-amber-500/50 shadow-[0_0_18px_rgba(245,158,11,0.3)]'
                      : 'bg-surface border-line'
                  }`}
                >
                  <span className={streakCompletedToday ? '' : 'opacity-50 grayscale'} aria-hidden="true">
                    🔥
                  </span>
                </div>
                <div className="flex flex-col">
                  <span className="font-display text-headline-md text-ink tabular-nums">
                    {streakDays} {streakDays === 1 ? 'day' : 'days'}
                  </span>
                  <span
                    className={`font-label text-label-sm ${
                      streakCompletedToday ? 'text-success' : 'text-ink-2'
                    }`}
                  >
                    {streakCompletedToday
                      ? 'Streak active today ✓'
                      : vacationMode
                        ? 'Protected by Vacation Mode'
                        : 'Earn XP today to extend your streak!'}
                  </span>
                </div>
              </div>
            </div>

            {/* 7-day check-in dots */}
            <div className="grid grid-cols-7 gap-1.5">
              {DAY_LABELS.map((day, idx) => {
                const done = weeklyCheckins[idx] || (idx === todayIdx && streakCompletedToday);
                const isToday = idx === todayIdx;
                return (
                  <div key={idx} className="flex flex-col items-center gap-1">
                    <div
                      className={`w-9 h-9 rounded-full flex items-center justify-center font-label text-label-sm transition-colors ${
                        done
                          ? 'bg-amber-500 text-white shadow-sm'
                          : isToday
                            ? 'bg-primary-soft text-primary border-2 border-primary'
                            : 'bg-surface text-ink-2 border border-line'
                      }`}
                    >
                      {done ? (
                        <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                          check
                        </span>
                      ) : (
                        day
                      )}
                    </div>
                    <span
                      className={`font-label text-[10px] ${
                        isToday ? 'text-primary font-bold' : 'text-ink-2'
                      }`}
                    >
                      {isToday ? 'Today' : day}
                    </span>
                  </div>
                );
              })}
            </div>

            {/* Best Streak & Streak Freezes */}
            <div className="grid grid-cols-2 gap-2 pt-1">
              <div className="bg-surface border border-line rounded-2xl p-3 flex items-center gap-2.5">
                <span
                  className="material-symbols-outlined material-symbols-filled text-amber-500 text-[22px]"
                  aria-hidden="true"
                >
                  military_tech
                </span>
                <div className="flex flex-col">
                  <span className="font-headline text-headline-sm text-ink tabular-nums">
                    {Math.max(longestStreak, streakDays)}d
                  </span>
                  <span className="font-label text-label-sm text-ink-2">Longest Streak</span>
                </div>
              </div>

              <div className="bg-surface border border-line rounded-2xl p-3 flex items-center gap-2.5">
                <span
                  className="material-symbols-outlined text-sky-500 text-[22px]"
                  aria-hidden="true"
                >
                  ac_unit
                </span>
                <div className="flex flex-col">
                  <span className="font-headline text-headline-sm text-ink tabular-nums">
                    {streakFreezes}
                  </span>
                  <span className="font-label text-label-sm text-ink-2">Streak Freezes</span>
                </div>
              </div>
            </div>
          </div>

          {/* Daily XP Ring & Goal Picker */}
          <div className="bg-surface-2/80 border border-line rounded-3xl p-4 flex flex-col gap-3">
            <div className="flex items-center gap-4">
              <div className="relative w-24 h-24 shrink-0 flex items-center justify-center">
                <svg viewBox="0 0 96 96" className="w-full h-full -rotate-90" aria-hidden="true">
                  <circle
                    cx="48"
                    cy="48"
                    r={ringRadius}
                    fill="none"
                    stroke="var(--bp-surface)"
                    strokeWidth="9"
                  />
                  <circle
                    cx="48"
                    cy="48"
                    r={ringRadius}
                    fill="none"
                    stroke={dailyGoalHit ? 'var(--bp-success)' : 'var(--bp-primary)'}
                    strokeWidth="9"
                    strokeDasharray={`${ringDash} ${ringCirc}`}
                    strokeLinecap="round"
                  />
                </svg>
                <div className="absolute inset-0 flex flex-col items-center justify-center text-center">
                  <span className="font-headline text-title-lg text-ink tabular-nums">
                    {dailyPct}%
                  </span>
                  <span className="font-label text-[10px] text-ink-2">Daily</span>
                </div>
              </div>

              <div className="flex flex-col gap-1 min-w-0 flex-1">
                <div className="flex items-center gap-1.5 flex-wrap">
                  <span className="font-title text-title-md text-ink">Daily XP Goal</span>
                  {dailyGoalHit && (
                    <span className="font-label text-[10px] bg-success text-on-success px-2 py-0.5 rounded-full">
                      Goal Hit!
                    </span>
                  )}
                </div>
                <span className="font-headline text-headline-sm text-primary tabular-nums">
                  {xpToday} / {safeGoal} XP
                </span>
                <span className="font-body text-body-sm text-ink-2">
                  {dailyGoalHit
                    ? 'Awesome consistency today!'
                    : `${Math.max(0, safeGoal - xpToday)} XP left to reach today's target`}
                </span>
              </div>
            </div>

            <div className="grid grid-cols-4 gap-1.5 pt-1">
              {DAILY_XP_PRESETS.map((goal) => {
                const active = dailyXpGoal === goal;
                return (
                  <button
                    key={goal}
                    type="button"
                    onClick={() => {
                      setDailyXpGoal(goal);
                      showToast(`Daily XP goal: ${goal} XP`);
                    }}
                    className={`py-2 rounded-xl border font-label text-label-sm tabular-nums cursor-pointer ios-press ${
                      active
                        ? 'bg-primary text-on-primary border-primary'
                        : 'bg-surface text-ink border-line hover:border-primary'
                    }`}
                  >
                    {goal} XP
                  </button>
                );
              })}
            </div>
          </div>

          {/* Learner Rank Summary */}
          <div className="bg-surface border border-line rounded-3xl p-4 flex flex-col gap-2">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <span
                  className="material-symbols-outlined material-symbols-filled text-primary text-[20px]"
                  aria-hidden="true"
                >
                  workspace_premium
                </span>
                <span className="font-title text-title-md text-ink">
                  Lv.{levelInfo.level} · {levelInfo.title}
                </span>
              </div>
              <span className="font-label text-label-sm text-ink-2 tabular-nums">
                {totalStars} ★ · {stagesCleared} stages
              </span>
            </div>
            <div className="w-full h-2 rounded-full bg-surface-2 overflow-hidden">
              <div
                className="h-full rounded-full bg-primary transition-all duration-300"
                style={{ width: `${levelInfo.progressPct}%` }}
              />
            </div>
            <div className="flex items-center justify-between font-label text-label-sm text-ink-2 tabular-nums">
              <span>{xpEarned.toLocaleString()} total XP</span>
              <span>
                {levelInfo.xpIntoLevel} / {levelInfo.xpForNextLevel} to Lv.{levelInfo.level + 1}
              </span>
            </div>
          </div>
        </div>
      </IosSheet>
    </>
  );
}
