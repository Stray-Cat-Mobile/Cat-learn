import React, { useRef } from 'react';
import { useApp } from '../context/AppContext';
import { TRACK_META } from '../data/tracksData';
import type { RouteId } from '../types';
import { calculateXpLevelInfo } from '../utils/gamificationEngine';
import { OfflineIndicator } from './OfflineIndicator';

const PRIMARY_TABS: Array<{ id: RouteId; label: string; icon: string }> = [
  { id: 'review', label: 'Review', icon: 'style' },
  { id: 'roadmap', label: 'Roadmap', icon: 'route' },
  { id: 'stats', label: 'Stats', icon: 'bar_chart' },
  { id: 'profile', label: 'Profile', icon: 'person' },
  { id: 'settings', label: 'Settings', icon: 'settings' },
];

const QUICK_LINKS: Array<{ id: RouteId; label: string; icon: string }> = [
  { id: 'srs-session', label: 'SRS Session', icon: 'keyboard' },
  { id: 'flashcards', label: 'Flashcards', icon: 'style' },
  { id: 'tests', label: 'Daily & Mini Tests', icon: 'quiz' },
  { id: 'daily-news', label: 'Daily News', icon: 'newspaper' },
  { id: 'kanji-vocab', label: 'Kanji & Vocab', icon: 'draw' },
  { id: 'listening', label: 'Listening', icon: 'headphones' },
  { id: 'ai-studio', label: 'AI Tutor & Gen', icon: 'auto_awesome' },
  { id: 'grammar-list', label: 'Grammar Deck', icon: 'menu_book' },
  { id: 'saved', label: 'Saved Grammar', icon: 'bookmark' },
  { id: 'notifications', label: 'Notifications', icon: 'notifications' },
];

