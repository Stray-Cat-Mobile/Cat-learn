import { SubPageHeader } from '../components/AppBar';
import { useApp } from '../context/AppContext';

export function SavedGrammarView() {
  const {
    grammarPoints,
    savedGrammarIds,
    isGrammarUnlocked,
    toggleSavedGrammar,
    setFlashcardSourceMode,
    haptic,
    navigate,
    showToast,
  } = useApp();

  const savedItems = grammarPoints.filter((g) => savedGrammarIds.includes(g.id));
  const unlockedSavedItems = savedItems.filter((g) => isGrammarUnlocked(g));

  const handleCramSaved = () => {
    haptic('medium');
    if (unlockedSavedItems.length === 0) {
      showToast('Bookmark an unlocked grammar point to cram');
      return;
    }
    setFlashcardSourceMode('saved');
    navigate('flashcards');
  };

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title={`Saved Grammar (${savedItems.length})`}
        subtitle="Bookmarked points across tracks"
        rightSlot={
          <button
            type="button"
            onClick={handleCramSaved}
            className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-primary text-on-primary shadow-sm hover:opacity-95 cursor-pointer shrink-0 ios-press"
          >
            <span className="material-symbols-outlined text-[16px]" aria-hidden="true">
              play_arrow
            </span>
            <span className="font-label text-label-md">Cram</span>
          </button>
        }
      />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-4 max-w-3xl w-full mx-auto">
        {/* Summary Banner */}
        <article className="bg-surface-2 border border-line rounded-3xl p-4 flex items-center justify-between gap-3">
          <div className="flex flex-col gap-0.5">
            <span className="font-title text-title-md text-ink">
              Bookmarked for Quick Review
            </span>
            <span className="font-body text-body-sm text-ink-2">
              Tap any unlocked grammar point to inspect nuance, or hit Cram to drill them as flashcards.
            </span>
          </div>
          <div className="w-10 h-10 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0">
            <span
              className="material-symbols-outlined material-symbols-filled text-[20px]"
              aria-hidden="true"
            >
              bookmark
            </span>
          </div>
        </article>

        {/* Saved List */}
        {savedItems.length > 0 ? (
          <ul className="flex flex-col gap-2.5">
            {savedItems.map((gp) => {
              const unlocked = isGrammarUnlocked(gp);
              return (
                <li
                  key={gp.id}
                  className={`bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-start justify-between gap-3 transition-colors ${
                    unlocked ? 'hover:border-primary' : 'opacity-75'
                  }`}
                >
                  <button
                    type="button"
                    onClick={() => {
                      haptic('selection');
                      navigate('grammar-point', gp.id);
                    }}
                    className="flex-1 text-left flex flex-col gap-1 min-w-0 cursor-pointer ios-press"
                  >
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="font-title text-title-lg text-ink">{gp.title}</span>
                      {unlocked ? (
                        <span
                          className={`font-label text-label-sm px-2.5 py-0.5 rounded-full ${
                            gp.status === 'mastered'
                              ? 'bg-success text-on-success'
                              : gp.srsStageNum >= 7
                                ? 'bg-secondary text-on-secondary'
                                : 'bg-primary-soft text-on-primary-soft'
                          }`}
                        >
                          {gp.srsStage}
                        </span>
                      ) : (
                        <span className="font-label text-label-sm bg-surface-2 text-ink-2 px-2.5 py-0.5 rounded-full">
                          🔒 Requires {gp.level}
                        </span>
                      )}
                    </div>
                    <p className="font-body text-body-sm text-ink-2 text-pretty">
                      {gp.meaningShort}
                    </p>
                  </button>
                <button
                  type="button"
                  aria-label={`Remove ${gp.title} from saved grammar`}
                  onClick={() => {
                    haptic('light');
                    toggleSavedGrammar(gp.id);
                    showToast('Removed from Saved');
                  }}
                  className="p-1.5 rounded-full hover:bg-surface-2 text-primary shrink-0 cursor-pointer ios-press"
                >
                  <span
                    className="material-symbols-outlined material-symbols-filled text-[22px]"
                    aria-hidden="true"
                  >
                    bookmark
                  </span>
                </button>
                </li>
              );
            })}
          </ul>
        ) : (
          <div className="bg-surface border border-line rounded-3xl p-6 text-center flex flex-col items-center gap-3">
            <span className="material-symbols-outlined text-ink-2 text-[32px]" aria-hidden="true">
              bookmark_border
            </span>
            <p className="font-body text-body-md text-ink-2">
              No saved grammar points yet. Bookmark any point from the Grammar Deck!
            </p>
            <button
              type="button"
              onClick={() => navigate('grammar-list')}
              className="px-4 py-2 rounded-full bg-primary text-on-primary font-label text-label-md cursor-pointer ios-press"
            >
              Browse Grammar Deck
            </button>
          </div>
        )}
      </main>
    </div>
  );
}
