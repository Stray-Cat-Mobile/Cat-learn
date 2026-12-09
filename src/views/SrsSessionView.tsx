import { useEffect, useState } from 'react';
import { useApp } from '../context/AppContext';
import { SRS_ITEMS_BY_TRACK, TRACK_META } from '../data/tracksData';
import { getIntervalLabels, type SrsRating } from '../utils/srsEngine';
import { speakUtterance } from '../utils/speech';

export function SrsSessionView() {
  const {
    activeTrack,
    grammarPoints,
    srsMultiplier,
    goBack,
    navigate,
    voicePreset,
    recordSrsReview,
    incrementReviewsCompleted,
    addXp,
    haptic,
    showToast,
  } = useApp();

  const meta = TRACK_META[activeTrack];
  const items = SRS_ITEMS_BY_TRACK[activeTrack];

  const [idx, setIdx] = useState(0);
  const [answer, setAnswer] = useState(items[0]?.blank || '');
  const [checkedResult, setCheckedResult] = useState<'idle' | 'correct' | 'wrong'>('idle');
  const [showInfo, setShowInfo] = useState(false);
  const [sessionDone, setSessionDone] = useState(false);
  const [correctCount, setCorrectCount] = useState(0);

  useEffect(() => {
    setIdx(0);
    setAnswer(items[0]?.blank || '');
    setCheckedResult('idle');
    setSessionDone(false);
    setCorrectCount(0);
  }, [activeTrack, items]);

  const currentItem = items[idx] || items[0];
  const currentGrammar = grammarPoints.find((g) => g.id === currentItem.grammarId);
  const intervals = getIntervalLabels(currentGrammar?.srsStageNum ?? 4, srsMultiplier);
  const progressPct = Math.round(((idx + 1) / items.length) * 100);

  const handleCheck = () => {
    if (!answer.trim()) {
      haptic('warning');
      showToast('Enter your answer before checking');
      return;
    }
    const ok = answer.trim().toLowerCase() === currentItem.blank.toLowerCase();
    setCheckedResult(ok ? 'correct' : 'wrong');
    haptic(ok ? 'success' : 'error');
    if (ok) {
      setCorrectCount((c) => c + 1);
    }
  };

  const handleRate = (rating: SrsRating) => {
    haptic(rating === 'Again' ? 'warning' : 'success');
    const updated = recordSrsReview(currentItem.grammarId, rating);
    incrementReviewsCompleted();
    addXp(rating === 'Again' ? 5 : 15);

    if (idx + 1 >= items.length) {
      setSessionDone(true);
      showToast('SRS session complete! Progress saved');
      return;
    }
    if (updated) {
      showToast(`Scheduled in ${updated.nextDueLabel} (${updated.srsStage})`);
    }
    const nextIdx = idx + 1;
    setIdx(nextIdx);
    setAnswer('');
    setCheckedResult('idle');
    setShowInfo(false);
  };

  const handleRestart = () => {
    haptic('light');
    setIdx(0);
    setAnswer('');
    setCheckedResult('idle');
    setSessionDone(false);
    setCorrectCount(0);
  };

  return (
    <div className="flex flex-col min-h-[100dvh]">
      {/* Focused iOS Task Header */}
      <header className="sticky top-0 z-20 ios-glass-header ios-safe-top px-4 md:px-6 pb-3 border-b border-line/50 flex items-center justify-between gap-3">
        <button
          type="button"
          onClick={goBack}
          aria-label="Exit review session"
          className="inline-flex items-center justify-center w-10 h-10 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft transition-colors shrink-0 cursor-pointer ios-press"
        >
          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">close</span>
        </button>

        <div className="flex-1 flex flex-col gap-1 max-w-md">
          <div className="flex items-center justify-between gap-2">
            <span className="font-label text-label-sm text-ink-2">{meta.srsSessionTitle}</span>
            <span className="font-label text-label-md text-ink tabular-nums">
              {sessionDone ? `${items.length} / ${items.length}` : `${idx + 1} / ${items.length}`}
            </span>
          </div>
          <div className="w-full h-2.5 bg-surface-2 rounded-full overflow-hidden border border-line">
            <div
              className="h-full bg-primary rounded-full transition-all duration-200"
              style={{ width: sessionDone ? '100%' : `${progressPct}%` }}
            />
          </div>
        </div>

        <button
          type="button"
          aria-label="Grammar info"
          onClick={() => setShowInfo((v) => !v)}
          className={`inline-flex items-center justify-center w-10 h-10 rounded-full border transition-colors shrink-0 cursor-pointer ios-press ${
            showInfo
              ? 'bg-primary text-on-primary border-primary'
              : 'bg-surface border-line text-ink hover:bg-primary-soft'
          }`}
        >
          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">info</span>
        </button>
      </header>

      <main className="px-4 md:px-6 pt-4 pb-6 ios-safe-bottom flex-1 flex flex-col justify-between gap-5 max-w-2xl w-full mx-auto">
        {sessionDone ? (
          <article className="bg-surface border border-line rounded-3xl p-6 shadow-sm flex flex-col items-center text-center gap-4 my-auto">
            <div className="w-14 h-14 rounded-full bg-secondary text-on-secondary flex items-center justify-center">
              <span className="material-symbols-outlined text-[28px]" aria-hidden="true">celebration</span>
            </div>
            <h2 className="font-headline text-headline-md text-ink">SRS Session Complete!</h2>
            <p className="font-body text-body-md text-ink-2 text-pretty">
              You reviewed all {items.length} {meta.levelBadge} grammar items in this queue ({correctCount} verified).
              SRS stages and retention stats have been updated.
            </p>
            <div className="flex items-center gap-3 w-full max-w-xs">
              <button
                type="button"
                onClick={handleRestart}
                className="flex-1 py-3 px-4 rounded-full bg-primary text-on-primary font-label text-label-lg hover:opacity-95 cursor-pointer ios-press"
              >
                Review Again
              </button>
              <button
                type="button"
                onClick={() => navigate('review')}
                className="flex-1 py-3 px-4 rounded-full bg-surface-2 text-on-surface-2 font-label text-label-lg hover:bg-primary-soft cursor-pointer ios-press"
              >
                Done
              </button>
            </div>
          </article>
        ) : (
          <>
            <div className="flex flex-col gap-4">
              {/* Prompt Card */}
              <article className="bg-surface border border-line rounded-3xl p-5 shadow-sm flex flex-col gap-4">
                <div className="flex items-center justify-between gap-2">
                  <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full">
                    {currentGrammar?.srsStage || currentItem.stage}
                  </span>
                  <button
                    type="button"
                    onClick={() => {
                      speakUtterance(currentItem.speech, meta.langCode, voicePreset);
                      showToast(`Playing ${meta.langCode} audio…`);
                    }}
                    aria-label="Play sentence audio"
                    className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-surface-2 text-on-surface-2 hover:bg-primary-soft transition-colors cursor-pointer ios-press"
                  >
                    <span className="material-symbols-outlined text-[18px]" aria-hidden="true">volume_up</span>
                    <span className="font-label text-label-sm">Listen</span>
                  </button>
                </div>

                <div className="flex flex-col gap-3">
                  <p className="font-headline text-headline-md text-ink leading-relaxed">
                    {currentItem.before}
                    <span className="inline-block px-3 py-0.5 mx-1 rounded-lg bg-primary-soft text-on-primary-soft border border-primary">
                      {checkedResult === 'idle' && !answer ? '＿＿＿' : answer || currentItem.blank}
                    </span>
                    {currentItem.after}
                  </p>
                  <p className="font-body text-body-md text-ink-2 text-pretty">
                    {currentItem.en}
                  </p>
                </div>

                <div className="bg-surface-2 rounded-2xl p-3 flex items-start gap-2.5">
                  <span className="material-symbols-outlined text-ink-2 text-[18px] mt-0.5 shrink-0" aria-hidden="true">
                    lightbulb
                  </span>
                  <div className="flex flex-col gap-0.5">
                    <span className="font-label text-label-sm text-ink">Nuance Hint</span>
                    <span className="font-body text-body-sm text-ink-2">{currentItem.hint}</span>
                  </div>
                </div>

                {showInfo && (
                  <div className="bg-primary-soft/60 border border-primary-soft rounded-2xl p-3 flex items-center justify-between gap-3">
                    <span className="font-body text-body-sm text-ink">
                      Expected pattern: <strong>{currentItem.blank}</strong>
                    </span>
                    <button
                      type="button"
                      onClick={() => navigate('grammar-point', currentItem.grammarId)}
                      className="font-label text-label-sm text-primary underline shrink-0 cursor-pointer"
                    >
                      Open Grammar Page
                    </button>
                  </div>
                )}
              </article>

              {/* Answer Input */}
              <section aria-label="Type your answer" className="flex flex-col gap-2">
                <div className="flex items-center justify-between gap-2">
                  <label htmlFor="srs-answer" className="font-label text-label-md text-ink-2">
                    {meta.srsInputLabel}
                  </label>
                  {answer && (
                    <button
                      type="button"
                      onClick={() => {
                        setAnswer('');
                        setCheckedResult('idle');
                      }}
                      className="font-label text-label-sm text-primary cursor-pointer"
                    >
                      Clear
                    </button>
                  )}
                </div>
                <div className="flex items-center gap-2">
                  <input
                    id="srs-answer"
                    type="text"
                    value={answer}
                    onChange={(e) => {
                      setAnswer(e.target.value);
                      if (checkedResult !== 'idle') setCheckedResult('idle');
                    }}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter') handleCheck();
                    }}
                    placeholder={`Type ${currentItem.blank}...`}
                    className="flex-1 bg-surface border-2 border-primary rounded-2xl px-4 py-3 font-title text-title-lg text-ink focus:outline-none focus:ring-2 focus:ring-primary"
                  />
                  <button
                    type="button"
                    onClick={handleCheck}
                    aria-label="Check answer"
                    className="w-12 h-12 rounded-full bg-primary text-on-primary flex items-center justify-center shadow-sm hover:opacity-95 shrink-0 cursor-pointer ios-press"
                  >
                    <span className="material-symbols-outlined text-[22px]" aria-hidden="true">check</span>
                  </button>
                </div>
              </section>

              {/* Quick Feedback Banner */}
              {checkedResult !== 'idle' && (
                <div
                  className={`rounded-2xl p-4 flex items-center justify-between gap-3 shadow-sm ${
                    checkedResult === 'correct'
                      ? 'bg-success text-on-success'
                      : 'bg-danger text-on-danger'
                  }`}
                >
                  <div className="flex items-center gap-3">
                    <span className="material-symbols-outlined text-[24px]" aria-hidden="true">
                      {checkedResult === 'correct' ? 'check_circle' : 'error'}
                    </span>
                    <div className="flex flex-col">
                      <span className="font-title text-title-md">
                        {checkedResult === 'correct' ? 'Correct!' : `Expected: ${currentItem.blank}`}
                      </span>
                      <span className="font-body text-body-sm opacity-95">
                        {checkedResult === 'correct'
                          ? 'Rate below to advance SRS stage'
                          : 'Try again or rate recall below'}
                      </span>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => navigate('grammar-point', currentItem.grammarId)}
                    className="font-label text-label-md bg-surface text-ink px-3 py-1.5 rounded-full shrink-0 cursor-pointer ios-press"
                  >
                    Details
                  </button>
                </div>
              )}
            </div>

            {/* SRS Grading Actions (dynamic multiplier intervals) */}
            <section aria-label="Rate recall difficulty" className="flex flex-col gap-2 pt-3">
              <span className="font-label text-label-sm text-ink-2 text-center">
                Rate recall · Interval Multiplier {srsMultiplier}
              </span>
              <div className="grid grid-cols-4 gap-2">
                <button
                  type="button"
                  onClick={() => handleRate('Again')}
                  className="bg-surface border border-line rounded-2xl py-3 px-1 flex flex-col items-center gap-0.5 hover:border-danger transition-colors cursor-pointer ios-press"
                >
                  <span className="font-label text-label-md text-danger">Again</span>
                  <span className="font-label text-label-sm text-ink-2 tabular-nums">{intervals.Again}</span>
                </button>
                <button
                  type="button"
                  onClick={() => handleRate('Hard')}
                  className="bg-surface border border-line rounded-2xl py-3 px-1 flex flex-col items-center gap-0.5 hover:border-warning transition-colors cursor-pointer ios-press"
                >
                  <span className="font-label text-label-md text-ink">Hard</span>
                  <span className="font-label text-label-sm text-ink-2 tabular-nums">{intervals.Hard}</span>
                </button>
                <button
                  type="button"
                  onClick={() => handleRate('Good')}
                  className="bg-primary text-on-primary rounded-2xl py-3 px-1 flex flex-col items-center gap-0.5 shadow-sm hover:opacity-95 cursor-pointer ios-press"
                >
                  <span className="font-label text-label-md">Good</span>
                  <span className="font-label text-label-sm tabular-nums">{intervals.Good}</span>
                </button>
                <button
                  type="button"
                  onClick={() => handleRate('Easy')}
                  className="bg-surface border border-line rounded-2xl py-3 px-1 flex flex-col items-center gap-0.5 hover:border-success transition-colors cursor-pointer ios-press"
                >
                  <span className="font-label text-label-md text-success">Easy</span>
                  <span className="font-label text-label-sm text-ink-2 tabular-nums">{intervals.Easy}</span>
                </button>
              </div>
            </section>
          </>
        )}
      </main>
    </div>
  );
}
