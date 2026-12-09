import { SubPageHeader } from '../components/AppBar';
import { useApp } from '../context/AppContext';
import type { NotificationItem, RouteId } from '../types';

const NOTIFICATION_TARGET: Record<string, RouteId> = {
  n1: 'srs-session',
  n2: 'profile',
  n3: 'stats',
  n4: 'listening',
};

export function NotificationsView() {
  const {
    notifications,
    unreadCount,
    markNotificationRead,
    dismissNotification,
    markAllNotificationsRead,
    haptic,
    navigate,
    showToast,
  } = useApp();

  const todayItems = notifications.filter((n) => n.section === 'today');
  const earlierItems = notifications.filter((n) => n.section === 'earlier');

  const handleOpenNotification = (item: NotificationItem) => {
    haptic('selection');
    markNotificationRead(item.id);
    const target = NOTIFICATION_TARGET[item.id] || 'review';
    navigate(target);
  };

  const renderItem = (item: NotificationItem) => (
    <li
      key={item.id}
      className={`bg-surface border rounded-3xl p-4 shadow-sm flex items-start gap-3 transition-colors hover:border-primary ${
        item.unread ? 'border-primary' : 'border-line'
      }`}
    >
      <button
        type="button"
        onClick={() => handleOpenNotification(item)}
        className="flex-1 text-left flex items-start gap-3 min-w-0 cursor-pointer ios-press"
      >
        <div
          className={`w-10 h-10 rounded-full flex items-center justify-center shrink-0 ${item.iconBgClass}`}
        >
          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
            {item.icon}
          </span>
        </div>
        <div className="flex-1 flex flex-col gap-1 min-w-0">
          <div className="flex items-center justify-between gap-2">
            <span className="font-title text-title-md text-ink">{item.title}</span>
            {item.unread && (
              <span
                className="w-2 h-2 rounded-full bg-primary shrink-0"
                aria-label="Unread"
              />
            )}
          </div>
          <p className="font-body text-body-sm text-ink-2 text-pretty">{item.body}</p>
          <span className="font-label text-label-sm text-ink-2">{item.time}</span>
        </div>
      </button>
      <button
        type="button"
        aria-label={`Dismiss ${item.title}`}
        onClick={() => {
          haptic('light');
          dismissNotification(item.id);
          showToast('Notification dismissed');
        }}
        className="w-8 h-8 rounded-full hover:bg-surface-2 text-ink-2 hover:text-ink flex items-center justify-center shrink-0 cursor-pointer ios-press"
      >
        <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
          close
        </span>
      </button>
    </li>
  );

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title="Notifications"
        rightSlot={
          <button
            type="button"
            onClick={() => {
              haptic('light');
              markAllNotificationsRead();
              showToast('All notifications marked read');
            }}
            disabled={unreadCount === 0}
            className="inline-flex items-center px-3 py-1.5 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 disabled:opacity-60 transition-colors cursor-pointer shrink-0 ios-press"
          >
            <span className="font-label text-label-sm whitespace-nowrap">Mark all read</span>
          </button>
        }
      />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6 max-w-2xl w-full mx-auto">
        {notifications.length === 0 ? (
          <div className="bg-surface border border-line rounded-3xl p-8 text-center flex flex-col items-center gap-3">
            <div className="w-12 h-12 rounded-full bg-surface-2 text-ink-2 flex items-center justify-center">
              <span className="material-symbols-outlined text-[24px]" aria-hidden="true">
                notifications_off
              </span>
            </div>
            <h2 className="font-title text-title-lg text-ink">All caught up</h2>
            <p className="font-body text-body-sm text-ink-2">
              You have no unread study reminders right now.
            </p>
            <button
              type="button"
              onClick={() => navigate('review')}
              className="px-4 py-2 rounded-full bg-primary text-on-primary font-label text-label-md cursor-pointer ios-press"
            >
              Back to Review Hub
            </button>
          </div>
        ) : (
          <>
            {todayItems.length > 0 && (
              <section aria-label="Today" className="flex flex-col gap-3">
                <h2 className="font-headline text-headline-sm text-ink">Today</h2>
                <ul className="flex flex-col gap-2.5">{todayItems.map(renderItem)}</ul>
              </section>
            )}

            {earlierItems.length > 0 && (
              <section aria-label="Earlier" className="flex flex-col gap-3">
                <h2 className="font-headline text-headline-sm text-ink">Earlier</h2>
                <ul className="flex flex-col gap-2.5">{earlierItems.map(renderItem)}</ul>
              </section>
            )}
          </>
        )}
      </main>
    </div>
  );
}
