import { useOnlineStatus } from '../hooks/useOnlineStatus';

export function OfflineIndicator() {
  const isOnline = useOnlineStatus();

  if (isOnline) return null;

  return (
    <div
      role="status"
      aria-live="polite"
      className="fixed top-3 left-1/2 -translate-x-1/2 z-50 flex items-center gap-2 rounded-full bg-warning text-on-warning px-4 py-1.5 font-label text-label-sm shadow-lg whitespace-nowrap"
    >
      <span className="w-2 h-2 rounded-full bg-on-warning animate-pulse" aria-hidden="true" />
      <span>Offline Mode — Study decks &amp; SRS available</span>
    </div>
  );
}
