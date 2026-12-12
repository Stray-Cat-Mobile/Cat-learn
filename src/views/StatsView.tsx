import { MainAppBar } from '../components/AppBar';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import { calculateRetentionBreakdown } from '../utils/srsEngine';

export function StatsView() {
  const {
    activeTrack,
    curriculum,
    grammarPoints,
    navigate,
    reviewsCompletedToday,
    xpEarned,
    isFreshStart,
    streakDays,
  } = useApp();
  const meta = curriculum.trackMeta[activeTrack];

  const trackGrammar = grammarPoints.filter((g) => g.track === activeTrack);
  const breakdown = calculateRetentionBreakdown(trackGrammar);

  const pendingNum = isFreshStart
    ? breakdown.pendingCount
    : Math.max(0, Number(meta.statsPending) - Math.max(0, reviewsCompletedToday - 18));
  const learnedLabel = isFreshStart
    ? `${breakdown.masteredCount} of ${trackGrammar.length} grammar points learned`
    : meta.statsLearned;
  const passedLabel = isFreshStart ? String(breakdown.masteredCount) : meta.statsPassed;

  // SVG Donut ring circumference for r=48 is ~301.59
  const circ = 2 * Math.PI * 48;
  const masteredArc = breakdown.masteredPct > 0 ? Math.max(12, (breakdown.masteredPct / 100) * circ - 6) : 0;
  const learningArc = breakdown.learningPct > 0 ? Math.max(10, (breakdown.learningPct / 100) * circ - 6) : 0;
  const newArc = breakdown.newPct > 0 ? Math.max(6, (breakdown.newPct / 100) * circ - 6) : 0;
  const learningOffset = -(masteredArc > 0 ? masteredArc + 7 : 0);
  const newOffset = -((masteredArc > 0 ? masteredArc + 7 : 0) + (learningArc > 0 ? learningArc + 7 : 0));

  return (
    <div className="flex flex-col">
      <MainAppBar title="Stats" />

      <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
        <TrackSwitcher ariaLabel="Stats language track" />

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
          {/* Left column: Mastery Status Card + Stat Tiles */}
          <div className="lg:col-span-6 flex flex-col gap-6">
            {/* 1. Status Card */}
            <section aria-label="Path Mastery">
              <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-3">
                <header className="flex items-start justify-between gap-3">
                  <div className="flex flex-col gap-1">
                    <span className="font-label text-label-sm text-primary">{meta.statsPathLabel}</span>
                    <h2 className="font-headline text-headline-md text-ink">{meta.statsPathTitle}</h2>
                    <p className="font-body text-body-sm text-ink-2">
                      {reviewsCompletedToday} reviews completed today · {xpEarned} XP
                    </p>
                  </div>
                  <button
                    type="button"
                    onClick={() => navigate('srs-session')}
                    className="font-label text-label-md bg-primary-soft text-on-primary-soft hover:bg-surface-2 px-3 py-1.5 rounded-full shrink-0 transition-colors cursor-pointer ios-press"
                  >
                    Review SRS
                  </button>
                </header>

                <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1">
                  <span className="font-title text-title-lg text-ink tabular-nums">
                    {learnedLabel}
                  </span>
                </div>

                <div className="grid grid-cols-2 gap-2">
                  <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1">
                    <span className="font-label text-label-sm text-ink-2">Passed</span>
                    <span className="font-headline text-headline-sm text-ink tabular-nums">{passedLabel}</span>
                  </div>
                  <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1">
                    <span className="font-label text-label-sm text-ink-2">Pending</span>
                    <span className="font-headline text-headline-sm text-on-surface-2 tabular-nums">{pendingNum}</span>
                  </div>
                </div>
              </article>
            </section>

            {/* 2. Stat Tiles */}
            <section aria-label="Key metrics">
              <div className="grid grid-cols-3 gap-2 items-stretch">
                <article className="bg-surface border border-line rounded-2xl p-3 shadow-sm flex flex-col justify-between gap-1 h-full">
                  <span className="font-label text-label-sm text-ink-2">Reviews Due</span>
                  <span className="font-headline text-headline-md text-ink tabular-nums">{pendingNum}</span>
                  <div className="flex flex-col gap-0.5">
                    <span className="font-label text-label-sm text-primary tabular-nums">
                      {reviewsCompletedToday} done today
                    </span>
                    <span className="font-body text-body-sm text-ink-2">of 250 daily cap</span>
                  </div>
                </article>

                <article className="bg-surface border border-line rounded-2xl p-3 shadow-sm flex flex-col justify-between gap-1 h-full">
                  <span className="font-label text-label-sm text-ink-2">Streak</span>
                  <span className="font-headline text-headline-md text-ink tabular-nums">{streakDays}d</span>
                  <div className="flex flex-col gap-0.5">
                    <span className="font-label text-label-sm text-success tabular-nums">
                      {isFreshStart ? (streakDays === 0 ? 'Start today!' : 'Active streak') : '+1d vs last streak'}
                    </span>
                    <span className="font-body text-body-sm text-ink-2">of 30d goal</span>
                  </div>
                </article>

                <article className="bg-surface border border-line rounded-2xl p-3 shadow-sm flex flex-col justify-between gap-1 h-full">
                  <span className="font-label text-label-sm text-ink-2">Retention Rate</span>
                  <span className="font-headline text-headline-md text-ink tabular-nums">
                    {breakdown.retentionPct.toFixed(1)}%
                  </span>
                  <div className="flex flex-col gap-0.5">
                    <span className="font-label text-label-sm text-success tabular-nums">
                      {isFreshStart ? 'Fresh baseline' : '+2.1% vs last week'}
                    </span>
                    <span className="font-body text-body-sm text-ink-2">of 85.0% target</span>
                  </div>
                </article>
              </div>
            </section>
          </div>

          {/* Right column: Retention by SRS Stage Donut Chart */}
          <section aria-label="Retention by SRS Stage" className="lg:col-span-6">
            <article className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-4">
              <header className="flex items-center justify-between gap-2">
                <div>
                  <h2 className="font-headline text-headline-sm text-ink">Retention by SRS Stage</h2>
                  <p className="font-body text-body-sm text-ink-2">Live {meta.levelBadge} breakdown</p>
                </div>
                <span className="font-label text-label-sm bg-secondary text-on-secondary px-3 py-1 rounded-full tabular-nums">
                  {isFreshStart ? `${breakdown.masteredPct}%` : '+2.1%'}
                </span>
              </header>

              <div className="flex flex-col items-center gap-3 py-2">
                <div className="relative w-44 h-44 flex items-center justify-center">
                  <svg viewBox="0 0 120 120" className="w-full h-full -rotate-90" aria-hidden="true">
                    <circle cx="60" cy="60" r="48" fill="none" stroke="var(--bp-surface-2)" strokeWidth="12" />
                    {masteredArc > 0 && (
                      <circle
                        cx="60"
                        cy="60"
                        r="48"
                        fill="none"
                        stroke="var(--bp-primary)"
                        strokeWidth="12"
                        strokeDasharray={`${masteredArc} ${circ}`}
                        strokeLinecap="round"
                      />
                    )}
                    {learningArc > 0 && (
                      <circle
                        cx="60"
                        cy="60"
                        r="48"
                        fill="none"
                        stroke="var(--bp-secondary)"
                        strokeWidth="12"
                        strokeDasharray={`${learningArc} ${circ}`}
                        strokeDashoffset={learningOffset}
                        strokeLinecap="round"
                      />
                    )}
                    {newArc > 0 && (
                      <circle
                        cx="60"
                        cy="60"
                        r="48"
                        fill="none"
                        stroke="var(--bp-tertiary)"
                        strokeWidth="12"
                        strokeDasharray={`${newArc} ${circ}`}
                        strokeDashoffset={newOffset}
                        strokeLinecap="round"
                      />
                    )}
                  </svg>
                  <div className="absolute inset-0 flex flex-col items-center justify-center text-center">
                    <span className="font-display text-display-lg-mobile text-ink tabular-nums">
                      {breakdown.retentionPct.toFixed(1)}%
                    </span>
                    <span className="font-label text-label-sm text-ink-2">Retention</span>
                  </div>
                </div>
                <p className="font-body text-body-sm text-success text-center">
                  {breakdown.totalReviews.toLocaleString()} total deck reviews logged
                </p>
              </div>

              <ul className="flex flex-col gap-2 pt-3 border-t border-line">
                <li className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-2">
                    <span className="w-3 h-3 rounded-full bg-primary shrink-0" aria-hidden="true" />
                    <span className="font-body text-body-md text-ink">Mastered Stages 6–10</span>
                  </div>
                  <span className="font-label text-label-md text-ink-2 tabular-nums">
                    {breakdown.masteredPct}%
                  </span>
                </li>
                <li className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-2">
                    <span className="w-3 h-3 rounded-full bg-secondary shrink-0" aria-hidden="true" />
                    <span className="font-body text-body-md text-ink">Learning Stages 2–5</span>
                  </div>
                  <span className="font-label text-label-md text-ink-2 tabular-nums">
                    {breakdown.learningPct}%
                  </span>
                </li>
                <li className="flex items-center justify-between gap-3">
                  <div className="flex items-center gap-2">
                    <span className="w-3 h-3 rounded-full bg-tertiary shrink-0" aria-hidden="true" />
                    <span className="font-body text-body-md text-ink">New Stage 1</span>
                  </div>
                  <span className="font-label text-label-md text-ink-2 tabular-nums">
                    {breakdown.newPct}%
                  </span>
                </li>
              </ul>
            </article>
          </section>
        </div>
      </main>
    </div>
  );
}
