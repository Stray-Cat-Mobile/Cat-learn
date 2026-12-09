import React from 'react';
import { useApp } from '../context/AppContext';
import { PWAInstallButton } from './PWAInstallButton';

export function MainAppBar({
  title,
  kicker = 'Bunpro',
  showBack = false,
}: {
  title: string;
  kicker?: string;
  showBack?: boolean;
}) {
  const { navigate, goBack, backLabel, unreadCount } = useApp();

  return (
    <header className="sticky top-0 z-20 ios-glass-header ios-safe-top px-4 md:px-6 pb-3 border-b border-line/50 flex items-center justify-between gap-3">
      <div className="flex items-center gap-2 min-w-0">
        {showBack ? (
          <button
            type="button"
            onClick={goBack}
            aria-label={`Back to ${backLabel}`}
            className="inline-flex items-center gap-0.5 pr-2.5 pl-1 py-1.5 rounded-full text-primary hover:bg-primary-soft/60 transition-colors cursor-pointer shrink-0 ios-press"
          >
            <span className="material-symbols-outlined text-[24px] -mr-0.5" aria-hidden="true">
              chevron_left
            </span>
            <span className="font-label text-label-lg whitespace-nowrap">{backLabel}</span>
          </button>
        ) : (
          <div className="flex flex-col min-w-0">
            <span className="font-label text-label-sm text-primary uppercase tracking-wider">
              {kicker}
            </span>
            <h1 className="font-display text-display-lg-mobile md:text-headline-lg text-ink text-balance truncate">
              {title}
            </h1>
          </div>
        )}
      </div>

      {showBack && (
        <h1 className="font-title text-title-lg text-ink truncate text-center flex-1">
          {title}
        </h1>
      )}

      <div className="flex items-center gap-2 shrink-0">
        {!showBack && <PWAInstallButton variant="pill" />}
        <button
          type="button"
          onClick={() => navigate('saved')}
          aria-label="Saved Grammar"
          className="inline-flex items-center justify-center w-10 h-10 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft transition-colors cursor-pointer ios-press"
        >
          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
            bookmark
          </span>
        </button>
        <button
          type="button"
          onClick={() => navigate('notifications')}
          aria-label="Notifications"
          className="relative inline-flex items-center justify-center w-10 h-10 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft transition-colors cursor-pointer ios-press"
        >
          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
            notifications
          </span>
          {unreadCount > 0 && (
            <span className="absolute -top-0.5 -right-0.5 w-4 h-4 rounded-full bg-primary text-on-primary font-label text-[10px] flex items-center justify-center tabular-nums">
              {unreadCount}
            </span>
          )}
        </button>
      </div>
    </header>
  );
}

export function SubPageHeader({
  title,
  subtitle,
  rightSlot,
}: {
  title: string;
  subtitle?: string;
  rightSlot?: React.ReactNode;
}) {
  const { goBack, backLabel } = useApp();

  return (
    <header className="sticky top-0 z-20 ios-glass-header ios-safe-top px-4 md:px-6 pb-3 border-b border-line/50 flex items-center justify-between gap-2">
      <div className="flex items-center gap-2 min-w-0">
        <button
          type="button"
          onClick={goBack}
          aria-label={`Back to ${backLabel}`}
          className="inline-flex items-center gap-0.5 pr-2 pl-1 py-1.5 rounded-full text-primary hover:bg-primary-soft/60 transition-colors cursor-pointer shrink-0 ios-press"
        >
          <span className="material-symbols-outlined text-[24px] -mr-1" aria-hidden="true">
            chevron_left
          </span>
          <span className="font-label text-label-md whitespace-nowrap hidden sm:inline">
            {backLabel}
          </span>
        </button>
        <div className="flex flex-col min-w-0">
          <h1 className="font-headline text-headline-sm md:text-headline-md text-ink truncate">
            {title}
          </h1>
          {subtitle && (
            <span className="font-body text-body-sm text-ink-2 truncate">{subtitle}</span>
          )}
        </div>
      </div>
      {rightSlot && <div className="shrink-0">{rightSlot}</div>}
    </header>
  );
}
