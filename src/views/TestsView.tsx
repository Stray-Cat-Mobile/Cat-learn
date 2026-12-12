import { useEffect, useState } from 'react';
import { SubPageHeader } from '../components/AppBar';
import { TrackSwitcher } from '../components/TrackSwitcher';
import { useApp } from '../context/AppContext';
import type { QuizQuestion } from '../types';

interface ActiveQuiz {
  quizKey: string;
  title: string;
  isMock: boolean;
  questions: QuizQuestion[];
  startedAtMs: number;
}

export function TestsView() {
  const {
    activeTrack,
    currentTrackLevel,
    isItemLevelUnlocked,
    curriculum,
    customQuizzes,
    streakDays,
    addXp,
    addStudyHistory,
    recordQuizAttempt,
    haptic,
    showToast,
  } = useApp();
  const meta = curriculum.trackMeta[activeTrack];
  const baseQuizzes = curriculum.quizzesByTrack[activeTrack];
  const dailyFiltered = baseQuizzes.daily.filter((q) =>
    isItemLevelUnlocked(activeTrack, q.level)
  );
  const dailyQuestions = dailyFiltered.length > 0 ? dailyFiltered : baseQuizzes.daily;
  const miniFiltered = baseQuizzes.mini.filter((q) =>
    isItemLevelUnlocked(activeTrack, q.level)
  );
  const miniQuestions = miniFiltered.length > 0 ? miniFiltered : baseQuizzes.mini;
  const aiQuestions = (customQuizzes[activeTrack] || []).filter((q) =>
    isItemLevelUnlocked(activeTrack, q.level)
  );

  const [activeQuiz, setActiveQuiz] = useState<ActiveQuiz | null>(null);
  const [qIdx, setQIdx] = useState(0);
  const [score, setScore] = useState(0);
  const [selectedOpt, setSelectedOpt] = useState<number | null>(null);
  const [secsLeft, setSecsLeft] = useState(180);

  useEffect(() => {
    setActiveQuiz(null);
  }, [activeTrack, currentTrackLevel]);

  useEffect(() => {
    if (!activeQuiz || !activeQuiz.isMock) return;
    if (qIdx >= activeQuiz.questions.length) return;

    const timer = window.setInterval(() => {
      setSecsLeft((prev) => {
        if (prev <= 1) {
          setQIdx(activeQuiz.questions.length);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => window.clearInterval(timer);
  }, [activeQuiz, qIdx]);

  const startQuiz = (kind: 'daily' | 'mini' | 'mock' | 'verbs' | 'particles' | 'nuance' | 'ai') => {
    let title = `${meta.shortName} Daily Test`;
    let questions = dailyQuestions;
    let isMock = false;

    if (kind === 'mini') {
      title = `${meta.shortName} Mini Test`;
      questions = miniQuestions;
    } else if (kind === 'mock') {
      title = `${meta.shortName} Mock Exam`;
      questions = [...dailyQuestions, ...miniQuestions];
      isMock = true;
    } else if (kind === 'verbs') {
      title = 'Part 1 · Core Structures';
      questions = dailyQuestions;
    } else if (kind === 'particles') {
      title = 'Part 2 · Connectors & Clauses';
      questions = miniQuestions;
    } else if (kind === 'nuance') {
      title = 'Part 3 · Nuance & Usage';
      questions = dailyQuestions;
    } else if (kind === 'ai' && aiQuestions.length > 0) {
      title = `${meta.shortName} AI Mini Test`;
      questions = aiQuestions;
    }

    setActiveQuiz({ quizKey: kind, title, isMock, questions, startedAtMs: Date.now() });
    setQIdx(0);
    setScore(0);
    setSelectedOpt(null);
    setSecsLeft(180);
  };

  const formatTimer = (s: number) => {
    const m = Math.floor(s / 60);
    const rem = s % 60;
    return `${m < 10 ? '0' : ''}${m}:${rem < 10 ? '0' : ''}${rem}`;
  };

  const handleAnswer = (optIdx: number) => {
    if (!activeQuiz || selectedOpt !== null) return;
    setSelectedOpt(optIdx);
    const q = activeQuiz.questions[qIdx];
    if (optIdx === q.answer) {
      haptic('success');
      setScore((s) => s + 1);
    } else {
      haptic('error');
    }
  };

  const handleNext = () => {
    if (!activeQuiz) return;
    const nextIdx = qIdx + 1;
    if (nextIdx >= activeQuiz.questions.length) {
      const total = Math.max(1, activeQuiz.questions.length);
      const pct = Math.round((score / total) * 100);
      const durationSec = Math.max(1, Math.round((Date.now() - activeQuiz.startedAtMs) / 1000));
      addXp(50);
      addStudyHistory({
        track: activeTrack,
        title: activeQuiz.title,
        subtitle: `Score ${score}/${activeQuiz.questions.length} (${pct}%)`,
        xp: 50,
        kind: 'test',
      });
      recordQuizAttempt({
        track: activeTrack,
        quizKey: activeQuiz.quizKey,
        title: activeQuiz.title,
        score,
        total: activeQuiz.questions.length,
        pct,
        durationSec,
      });
      haptic('success');
      showToast('Test complete! +50 XP');
    } else {
      haptic('selection');
    }
    setQIdx(nextIdx);
    setSelectedOpt(null);
  };

  return (
    <div className="flex flex-col">
      <SubPageHeader
        title="Daily & Mini Tests"
        subtitle={`${currentTrackLevel} Practice & Section Checks`}
        rightSlot={
          <span className="font-label text-label-md bg-secondary text-on-secondary px-3 py-1 rounded-full tabular-nums">
            Day {streakDays}
          </span>
        }
      />

      {!activeQuiz ? (
        <main className="px-4 md:px-6 pt-4 flex flex-col gap-6">
          <TrackSwitcher ariaLabel="Test language track" />

          <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
            {/* 1. Daily Test Featured Card */}
            <section aria-label="Daily Test" className="lg:col-span-6">
              <article className="bg-inverse text-on-inverse rounded-3xl p-5 shadow-sm flex flex-col gap-4">
                <div className="flex items-start justify-between gap-3">
                  <div className="flex flex-col gap-1">
                    <span className="font-label text-label-sm bg-primary text-on-primary px-3 py-1 rounded-full w-fit">
                      Today&apos;s Challenge
                    </span>
                    <h2 className="font-headline text-headline-md mt-1">
                      {currentTrackLevel} Daily Test
                    </h2>
                    <p className="font-body text-body-sm opacity-90">{meta.dailyTestDesc}</p>
                  </div>
                  <div className="w-11 h-11 rounded-full bg-primary text-on-primary flex items-center justify-center shrink-0">
                    <span className="material-symbols-outlined text-[24px]" aria-hidden="true">quiz</span>
                  </div>
                </div>

                <div className="grid grid-cols-3 gap-2">
                  <div className="bg-surface text-ink rounded-2xl p-2.5 flex flex-col">
                    <span className="font-label text-label-sm text-ink-2">Questions</span>
                    <span className="font-title text-title-lg tabular-nums">
                      {dailyQuestions.length}
                    </span>
                  </div>
                  <div className="bg-surface text-ink rounded-2xl p-2.5 flex flex-col">
                    <span className="font-label text-label-sm text-ink-2">Best Score</span>
                    <span className="font-title text-title-lg text-success tabular-nums">90%</span>
                  </div>
                  <div className="bg-surface text-ink rounded-2xl p-2.5 flex flex-col">
                    <span className="font-label text-label-sm text-ink-2">Bonus</span>
                    <span className="font-title text-title-lg text-primary tabular-nums">+50 XP</span>
                  </div>
                </div>

                <button
                  type="button"
                  onClick={() => startQuiz('daily')}
                  className="w-full py-3 px-5 rounded-full bg-primary text-on-primary font-label text-label-lg hover:opacity-95 transition-opacity cursor-pointer"
                >
                  Start Daily Test
                </button>
              </article>
            </section>

            {/* Right column: Mini/Mock & Section Quizzes */}
            <div className="lg:col-span-6 flex flex-col gap-6">
              {/* 2. Mini Test & Timed Mock Exam */}
              <section aria-label="Mini Test and Mock Exam" className="flex flex-col gap-3">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="font-headline text-headline-sm text-ink">Mini &amp; Mock Tests</h2>
                  <span className="font-label text-label-sm text-ink-2">Sprint or timed exam</span>
                </div>

                {aiQuestions.length > 0 && (
                  <article className="bg-surface border border-primary rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3">
                    <div className="flex items-center gap-3 min-w-0">
                      <div className="w-11 h-11 rounded-full bg-primary text-on-primary flex items-center justify-center shrink-0">
                        <span className="material-symbols-outlined text-[22px]" aria-hidden="true">auto_awesome</span>
                      </div>
                      <div className="flex flex-col gap-0.5 min-w-0">
                        <span className="font-title text-title-lg text-ink">AI Generated Mini Test</span>
                        <span className="font-body text-body-sm text-ink-2">
                          {aiQuestions.length} custom questions ready
                        </span>
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => startQuiz('ai')}
                      className="px-4 py-2 rounded-full bg-primary text-on-primary hover:opacity-95 font-label text-label-md shrink-0 cursor-pointer"
                    >
                      Start
                    </button>
                  </article>
                )}

                <article className="bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3 min-w-0">
                    <div className="w-11 h-11 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0">
                      <span className="material-symbols-outlined text-[22px]" aria-hidden="true">bolt</span>
                    </div>
                    <div className="flex flex-col gap-0.5 min-w-0">
                      <span className="font-title text-title-lg text-ink">Rapid Mini Test</span>
                      <span className="font-body text-body-sm text-ink-2">Quick weak points · Instant check</span>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => startQuiz('mini')}
                    className="px-4 py-2 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 font-label text-label-md shrink-0 cursor-pointer"
                  >
                    Start
                  </button>
                </article>

                <article className="bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3">
                  <div className="flex items-center gap-3 min-w-0">
                    <div className="w-11 h-11 rounded-full bg-secondary text-on-secondary flex items-center justify-center shrink-0">
                      <span className="material-symbols-outlined text-[22px]" aria-hidden="true">timer</span>
                    </div>
                    <div className="flex flex-col gap-0.5 min-w-0">
                      <span className="font-title text-title-lg text-ink">Timed Mock Exam</span>
                      <span className="font-body text-body-sm text-ink-2">3-minute countdown · Exam mode</span>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => startQuiz('mock')}
                    className="px-4 py-2 rounded-full bg-primary text-on-primary hover:opacity-95 font-label text-label-md shrink-0 cursor-pointer"
                  >
                    Exam
                  </button>
                </article>
              </section>

              {/* 3. Section Quizzes */}
              <section aria-label="Section Quizzes" className="flex flex-col gap-3">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="font-headline text-headline-sm text-ink">Section Quizzes</h2>
                  <span className="font-label text-label-md bg-surface-2 text-on-surface-2 px-2.5 py-0.5 rounded-full tabular-nums">
                    3 parts
                  </span>
                </div>

                <ul className="flex flex-col gap-2">
                  <li>
                    <button
                      type="button"
                      onClick={() => startQuiz('verbs')}
                      className="w-full text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3 hover:border-primary transition-colors cursor-pointer"
                    >
                      <div className="flex items-center gap-3 min-w-0">
                        <div className="w-10 h-10 rounded-full bg-secondary text-on-secondary flex items-center justify-center shrink-0">
                          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">sync_alt</span>
                        </div>
                        <div className="flex flex-col gap-0.5 min-w-0">
                          <span className="font-title text-title-md text-ink">Part 1 · Verb Conjugation</span>
                          <span className="font-body text-body-sm text-ink-2">Core structures · 88% avg</span>
                        </div>
                      </div>
                      <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                        chevron_right
                      </span>
                    </button>
                  </li>

                  <li>
                    <button
                      type="button"
                      onClick={() => startQuiz('particles')}
                      className="w-full text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3 hover:border-primary transition-colors cursor-pointer"
                    >
                      <div className="flex items-center gap-3 min-w-0">
                        <div className="w-10 h-10 rounded-full bg-tertiary text-on-tertiary flex items-center justify-center shrink-0">
                          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">extension</span>
                        </div>
                        <div className="flex flex-col gap-0.5 min-w-0">
                          <span className="font-title text-title-md text-ink">Part 2 · Connectors &amp; Clauses</span>
                          <span className="font-body text-body-sm text-ink-2">Linking &amp; contrast · 82% avg</span>
                        </div>
                      </div>
                      <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                        chevron_right
                      </span>
                    </button>
                  </li>

                  <li>
                    <button
                      type="button"
                      onClick={() => startQuiz('nuance')}
                      className="w-full text-left bg-surface border border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3 hover:border-primary transition-colors cursor-pointer"
                    >
                      <div className="flex items-center gap-3 min-w-0">
                        <div className="w-10 h-10 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0">
                          <span className="material-symbols-outlined text-[20px]" aria-hidden="true">psychology</span>
                        </div>
                        <div className="flex flex-col gap-0.5 min-w-0">
                          <span className="font-title text-title-md text-ink">Part 3 · Nuance &amp; Usage</span>
                          <span className="font-body text-body-sm text-ink-2">Context &amp; flow · 79% avg</span>
                        </div>
                      </div>
                      <span className="material-symbols-outlined text-ink-2 text-[20px] shrink-0" aria-hidden="true">
                        chevron_right
                      </span>
                    </button>
                  </li>
                </ul>
              </section>
            </div>
          </div>
        </main>
      ) : (
        /* Active Quiz View */
        <main className="px-4 md:px-6 pt-4 flex-1 flex flex-col gap-5 max-w-2xl w-full mx-auto">
          <div className="flex items-center justify-between gap-3">
            <button
              type="button"
              onClick={() => setActiveQuiz(null)}
              className="inline-flex items-center gap-1 px-3 py-1.5 rounded-full bg-surface border border-line text-ink hover:bg-primary-soft cursor-pointer"
            >
              <span className="material-symbols-outlined text-[16px]" aria-hidden="true">arrow_back</span>
              <span className="font-label text-label-sm">All Tests</span>
            </button>

            <span className="font-label text-label-md bg-primary-soft text-on-primary-soft px-3 py-1 rounded-full">
              {activeQuiz.title}
            </span>

            <div className="flex items-center gap-2">
              {activeQuiz.isMock && qIdx < activeQuiz.questions.length && (
                <span className="font-label text-label-md bg-inverse text-on-inverse px-2.5 py-1 rounded-full tabular-nums">
                  {formatTimer(secsLeft)}
                </span>
              )}
              <span className="font-label text-label-md text-ink tabular-nums">
                {Math.min(qIdx + 1, activeQuiz.questions.length)} / {activeQuiz.questions.length}
              </span>
            </div>
          </div>

          {qIdx < activeQuiz.questions.length ? (
            <article className="bg-surface border border-line rounded-3xl p-5 shadow-sm flex flex-col gap-4">
              <span className="font-label text-label-sm text-primary uppercase tracking-wider">
                {activeQuiz.questions[qIdx].cat}
              </span>
              <p className="font-headline text-headline-sm text-ink leading-relaxed">
                {activeQuiz.questions[qIdx].prompt}
              </p>
              <p className="font-body text-body-sm text-ink-2">
                {activeQuiz.questions[qIdx].en}
              </p>

              <div className="flex flex-col gap-2">
                {activeQuiz.questions[qIdx].options.map((opt, i) => {
                  const isAnswered = selectedOpt !== null;
                  const isChosen = selectedOpt === i;
                  const isCorrect = i === activeQuiz.questions[qIdx].answer;

                  let cls = 'bg-surface-2 text-ink border-line hover:border-primary';
                  if (isAnswered && isChosen) {
                    cls = isCorrect
                      ? 'bg-success text-on-success border-success'
                      : 'bg-danger text-on-danger border-danger';
                  } else if (isAnswered && isCorrect) {
                    cls = 'bg-primary-soft text-on-primary-soft border-primary';
                  }

                  return (
                    <button
                      key={i}
                      type="button"
                      onClick={() => handleAnswer(i)}
                      className={`w-full text-left px-4 py-3 rounded-2xl border font-title text-title-md transition-colors cursor-pointer ${cls}`}
                    >
                      {opt}
                    </button>
                  );
                })}
              </div>

              {selectedOpt !== null && (
                <div
                  className={`rounded-2xl p-3 flex items-center justify-between gap-2 ${
                    selectedOpt === activeQuiz.questions[qIdx].answer
                      ? 'bg-primary-soft text-ink'
                      : 'bg-surface-2 text-ink'
                  }`}
                >
                  <span className="font-label text-label-md">
                    {selectedOpt === activeQuiz.questions[qIdx].answer
                      ? 'Correct! Great job.'
                      : `Answer: ${activeQuiz.questions[qIdx].options[activeQuiz.questions[qIdx].answer]}`}
                  </span>
                  <button
                    type="button"
                    onClick={handleNext}
                    className="px-4 py-1.5 rounded-full bg-primary text-on-primary font-label text-label-md shrink-0 cursor-pointer"
                  >
                    {qIdx + 1 >= activeQuiz.questions.length ? 'Finish' : 'Next'}
                  </button>
                </div>
              )}
            </article>
          ) : (
            <article className="bg-surface border border-line rounded-3xl p-6 shadow-sm flex flex-col items-center text-center gap-4">
              <div className="w-14 h-14 rounded-full bg-secondary text-on-secondary flex items-center justify-center">
                <span className="material-symbols-outlined text-[28px]" aria-hidden="true">emoji_events</span>
              </div>
              <h2 className="font-headline text-headline-md text-ink">Test Complete!</h2>
              <p className="font-title text-title-lg text-primary tabular-nums">
                Score: {score} / {activeQuiz.questions.length} (
                {Math.round((score / Math.max(1, activeQuiz.questions.length)) * 100)}%)
              </p>
              <button
                type="button"
                onClick={() => setActiveQuiz(null)}
                className="w-full py-3 px-5 rounded-full bg-primary text-on-primary font-label text-label-lg cursor-pointer"
              >
                Back to Tests
              </button>
            </article>
          )}
        </main>
      )}
    </div>
  );
}