export function AppShell({
  children,
  showBottomNav = true,
}: {
  children: React.ReactNode;
  showBottomNav?: boolean;
}) {
  const {
    route,
    navigate,
    goBack,
    canGoBack,
    activeTrack,
    currentTrackLevel,
    unreadCount,
    toastMessage,
    savedGrammarIds,
    streakDays,
    streakFreezes,
    streakCompletedToday,
    xpToday,
    dailyXpGoal,
    xpEarned,
  } = useApp();
  const meta = TRACK_META[activeTrack];
  const levelInfo = calculateXpLevelInfo(xpEarned);
  const safeGoal = Math.max(10, dailyXpGoal);
  const dailyPct = Math.min(100, Math.round((xpToday / safeGoal) * 100));
  const dailyGoalHit = xpToday >= safeGoal;

  // iOS Edge-Swipe-Back gesture recognizer (starts within 28px of left screen edge)
  const edgeSwipeRef = useRef<{ x: number; y: number; active: boolean }>({
    x: 0,
    y: 0,
    active: false,
  });

  const handleTouchStart = (e: React.TouchEvent<HTMLDivElement>) => {
    if (!canGoBack || e.touches.length !== 1) return;
    const touch = e.touches[0];
    if (touch.clientX <= 28) {
      edgeSwipeRef.current = { x: touch.clientX, y: touch.clientY, active: true };
    } else {
      edgeSwipeRef.current.active = false;
    }
  };

  const handleTouchEnd = (e: React.TouchEvent<HTMLDivElement>) => {
    if (!edgeSwipeRef.current.active || e.changedTouches.length !== 1) return;
    const touch = e.changedTouches[0];
    const dx = touch.clientX - edgeSwipeRef.current.x;
    const dy = Math.abs(touch.clientY - edgeSwipeRef.current.y);
    edgeSwipeRef.current.active = false;
    if (dx >= 70 && dy < 60) {
      goBack();
    }
  };

  const isPrimaryActive = (tabId: RouteId) => {
    if (tabId === 'review') {
      return route === 'review' || route === 'grammar-point';
    }
    if (tabId === 'roadmap') {
      return route === 'roadmap' || route === 'stage-practice';
    }
    return route === tabId;
  };

  return (
    <div
      onTouchStart={handleTouchStart}
      onTouchEnd={handleTouchEnd}
      className="min-h-[100dvh] bg-background text-ink font-body antialiased flex flex-col md:flex-row overflow-x-clip"
    >
      <OfflineIndicator />

      {/* Desktop / iPad Split-View Sidebar Rail */}
      <aside className="hidden md:flex md:w-64 lg:w-72 md:shrink-0 md:flex-col md:sticky md:top-0 md:h-screen bg-surface border-r border-line px-4 py-6 justify-between overflow-y-auto">
        <div className="flex flex-col gap-5">
          <button
            type="button"
            onClick={() => navigate('review')}
            className="flex items-center justify-between px-3 py-2 rounded-2xl text-left hover:bg-surface-2 transition-colors cursor-pointer ios-press"
          >
            <div className="flex flex-col">
              <span className="font-display text-headline-md text-ink">Bunpro</span>
              <span className="font-label text-label-sm text-primary">
                {currentTrackLevel} · {meta.themeName}
              </span>
            </div>
            <span className="w-3 h-3 rounded-full bg-primary shrink-0" aria-hidden="true" />
          </button>

          {/* Desktop Sidebar Streak & Daily XP Summary */}
          <button
            type="button"
            onClick={() => navigate('roadmap')}
            className="text-left bg-surface-2/75 hover:bg-primary-soft/50 border border-line hover:border-primary/40 rounded-2xl p-3 flex flex-col gap-2 transition-colors cursor-pointer ios-press"
          >
            <div className="flex items-center justify-between gap-2">
              <span className="inline-flex items-center gap-1 font-label text-label-md text-ink tabular-nums">
                <span className={streakCompletedToday ? '' : 'opacity-60 grayscale'} aria-hidden="true">
                  🔥
                </span>
                <span className="font-bold">{streakDays}d</span>
                <span className="text-ink-2 text-label-sm font-normal">· ❄️{streakFreezes}</span>
              </span>
              <span className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-2 py-0.5 rounded-full tabular-nums">
                Lv.{levelInfo.level}
              </span>
            </div>
            <div className="flex flex-col gap-1">
              <div className="flex items-center justify-between font-label text-[11px] tabular-nums">
                <span className={dailyGoalHit ? 'text-success font-bold' : 'text-ink-2'}>
                  {dailyGoalHit ? '✨ Daily Goal Hit!' : '⚡ Daily XP'}
                </span>
                <span className="text-ink font-semibold">
                  {xpToday}/{safeGoal} XP
                </span>
              </div>
              <div className="w-full h-1.5 rounded-full bg-surface overflow-hidden border border-line/60">
                <div
                  className={`h-full rounded-full transition-all duration-300 ${
                    dailyGoalHit ? 'bg-success' : 'bg-primary'
                  }`}
                  style={{ width: `${dailyPct}%` }}
                />
              </div>
            </div>
          </button>

          <nav aria-label="Primary sidebar navigation" className="flex flex-col gap-1">
            {PRIMARY_TABS.map((tab) => {
              const active = isPrimaryActive(tab.id);
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => navigate(tab.id)}
                  className={`flex items-center gap-3 px-3 py-2.5 rounded-2xl font-label text-label-lg transition-colors cursor-pointer whitespace-nowrap ios-press ${
                    active
                      ? 'bg-primary-soft text-on-primary-soft'
                      : 'text-ink-2 hover:bg-surface-2 hover:text-ink'
                  }`}
                >
                  <span
                    className={`material-symbols-outlined text-[20px] ${
                      active ? 'material-symbols-filled text-primary' : ''
                    }`}
                    aria-hidden="true"
                  >
                    {tab.icon}
                  </span>
                  <span>{tab.label}</span>
                </button>
              );
            })}
          </nav>

          <div className="pt-4 border-t border-line flex flex-col gap-1">
            <span className="px-3 pb-1 font-label text-label-sm text-ink-2">Study Modes</span>
            {QUICK_LINKS.map((link) => {
              const active = route === link.id;
              return (
                <button
                  key={link.id}
                  type="button"
                  onClick={() => navigate(link.id)}
                  className={`flex items-center justify-between gap-2 px-3 py-2 rounded-2xl font-body text-body-md transition-colors cursor-pointer whitespace-nowrap ios-press ${
                    active
                      ? 'bg-primary text-on-primary font-semibold'
                      : 'text-ink-2 hover:bg-surface-2 hover:text-ink'
                  }`}
                >
                  <span className="flex items-center gap-3 min-w-0 truncate">
                    <span className="material-symbols-outlined text-[18px] shrink-0" aria-hidden="true">
                      {link.icon}
                    </span>
                    <span className="truncate">{link.label}</span>
                  </span>
                  {link.id === 'saved' && (
                    <span
                      className={`font-label text-label-sm tabular-nums px-2 py-0.5 rounded-full ${
                        active ? 'bg-surface/20 text-on-primary' : 'bg-surface-2 text-ink-2'
                      }`}
                    >
                      {savedGrammarIds.length}
                    </span>
                  )}
                  {link.id === 'notifications' && unreadCount > 0 && (
                    <span
                      className={`font-label text-label-sm tabular-nums px-2 py-0.5 rounded-full ${
                        active ? 'bg-surface/20 text-on-primary' : 'bg-primary text-on-primary'
                      }`}
                    >
                      {unreadCount}
                    </span>
                  )}
                </button>
              );
            })}
          </div>
        </div>

        <button
          type="button"
          onClick={() => navigate('srs-session')}
          className="mt-6 w-full py-3 px-4 rounded-full bg-primary text-on-primary font-label text-label-lg flex items-center justify-center gap-2 hover:opacity-95 transition-opacity cursor-pointer shadow-sm ios-press"
        >
          <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
            play_arrow
          </span>
          <span>Start Review</span>
        </button>
      </aside>

      {/* Main Viewport Container */}
      <div className="flex-1 min-w-0 flex flex-col">
        <div
          className={`w-full max-w-[440px] md:max-w-5xl mx-auto flex-1 flex flex-col ${
            showBottomNav ? 'pb-28 md:pb-10' : 'pb-12'
          }`}
        >
          {children}
        </div>
      </div>

      {/* iOS Dynamic Pill Toast Feedback */}
      {toastMessage && (
        <div
          role="status"
          aria-live="polite"
          className="fixed bottom-24 md:bottom-6 left-1/2 md:left-[calc(50%+8rem)] -translate-x-1/2 z-50 bg-inverse text-on-inverse px-4 py-2.5 rounded-full shadow-lg font-label text-label-md whitespace-nowrap flex items-center gap-2"
        >
          <span className="w-2 h-2 rounded-full bg-secondary shrink-0" aria-hidden="true" />
          <span>{toastMessage}</span>
        </div>
      )}

      {/* iOS Translucent Tab Bar with Safe Area Bottom Inset */}
      {showBottomNav && (
        <nav
          aria-label="Primary navigation"
          className="md:hidden fixed bottom-0 inset-x-0 z-30 max-w-[440px] mx-auto ios-glass-bar ios-safe-bottom border-t border-line/70 px-3 pt-1.5"
        >
          <div role="tablist" className="grid grid-cols-5 gap-1">
            {PRIMARY_TABS.map((tab) => {
              const active = isPrimaryActive(tab.id);
              return (
                <button
                  key={tab.id}
                  type="button"
                  role="tab"
                  aria-selected={active}
                  onClick={() => navigate(tab.id)}
                  className={`flex flex-col items-center justify-center gap-0.5 py-1.5 rounded-2xl min-h-[46px] transition-colors cursor-pointer ios-press ${
                    active ? 'bg-primary-soft text-on-primary-soft' : 'text-ink-2 hover:text-ink'
                  }`}
                >
                  <span
                    className={`material-symbols-outlined text-[22px] ${
                      active ? 'material-symbols-filled text-primary' : ''
                    }`}
                    aria-hidden="true"
                  >
                    {tab.icon}
                  </span>
                  <span
                    className={`font-label text-label-sm whitespace-nowrap ${
                      active ? 'text-primary' : ''
                    }`}
                  >
                    {tab.label}
                  </span>
                </button>
              );
            })}
          </div>
        </nav>
      )}
    </div>
  );
}
