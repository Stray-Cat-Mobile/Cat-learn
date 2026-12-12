import { useMemo, useState } from 'react';
import { SubPageHeader } from '../components/AppBar';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import { calculateRetentionBreakdown } from '../utils/srsEngine';

export function GrammarDeckView() {
  const {
    activeTrack,
    currentTrackLevel,
    isGrammarUnlocked,
    curriculum,
    grammarPoints,
    haptic,
    navigate,
  } = useApp();
  const meta = curriculum.trackMeta[activeTrack];
  const [query, setQuery] = useState('');

  const trackAll = useMemo(
    () => grammarPoints.filter((g) => g.track === activeTrack),
    [activeTrack, grammarPoints]
  );
  const unlockedAll = useMemo(
    () => trackAll.filter((g) => isGrammarUnlocked(g)),
    [isGrammarUnlocked, trackAll]
  );
  const breakdown = useMemo(() => calculateRetentionBreakdown(unlockedAll), [unlockedAll]);

  const deckSubtitle = `${breakdown.masteredCount} of ${unlockedAll.length} unlocked learned · ${currentTrackLevel}`;
  const deckPct = `${breakdown.masteredPct}%`;

  const { unlockedItems, lockedItems } = useMemo(() => {
    const q = query.trim().toLowerCase();
    const matched = trackAll.filter((g) => {
      if (!q) return true;
      return (
        g.title.toLowerCase().includes(q) ||
        g.meaningShort.toLowerCase().includes(q) ||
        g.nuance.toLowerCase().includes(q) ||
        g.pos.toLowerCase().includes(q) ||
        g.level.toLowerCase().includes(q)
      );
    });
    return {
      unlockedItems: matched.filter((g) => isGrammarUnlocked(g)),
      lockedItems: matched.filter((g) => !isGrammarUnlocked(g)),
    };
  }, [isGrammarUnlocked, query, trackAll]);

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title={`${meta.shortName} Deck`}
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

        {/* Unlocked Grammar Deck List */}
        {unlockedItems.length > 0 ? (
          <section aria-label="Unlocked grammar points" className="flex flex-col gap-2.5">
            <div className="flex items-center justify-between gap-2 px-1">
              <span className="font-label text-label-md text-ink">
                Unlocked up to {currentTrackLevel}
              </span>
              <span className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-2.5 py-0.5 rounded-full tabular-nums">
                {unlockedItems.length}
              </span>
            </div>
            <ul className="flex flex-col gap-2.5">
              {unlockedItems.map((item) => (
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
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="font-title text-title-lg text-ink">{item.title}</span>
                        <span className="font-label text-label-sm bg-surface-2 text-ink-2 px-2 py-0.5 rounded-full">
                          {item.level}
                        </span>
                      </div>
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
          </section>
        ) : lockedItems.length === 0 ? (
          <div className="bg-surface border border-line rounded-3xl p-6 text-center flex flex-col items-center gap-2">
            <span className="material-symbols-outlined text-ink-2 text-[28px]" aria-hidden="true">
              search_off
            </span>
            <p className="font-body text-body-md text-ink-2">
              No grammar points match &ldquo;{query}&rdquo;.
            </p>
          </div>
        ) : null}

        {/* Locked Higher-Level Grammar Points */}
        {lockedItems.length > 0 && (
          <section aria-label="Locked higher-level grammar points" className="flex flex-col gap-2.5 pt-2">
            <div className="flex items-center justify-between gap-2 px-1">
              <div className="flex items-center gap-1.5">
                <span className="material-symbols-outlined text-ink-2 text-[18px]" aria-hidden="true">
                  lock
                </span>
                <span className="font-label text-label-md text-ink-2">
                  Locked Higher Levels ({lockedItems.length})
                </span>
              </div>
              <button
                type="button"
                onClick={() => navigate('roadmap')}
                className="font-label text-label-sm text-primary underline cursor-pointer"
              >
                Open Roadmap
              </button>
            </div>

            <ul className="flex flex-col gap-2">
              {lockedItems.map((item) => (
                <li
                  key={item.id}
                  aria-disabled="true"
                  className="bg-surface/70 border border-line rounded-3xl p-4 flex items-center justify-between gap-3 opacity-75 select-none cursor-not-allowed"
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <span
                      className="material-symbols-outlined text-ink-2 text-[20px] shrink-0"
                      aria-hidden="true"
                    >
                      lock
                    </span>
                    <div className="flex flex-col gap-0.5 min-w-0">
                      <span className="font-title text-title-md text-ink truncate">
                        {item.title}
                      </span>
                      <span className="font-body text-body-sm text-ink-2 truncate">
                        {item.meaningShort}
                      </span>
                    </div>
                  </div>
                  <span className="font-label text-label-sm bg-surface-2 text-ink-2 px-2.5 py-1 rounded-full shrink-0 whitespace-nowrap">
                    🔒 Requires {item.level}
                  </span>
                </li>
              ))}
            </ul>
          </section>
        )}
      </main>
    </div>
  );
}

