import { TRACK_META } from '../data/tracksData';
import type { TrackKey } from '../types';
import { useApp } from '../context/AppContext';

const TRACK_KEYS: TrackKey[] = ['jlpt', 'toeic', 'hsk', 'topik'];

export function TrackSwitcher({ ariaLabel = 'Select exam track' }: { ariaLabel?: string }) {
  const { activeTrack, setActiveTrack } = useApp();

  return (
    <div
      role="tablist"
      aria-label={ariaLabel}
      className="grid grid-cols-4 gap-1 bg-surface-2 p-1 rounded-full border border-line"
    >
      {TRACK_KEYS.map((key) => {
        const active = activeTrack === key;
        return (
          <button
            key={key}
            type="button"
            role="tab"
            aria-selected={active}
            onClick={() => setActiveTrack(key)}
            className={`py-1.5 px-2 rounded-full font-label text-label-sm whitespace-nowrap transition-colors duration-150 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary cursor-pointer ${
              active
                ? 'bg-primary text-on-primary shadow-xs'
                : 'text-ink-2 hover:text-ink'
            }`}
          >
            {TRACK_META[key].shortName}
          </button>
        );
      })}
    </div>
  );
}
