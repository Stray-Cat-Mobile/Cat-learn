import { MainAppBar } from '../components/AppBar';
import { useApp } from '../context/AppContext';
import { normalizeTrackLevel } from '../utils/levelRoadmap';
import { speakUtterance } from '../utils/speech';

export function GrammarPointView() {
  const {
    curriculum,
    selectedGrammar,
    currentLevelByTrack,
    isGrammarUnlocked,
    savedGrammarIds,
    toggleSavedGrammar,
    voicePreset,
    streakDays,
    haptic,
    navigate,
    showToast,
  } = useApp();

  const meta = curriculum.trackMeta[selectedGrammar.track];
  const isSaved = savedGrammarIds.includes(selectedGrammar.id);
  const isUnlocked = isGrammarUnlocked(selectedGrammar);
  const currentLevel = normalizeTrackLevel(
    selectedGrammar.track,
    currentLevelByTrack[selectedGrammar.track]
  );

  const handleFavorite = () => {
    if (!isUnlocked) return;
    haptic('light');
    const added = toggleSavedGrammar(selectedGrammar.id);
    showToast(added ? 'Saved to bookmarks' : 'Removed from Saved');
  };

  const handlePlayAudio = (text: string) => {
    if (!isUnlocked) return;
    haptic('selection');
    speakUtterance(text, meta.langCode, voicePreset);
    showToast(`Playing ${meta.langCode} audio…`);
  };

  const handleShare = async () => {
    haptic('light');
    const shareText = `${selectedGrammar.title} (${selectedGrammar.level}) — ${selectedGrammar.nuance}`;
    try {
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(shareText);
      }
    } catch {
      // clipboard optional
    }
    showToast('Grammar link copied');
  };

  return (
    <div className="flex flex-col">
      <MainAppBar title="Grammar Point" showBack />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
        {!isUnlocked && (
          <div
            role="status"
            className="bg-surface-2 border border-primary/50 rounded-3xl p-4 flex items-center justify-between gap-3 flex-wrap shadow-sm"
          >
            <div className="flex items-center gap-3 min-w-0">
              <div className="w-10 h-10 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0">
                <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                  lock
                </span>
              </div>
              <div className="flex flex-col gap-0.5 min-w-0">
                <span className="font-title text-title-md text-ink">
                  Requires {selectedGrammar.level} — currently at {currentLevel}
                </span>
                <span className="font-body text-body-sm text-ink-2 text-pretty">
                  Study and review controls are locked until you unlock {selectedGrammar.level} in your Roadmap.
                </span>
              </div>
            </div>
            <button
              type="button"
              onClick={() => navigate('roadmap')}
              className="px-4 py-2 rounded-full bg-primary text-on-primary font-label text-label-md shrink-0 cursor-pointer ios-press"
            >
              Open Roadmap
            </button>
          </div>
        )}

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* Left column: Detail Header & Properties */}
          <div className="lg:col-span-5 flex flex-col gap-6">
            {/* 1. Detail Header */}
            <section aria-label="Grammar Point Header">
              <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-4">
                <div className="flex flex-col gap-1">
                  <span className="font-label text-label-md text-primary">
                    {selectedGrammar.badge}
                  </span>
                  <h2 className="font-display text-display-lg-mobile text-ink text-balance">
                    {selectedGrammar.title}
                  </h2>
                </div>

                <div className="flex items-center gap-2 flex-wrap">
                  <button
                    type="button"
                    disabled={!isUnlocked}
                    aria-label="Save grammar point"
                    aria-pressed={isSaved}
                    onClick={handleFavorite}
                    className={`inline-flex items-center justify-center w-10 h-10 rounded-full bg-surface border border-line hover:bg-primary-soft transition-colors cursor-pointer ios-press disabled:opacity-40 disabled:cursor-not-allowed ${
                      isSaved ? 'text-primary' : 'text-ink'
                    }`}
                  >
                    <span
                      className={`material-symbols-outlined text-[20px] ${
                        isSaved ? 'material-symbols-filled' : ''
                      }`}
                      aria-hidden="true"
                    >
                      favorite
                    </span>
                  </button>
                  <button
                    type="button"
                    disabled={!isUnlocked}
                    aria-label="Play audio"
                    onClick={() =>
                      handlePlayAudio(selectedGrammar.examples[0] || selectedGrammar.title)
                    }
                    className="inline-flex items-center justify-center w-10 h-10 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft transition-colors cursor-pointer ios-press disabled:opacity-40 disabled:cursor-not-allowed"
                  >
                    <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                      volume_up
                    </span>
                  </button>
                  <button
                    type="button"
                    aria-label="Share grammar point"
                    onClick={() => void handleShare()}
                    className="inline-flex items-center justify-center w-10 h-10 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft transition-colors cursor-pointer ios-press"
                  >
                    <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                      share
                    </span>
                  </button>
                  <button
                    type="button"
                    disabled={!isUnlocked}
                    onClick={() => {
                      if (!isUnlocked) return;
                      haptic('medium');
                      navigate('srs-session');
                    }}
                    className="ml-auto inline-flex items-center gap-1.5 px-4 h-10 rounded-full bg-primary text-on-primary font-label text-label-md hover:opacity-95 transition-opacity cursor-pointer ios-press disabled:opacity-40 disabled:cursor-not-allowed"
                  >
                    <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                      {isUnlocked ? 'play_arrow' : 'lock'}
                    </span>
                    <span>{isUnlocked ? 'Practice' : 'Locked'}</span>
                  </button>
                </div>

                <div className="grid grid-cols-3 gap-2 pt-3 border-t border-line">
                  <div className="flex flex-col gap-0.5">
                    <span className="font-headline text-headline-sm text-ink tabular-nums">
                      {selectedGrammar.reviewsCount}
                    </span>
                    <span className="font-label text-label-sm text-ink-2">Reviews</span>
                  </div>
                  <div className="flex flex-col gap-0.5">
                    <span className="font-headline text-headline-sm text-ink tabular-nums">
                      {streakDays}
                    </span>
                    <span className="font-label text-label-sm text-ink-2">Streak</span>
                  </div>
                  <div className="flex flex-col gap-0.5">
                    <span className="font-headline text-headline-sm text-primary tabular-nums">
                      {selectedGrammar.retention}
                    </span>
                    <span className="font-label text-label-sm text-ink-2">Retention</span>
                  </div>
                </div>
              </article>
            </section>

            {/* 2. Property List */}
            <section aria-label="Grammar Properties" className="flex flex-col gap-3">
              <h2 className="font-headline text-headline-sm text-ink">Grammar Properties</h2>
              <dl className="bg-surface border border-line rounded-3xl divide-y divide-line shadow-sm">
                <div className="p-4 flex flex-col gap-0.5">
                  <dt className="font-label text-label-sm text-ink-2">Exam Level</dt>
                  <dd className="font-title text-title-md text-ink">{selectedGrammar.level}</dd>
                </div>
                <div className="p-4 flex flex-col gap-0.5">
                  <dt className="font-label text-label-sm text-ink-2">Structure</dt>
                  <dd className="font-title text-title-md text-ink">{selectedGrammar.pos}</dd>
                </div>
                <div className="p-4 flex flex-col gap-0.5">
                  <dt className="font-label text-label-sm text-ink-2">SRS Stage</dt>
                  <dd
                    className={`font-title text-title-md ${
                      selectedGrammar.status === 'mastered' ? 'text-success' : 'text-primary'
                    }`}
                  >
                    {selectedGrammar.srsStage}
                  </dd>
                </div>
                <div className="p-4 flex flex-col gap-0.5">
                  <dt className="font-label text-label-sm text-ink-2">Nuance</dt>
                  <dd className="font-title text-title-md text-ink">{selectedGrammar.nuance}</dd>
                </div>
                <div className="p-4 flex flex-col gap-0.5">
                  <dt className="font-label text-label-sm text-ink-2">Formality</dt>
                  <dd className="font-title text-title-md text-ink">{selectedGrammar.formality}</dd>
                </div>
              </dl>
            </section>
          </div>

          {/* Right column: Usage, Construction, and Examples */}
          <section
            aria-label="Usage, Construction, and Examples"
            className="lg:col-span-7 flex flex-col gap-4"
          >
            <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-4">
              <div className="flex flex-col gap-1.5">
                <h2 className="font-headline text-headline-sm text-ink">Usage and Nuance</h2>
                <p className="font-body text-body-md text-ink-2 text-pretty">
                  {selectedGrammar.usage}
                </p>
              </div>

              <div className="flex flex-col gap-1.5 pt-3 border-t border-line">
                <h2 className="font-headline text-headline-sm text-ink">Construction Rules</h2>
                <p className="font-body text-body-md text-ink-2 text-pretty">
                  {selectedGrammar.construction}
                </p>
              </div>

              <div className="flex flex-col gap-2 pt-3 border-t border-line">
                <h3 className="font-title text-title-md text-ink">Example Sentences</h3>
                <ul className="flex flex-col gap-2">
                  {selectedGrammar.examples.map((ex, idx) => (
                    <li key={idx}>
                      <button
                        type="button"
                        disabled={!isUnlocked}
                        onClick={() => handlePlayAudio(ex)}
                        className="w-full text-left bg-surface-2 hover:bg-primary-soft/60 rounded-2xl p-3 flex items-start gap-2.5 transition-colors cursor-pointer disabled:opacity-60 disabled:cursor-not-allowed"
                      >
                        <span
                          className="material-symbols-outlined text-primary text-[18px] mt-0.5 shrink-0"
                          aria-hidden="true"
                        >
                          {isUnlocked ? 'volume_up' : 'lock'}
                        </span>
                        <span className="font-body text-body-md text-ink">{ex}</span>
                      </button>
                    </li>
                  ))}
                </ul>
              </div>
            </article>
          </section>
        </div>
      </main>
    </div>
  );
}

