import { useMemo, useState } from 'react';
import { SubPageHeader } from '../components/AppBar';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import { TRACK_META } from '../data/tracksData';
import { calculateRetentionBreakdown } from '../utils/srsEngine';

export function GrammarDeckView() {
  const { activeTrack, grammarPoints, haptic, navigate, isFreshStart } = useApp();
  const meta = TRACK_META[activeTrack];
  const [query, setQuery] = useState('');

  const trackAll = useMemo(
    () => grammarPoints.filter((g) => g.track === activeTrack),
    [activeTrack, grammarPoints]
  );
  const breakdown = useMemo(() => calculateRetentionBreakdown(trackAll), [trackAll]);

  const deckSubtitle = isFreshStart
    ? `${breakdown.masteredCount} of ${trackAll.length} learned`
    : meta.deckLearnedSummary;
  const deckPct = isFreshStart ? `${breakdown.masteredPct}%` : meta.deckPct;

  const items = useMemo(() => {
    const q = query.trim().toLowerCase();
    return grammarPoints.filter((g) => g.track === activeTrack).filter((g) => {
      if (!q) return true;
      return (
        g.title.toLowerCase().includes(q) ||
        g.meaningShort.toLowerCase().includes(q) ||
        g.nuance.toLowerCase().includes(q) ||
        g.pos.toLowerCase().includes(q)
      );
    });
  }, [activeTrack, grammarPoints, query]);

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title={meta.deckTitle}
        subtitle={deckSubtitle}
        rightSlot={
          <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full tabular-nums shrink-0">
            {deckPct}
          </span>
        }
      />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-4 max-w-3xl w-full mx-auto">
        <TrackSwitcher ariaLabel="Grammar deck track" />

        {/* Search Bar */}
        <div className="relative flex items-center">
          <span
            className="material-symbols-outlined text-ink-2 text-[20px] absolute left-4 pointer-events-none"
            aria-hidden="true"
          >
            search
          </span>
          <input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search grammar or meaning..."
            aria-label="Search grammar"
            className="w-full bg-surface border border-line rounded-full pl-11 pr-4 py-3 font-body text-body-md text-ink placeholder:text-ink-2 focus:outline-none focus:border-primary focus-visible:ring-2 focus-visible:ring-primary"
          />
        </div>

        {/* Grammar Deck List */}
        {items.length > 0 ? (
          <ul className="flex flex-col gap-2.5">
            {items.map((item) => (
              <li key={item.id}>
                <button
                  type="button"
                  onClick={() => {
                    haptic('selection');
                    navigate('grammar-point', item.id);
                  }}
                  className="w-full text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3 hover:border-primary transition-colors cursor-pointer ios-press"
                >
                  <div className="flex flex-col gap-1 min-w-0">
                    <span className="font-title text-title-lg text-ink">{item.title}</span>
                    <span className="font-body text-body-sm text-ink-2 text-pretty">
                      {item.meaningShort}
                    </span>
                  </div>
                  <div className="flex items-center gap-1.5 shrink-0">
                    <span
                      className={`font-label text-label-sm px-2.5 py-0.5 rounded-full tabular-nums ${
                        item.status === 'mastered'
                          ? 'bg-success text-on-success'
                          : 'bg-primary-soft text-on-primary-soft'
                      }`}
                    >
                      {item.score}%
                    </span>
                    <span
                      className="material-symbols-outlined text-ink-2 text-[20px]"
                      aria-hidden="true"
                    >
                      chevron_right
                    </span>
                  </div>
                </button>
              </li>
            ))}
          </ul>
        ) : (
          <div className="bg-surface border border-line rounded-3xl p-6 text-center flex flex-col items-center gap-2">
            <span className="material-symbols-outlined text-ink-2 text-[28px]" aria-hidden="true">
              search_off
            </span>
            <p className="font-body text-body-md text-ink-2">
              No grammar points match &ldquo;{query}&rdquo;.
            </p>
          </div>
        )}
      </main>
    </div>
  );
}
