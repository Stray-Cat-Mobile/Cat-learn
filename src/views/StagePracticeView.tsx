import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import { IosSheet } from '../components/IosSheet';
import {
  useApp,
  type StageCompletionOutcome,
  type StageExerciseSummary,
} from '../context/AppContext';
import type { LessonStage, StageExercise } from '../types';
import {
  buildAllStagesForTrack,
  buildExercisesForStage,
  calculateStageReward,
  calculateXpLevelInfo,
  checkStageExerciseAnswer,
  findNextPlayableStage,
  findStageById,
  joinWordBankTokens,
  STAGE_DEFAULT_HEARTS,
} from '../utils/gamificationEngine';
import { speakUtterance, stopActiveAudio } from '../utils/speech';

const KIND_META: Record<
  StageExercise['kind'],
  { label: string; icon: string; badgeClass: string }
> = {
  'meaning-choice': {
    label: 'Meaning Match',
    icon: 'translate',
    badgeClass: 'bg-primary-soft text-on-primary-soft',
  },
  'fill-blank': {
    label: 'Fill the Blank',
    icon: 'edit_note',
    badgeClass: 'bg-secondary/25 text-ink',
  },
  'listen-match': {
    label: 'Listen & Match',
    icon: 'hearing',
    badgeClass: 'bg-tertiary/25 text-ink',
  },
  'sentence-build': {
    label: 'Sentence Builder',
    icon: 'view_module',
    badgeClass: 'bg-amber-500/20 text-amber-800 dark:text-amber-200',
  },
  'type-answer': {
    label: 'Type Pattern',
    icon: 'keyboard',
    badgeClass: 'bg-sky-500/20 text-sky-800 dark:text-sky-200',
  },
};

interface QueueEntry {
  uid: string;
  exercise: StageExercise;
  isRetry: boolean;
}

export function StagePracticeView() {
  const {
    activeStageId,
    activeTrack,
    currentTrackLevel,
    completedStages,
    curriculum,
    voicePreset,
    xpToday,
    dailyXpGoal,
    xpEarned,
    haptic,
    goBack,
    navigate,
    startStagePractice,
    completeStagePractice,
  } = useApp();

  // Latch a stable fallback stage ID once if view is opened without an explicit activeStageId
  const [fallbackStageId] = useState<string | null>(() => {
    const groups = buildAllStagesForTrack(activeTrack, curriculum.grammarPoints);
    const activeGroup =
      groups.find((g) => g.level === currentTrackLevel) ?? groups[0];
    if (!activeGroup) return null;
    return (
      findNextPlayableStage(activeGroup.stages, completedStages, currentTrackLevel)?.id ??
      activeGroup.stages[0]?.id ??
      null
    );
  });

  const resolvedStageId = activeStageId ?? fallbackStageId;

  // Resolve stage from raw curriculum.grammarPoints so SRS progress updates never recreate stage identity
  const stage: LessonStage | null = useMemo(() => {
    if (!resolvedStageId) return null;
    return findStageById(resolvedStageId, curriculum.grammarPoints);
  }, [resolvedStageId, curriculum.grammarPoints]);

  const curriculumRef = useRef(curriculum);
  curriculumRef.current = curriculum;
  const completedStagesRef = useRef(completedStages);
  completedStagesRef.current = completedStages;

  const buildInitialEntries = (stageId: string | null): QueueEntry[] => {
    if (!stageId) return [];
    const target = findStageById(stageId, curriculumRef.current.grammarPoints);
    if (!target) return [];
    return buildExercisesForStage(target, curriculumRef.current).map((ex, i) => ({
      uid: `${ex.id}-init-${i}`,
      exercise: ex,
      isRetry: false,
    }));
  };

  const [attemptKey, setAttemptKey] = useState(0);
  const [queue, setQueue] = useState<QueueEntry[]>(() =>
    buildInitialEntries(resolvedStageId)
  );
  const [initialExerciseCount, setInitialExerciseCount] = useState<number>(queue.length);
  const [cursor, setCursor] = useState(0);
  const [completedUniqueIds, setCompletedUniqueIds] = useState<string[]>([]);
  const [hearts, setHearts] = useState(STAGE_DEFAULT_HEARTS);
  const [combo, setCombo] = useState(0);
  const [maxCombo, setMaxCombo] = useState(0);
  const [totalAttempts, setTotalAttempts] = useState(0);
  const [correctAttempts, setCorrectAttempts] = useState(0);
  const [exerciseSummary, setExerciseSummary] = useState<StageExerciseSummary[]>([]);

  // Per-question interaction state
  const [selectedOption, setSelectedOption] = useState<string>('');
  const [selectedTokenIndices, setSelectedTokenIndices] = useState<number[]>([]);
  const [typedAnswer, setTypedAnswer] = useState<string>('');
  const [showHint, setShowHint] = useState(false);
  const [audioPulse, setAudioPulse] = useState<'normal' | 'slow' | null>(null);

  const [feedback, setFeedback] = useState<{
    status: 'idle' | 'correct' | 'wrong';
    comboBonusAwarded?: boolean;
  }>({ status: 'idle' });
  const [outOfHeartsOpen, setOutOfHeartsOpen] = useState(false);
  const [completionOutcome, setCompletionOutcome] = useState<StageCompletionOutcome | null>(null);

  const feedbackOpenRef = useRef(false);
  const audioPulseTimerRef = useRef<number | null>(null);
  const lastSessionKeyRef = useRef<string>(`${resolvedStageId ?? ''}:${attemptKey}`);

  const clearAudioPulse = useCallback(() => {
    if (audioPulseTimerRef.current !== null) {
      window.clearTimeout(audioPulseTimerRef.current);
      audioPulseTimerRef.current = null;
    }
    setAudioPulse(null);
  }, []);

  useEffect(() => {
    return () => {
      if (audioPulseTimerRef.current !== null) {
        window.clearTimeout(audioPulseTimerRef.current);
        audioPulseTimerRef.current = null;
      }
      stopActiveAudio();
    };
  }, []);

  // Reset stage runner strictly when resolvedStageId or attemptKey changes
  useEffect(() => {
    const sessionKey = `${resolvedStageId ?? ''}:${attemptKey}`;
    if (lastSessionKeyRef.current === sessionKey) return;
    lastSessionKeyRef.current = sessionKey;

    stopActiveAudio();
    clearAudioPulse();
    feedbackOpenRef.current = false;

    const entries = buildInitialEntries(resolvedStageId);
    setQueue(entries);
    setInitialExerciseCount(entries.length);
    setCursor(0);
    setCompletedUniqueIds([]);
    setHearts(STAGE_DEFAULT_HEARTS);
    setCombo(0);
    setMaxCombo(0);
    setTotalAttempts(0);
    setCorrectAttempts(0);
    setExerciseSummary([]);
    setSelectedOption('');
    setSelectedTokenIndices([]);
    setTypedAnswer('');
    setShowHint(false);
    setFeedback({ status: 'idle' });
    setOutOfHeartsOpen(false);
    setCompletionOutcome(null);
  }, [resolvedStageId, attemptKey, clearAudioPulse]);

  const currentEntry = queue[cursor] ?? null;
  const currentExercise = currentEntry?.exercise ?? null;
  const initialTotal = Math.max(1, initialExerciseCount);
  const progressPct = Math.min(
    100,
    Math.round((completedUniqueIds.length / initialTotal) * 100)
  );

  // Auto-play audio for listen-match
  useEffect(() => {
    if (!currentExercise || completionOutcome || outOfHeartsOpen) return;
    if (currentExercise.kind === 'listen-match' && currentExercise.targetSpeech) {
      const t = window.setTimeout(() => {
        speakUtterance(currentExercise.targetSpeech!, currentExercise.langCode, voicePreset);
      }, 220);
      return () => window.clearTimeout(t);
    }
    return undefined;
  }, [currentEntry?.uid, currentExercise, completionOutcome, outOfHeartsOpen, voicePreset]);

  const triggerSpeech = useCallback(
    (text: string | undefined, langCode: string, slow: boolean = false) => {
      if (!text) return;
      haptic('light');
      if (audioPulseTimerRef.current !== null) {
        window.clearTimeout(audioPulseTimerRef.current);
      }
      setAudioPulse(slow ? 'slow' : 'normal');
      speakUtterance(text, langCode, voicePreset, slow ? 0.75 : undefined);
      audioPulseTimerRef.current = window.setTimeout(() => {
        audioPulseTimerRef.current = null;
        setAudioPulse(null);
      }, 550);
    },
    [haptic, voicePreset]
  );

  const builtSentence = useMemo(() => {
    if (!currentExercise || currentExercise.kind !== 'sentence-build') return '';
    const bank = currentExercise.wordBank ?? [];
    const tokens = selectedTokenIndices
      .map((idx) => bank[idx])
      .filter((t): t is string => typeof t === 'string');
    return joinWordBankTokens(tokens, currentExercise.langCode);
  }, [currentExercise, selectedTokenIndices]);

  const canCheck = useMemo(() => {
    if (!currentExercise || feedback.status !== 'idle') return false;
    switch (currentExercise.kind) {
      case 'meaning-choice':
      case 'fill-blank':
      case 'listen-match':
        return selectedOption.trim().length > 0;
      case 'sentence-build':
        return selectedTokenIndices.length > 0;
      case 'type-answer':
        return typedAnswer.trim().length > 0;
      default:
        return false;
    }
  }, [currentExercise, feedback.status, selectedOption, selectedTokenIndices.length, typedAnswer]);

  const handleCheck = useCallback(() => {
    if (!currentExercise || feedbackOpenRef.current || feedback.status !== 'idle') return;

    let answer = '';
    if (
      currentExercise.kind === 'meaning-choice' ||
      currentExercise.kind === 'fill-blank' ||
      currentExercise.kind === 'listen-match'
    ) {
      answer = selectedOption;
    } else if (currentExercise.kind === 'sentence-build') {
      answer = builtSentence;
    } else if (currentExercise.kind === 'type-answer') {
      answer = typedAnswer;
    }

    if (!answer.trim()) {
      haptic('warning');
      return;
    }

    feedbackOpenRef.current = true;
    const ok = checkStageExerciseAnswer(currentExercise, answer);
    setTotalAttempts((n) => n + 1);
    setExerciseSummary((prev) => [
      ...prev,
      { grammarId: currentExercise.grammarId, correct: ok },
    ]);

    if (ok) {
      haptic('success');
      setCorrectAttempts((n) => n + 1);
      const nextCombo = combo + 1;
      const raisedMaxCombo = nextCombo > maxCombo;
      setCombo(nextCombo);
      if (raisedMaxCombo) {
        setMaxCombo(nextCombo);
      }
      setCompletedUniqueIds((prev) =>
        prev.includes(currentExercise.id) ? prev : [...prev, currentExercise.id]
      );
      setFeedback({
        status: 'correct',
        comboBonusAwarded: raisedMaxCombo && nextCombo >= 2 && nextCombo <= 11,
      });
    } else {
      haptic('error');
      setCombo(0);
      const nextHearts = Math.max(0, hearts - 1);
      setHearts(nextHearts);
      // Re-queue missed question at end of stage like Duolingo (cap total queue length safely)
      if (nextHearts > 0 && queue.length < initialTotal * 3) {
        setQueue((prev) => [
          ...prev,
          {
            uid: `${currentExercise.id}-retry-${prev.length}`,
            exercise: currentExercise,
            isRetry: true,
          },
        ]);
      }
      setFeedback({ status: 'wrong' });
    }
  }, [
    builtSentence,
    combo,
    currentExercise,
    feedback.status,
    haptic,
    hearts,
    initialTotal,
    maxCombo,
    queue.length,
    selectedOption,
    typedAnswer,
  ]);

  const finishStage = useCallback(
    (finalHearts: number, finalCorrect: number, finalTotal: number, finalMaxCombo: number, summary: StageExerciseSummary[]) => {
      if (!stage) return;
      const isFirstClear = (completedStagesRef.current[stage.id]?.stars ?? 0) < 1;
      const reward = calculateStageReward({
        baseXp: stage.baseXp,
        correctCount: finalCorrect,
        totalCount: Math.max(1, finalTotal),
        maxCombo: finalMaxCombo,
        heartsLeft: finalHearts,
        isFirstClear,
        isBoss: stage.isBoss,
      });
      const outcome = completeStagePractice(stage, reward, summary);
      setCompletionOutcome(outcome);
      haptic(outcome.reward.passed ? 'success' : 'warning');
      window.scrollTo({ top: 0, behavior: 'instant' as ScrollBehavior });
    },
    [completeStagePractice, haptic, stage]
  );

  const handleContinue = useCallback(() => {
    if (!feedbackOpenRef.current || feedback.status === 'idle') return;
    feedbackOpenRef.current = false;
    stopActiveAudio();
    clearAudioPulse();

    if (hearts <= 0) {
      setFeedback({ status: 'idle' });
      setOutOfHeartsOpen(true);
      return;
    }

    const nextCursor = cursor + 1;
    if (nextCursor >= queue.length) {
      setFeedback({ status: 'idle' });
      finishStage(hearts, correctAttempts, totalAttempts, maxCombo, exerciseSummary);
      return;
    }

    haptic('light');
    setCursor(nextCursor);
    setSelectedOption('');
    setSelectedTokenIndices([]);
    setTypedAnswer('');
    setShowHint(false);
    setFeedback({ status: 'idle' });
  }, [
    clearAudioPulse,
    correctAttempts,
    cursor,
    exerciseSummary,
    feedback.status,
    finishStage,
    haptic,
    hearts,
    maxCombo,
    queue.length,
    totalAttempts,
  ]);

  // Keyboard shortcuts: 1-4 for choice options, Enter for Check / Continue
  useEffect(() => {
    if (completionOutcome || outOfHeartsOpen || !currentExercise) return;

    const onKeyDown = (e: KeyboardEvent) => {
      if (e.isComposing || e.keyCode === 229 || e.repeat || e.metaKey || e.ctrlKey || e.altKey) {
        return;
      }
      const target = e.target instanceof Element ? e.target : null;
      const isInputFocused =
        target !== null && (target.tagName === 'INPUT' || target.tagName === 'TEXTAREA');

      if (e.key === 'Enter') {
        if (target?.closest('button, a, [role="button"]')) return;
        if (feedback.status !== 'idle') {
          e.preventDefault();
          handleContinue();
        } else if (canCheck) {
          e.preventDefault();
          handleCheck();
        }
        return;
      }

      if (isInputFocused || feedback.status !== 'idle') return;

      if (
        (currentExercise.kind === 'meaning-choice' ||
          currentExercise.kind === 'fill-blank' ||
          currentExercise.kind === 'listen-match') &&
        currentExercise.options
      ) {
        const idx = Number(e.key) - 1;
        if (idx >= 0 && idx < currentExercise.options.length) {
          e.preventDefault();
          haptic('selection');
          setSelectedOption(currentExercise.options[idx]);
        }
      }
    };

    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [
    canCheck,
    completionOutcome,
    currentExercise,
    feedback.status,
    handleCheck,
    handleContinue,
    haptic,
    outOfHeartsOpen,
  ]);

  // Compute Next Stage button target on completion screen
  const nextStageAfterClear = useMemo(() => {
    if (!stage || !completionOutcome?.reward.passed) return null;
    const groups = buildAllStagesForTrack(stage.track, curriculum.grammarPoints);
    const curGroup = groups.find((g) => g.level === stage.level);
    if (curGroup) {
      const nextInLevel = curGroup.stages.find((s) => s.order > stage.order);
      if (nextInLevel) return nextInLevel;
    }
    if (completionOutcome.promotedLevel) {
      const promotedGroup = groups.find((g) => g.level === completionOutcome.promotedLevel);
      if (promotedGroup?.stages[0]) return promotedGroup.stages[0];
    }
    return null;
  }, [completionOutcome, curriculum.grammarPoints, stage]);

  const handleRetryStage = () => {
    stopActiveAudio();
    clearAudioPulse();
    haptic('medium');
    setAttemptKey((k) => k + 1);
  };

  const handleExit = () => {
    stopActiveAudio();
    clearAudioPulse();
    goBack();
  };

  const handleExitToRoadmap = () => {
    stopActiveAudio();
    clearAudioPulse();
    navigate('roadmap');
  };

  if (!stage || initialExerciseCount === 0) {
    return (
      <div className="flex flex-col min-h-[100dvh] bg-background">
        <header className="ios-safe-top px-4 pt-3 pb-3 border-b border-line flex items-center justify-between">
          <button
            type="button"
            onClick={() => navigate('roadmap')}
            aria-label="Back to Roadmap"
            className="w-10 h-10 rounded-full bg-surface border border-line flex items-center justify-center text-ink cursor-pointer ios-press"
          >
            <span className="material-symbols-outlined text-[20px]">close</span>
          </button>
          <span className="font-title text-title-md text-ink">Stage Practice</span>
          <span className="w-10" />
        </header>
        <main className="flex-1 flex flex-col items-center justify-center p-6 text-center gap-4">
          <span className="material-symbols-outlined text-ink-2 text-[48px]">route</span>
          <h2 className="font-headline text-headline-md text-ink">No Stage Selected</h2>
          <p className="font-body text-body-md text-ink-2 max-w-sm">
            Pick an unlocked stage on your Roadmap to start an interactive practice session.
          </p>
          <button
            type="button"
            onClick={() => navigate('roadmap')}
            className="px-6 py-3 rounded-full bg-primary text-on-primary font-label text-label-lg cursor-pointer ios-press"
          >
            Open Roadmap
          </button>
        </main>
      </div>
    );
  }

  // ===== END-OF-STAGE CELEBRATION SCREEN =====
  if (completionOutcome) {
    const { reward, streakUpdate, promotedLevel } = completionOutcome;
    const safeGoal = Math.max(10, dailyXpGoal);
    const dailyPct = Math.min(100, Math.round((xpToday / safeGoal) * 100));
    const dailyGoalMet = xpToday >= safeGoal;
    const levelInfo = calculateXpLevelInfo(xpEarned);

    return (
      <div className="flex flex-col min-h-[100dvh] bg-background">
        <main className="flex-1 px-4 md:px-6 py-6 max-w-xl mx-auto w-full flex flex-col justify-center gap-5">
          {/* Hero Celebration Card */}
          <motion.section
            initial={{ opacity: 0, scale: 0.94, y: 12 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            transition={{ type: 'spring', stiffness: 320, damping: 24 }}
            className="bg-surface border-2 border-line rounded-[32px] p-6 shadow-md flex flex-col items-center text-center gap-4"
          >
            {/* Stars Row */}
            {reward.passed ? (
              <div className="flex items-center justify-center gap-2.5 pt-1" aria-label={`${reward.stars} of 3 stars earned`}>
                {[1, 2, 3].map((starNum) => {
                  const earned = starNum <= reward.stars;
                  return (
                    <motion.span
                      key={starNum}
                      initial={{ scale: 0, rotate: -25 }}
                      animate={{ scale: 1, rotate: 0 }}
                      transition={{
                        delay: 0.1 + starNum * 0.12,
                        type: 'spring',
                        stiffness: 380,
                        damping: 18,
                      }}
                      className={`text-[44px] leading-none select-none ${
                        starNum === 2 ? '-translate-y-2 text-[52px]' : ''
                      } ${
                        earned
                          ? 'text-amber-400 drop-shadow-[0_4px_12px_rgba(251,191,36,0.55)]'
                          : 'text-line'
                      }`}
                    >
                      ★
                    </motion.span>
                  );
                })}
              </div>
            ) : (
              <div className="w-20 h-20 rounded-full bg-primary-soft text-primary flex items-center justify-center">
                <span className="material-symbols-outlined text-[40px]" aria-hidden="true">
                  fitness_center
                </span>
              </div>
            )}

            <div className="flex flex-col gap-1">
              <span className="font-label text-label-sm uppercase tracking-wider text-primary">
                {stage.isBoss ? `🏆 ${stage.level} Boss Challenge` : `${stage.level} · Stage ${stage.order}`}
              </span>
              <h1 className="font-display text-headline-lg text-ink">
                {reward.passed
                  ? stage.isBoss
                    ? 'Boss Cleared!'
                    : reward.stars === 3
                      ? 'Hoàn hảo! · Stage Mastered!'
                      : 'Hoàn thành màn! · Stage Clear!'
                  : 'Gần được rồi! · Keep Going!'}
              </h1>
              <p className="font-body text-body-md text-ink-2 text-pretty">
                {reward.passed
                  ? stage.title
                  : 'Reach at least 60% accuracy with hearts remaining to clear this stage and earn stars.'}
              </p>
            </div>

            {/* Quick Accuracy / Combo / Hearts Strip */}
            <div className="w-full grid grid-cols-3 gap-2 pt-1">
              <div className="bg-surface-2 rounded-2xl p-3 flex flex-col items-center gap-0.5">
                <span className="font-headline text-headline-sm text-ink tabular-nums">
                  {reward.accuracyPct}%
                </span>
                <span className="font-label text-label-sm text-ink-2">Accuracy</span>
              </div>
              <div className="bg-surface-2 rounded-2xl p-3 flex flex-col items-center gap-0.5">
                <span className="font-headline text-headline-sm text-amber-600 dark:text-amber-400 tabular-nums">
                  {maxCombo}x
                </span>
                <span className="font-label text-label-sm text-ink-2">Best Combo</span>
              </div>
              <div className="bg-surface-2 rounded-2xl p-3 flex flex-col items-center gap-0.5">
                <span className="font-headline text-headline-sm text-danger tabular-nums">
                  {hearts} ❤️
                </span>
                <span className="font-label text-label-sm text-ink-2">Hearts Left</span>
              </div>
            </div>
          </motion.section>

          {/* Boss Next Level Unlocked Banner */}
          {promotedLevel && (
            <motion.section
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.2 }}
              className="bg-gradient-to-r from-amber-500/20 via-primary-soft to-secondary/25 border-2 border-amber-500/50 rounded-3xl p-4 flex items-center gap-3 shadow-sm"
            >
              <div className="w-12 h-12 rounded-2xl bg-amber-400 text-amber-950 flex items-center justify-center shrink-0 shadow-sm">
                <span className="material-symbols-outlined material-symbols-filled text-[26px]">
                  emoji_events
                </span>
              </div>
              <div className="flex flex-col text-left">
                <span className="font-label text-label-sm uppercase tracking-wider text-amber-700 dark:text-amber-300">
                  Level Up · Milestone Unlocked!
                </span>
                <span className="font-headline text-headline-sm text-ink">
                  🎉 Unlocked {promotedLevel}!
                </span>
                <span className="font-body text-body-sm text-ink-2">
                  New grammar stages, flashcards, and SRS prompts are now ready.
                </span>
              </div>
            </motion.section>
          )}

          {/* Streak Celebration Banner */}
          {reward.passed && (
            <motion.section
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.25 }}
              className={`rounded-3xl p-4 border-2 flex items-center justify-between gap-3 ${
                streakUpdate.streakExtendedToday
                  ? 'bg-amber-500/15 border-amber-500/50'
                  : 'bg-surface border-line'
              }`}
            >
              <div className="flex items-center gap-3">
                <span className="text-[28px] leading-none" aria-hidden="true">
                  🔥
                </span>
                <div className="flex flex-col">
                  <span className="font-headline text-headline-sm text-ink tabular-nums">
                    Streak: {streakUpdate.nextState.streakDays} ngày!
                  </span>
                  <span className="font-body text-body-sm text-ink-2">
                    {streakUpdate.freezeUsed
                      ? '❄️ Streak Freeze protected your missed day!'
                      : streakUpdate.streakExtendedToday
                        ? 'Awesome! Your daily streak grew today!'
                        : `Active today · Best: ${streakUpdate.nextState.longestStreak} days`}
                  </span>
                </div>
              </div>
              {streakUpdate.streakExtendedToday && (
                <span className="font-label text-label-sm bg-amber-500 text-white px-2.5 py-1 rounded-full shrink-0">
                  +1 day
                </span>
              )}
            </motion.section>
          )}

          {/* EXP Breakdown Card */}
          {reward.passed && (
            <motion.section
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.3 }}
              className="bg-surface border border-line rounded-3xl p-4 md:p-5 shadow-sm flex flex-col gap-3"
            >
              <div className="flex items-center justify-between">
                <h2 className="font-headline text-headline-sm text-ink">EXP Breakdown</h2>
                <span className="font-label text-label-sm bg-primary-soft text-on-primary-soft px-2.5 py-0.5 rounded-full tabular-nums">
                  Lv.{levelInfo.level} · {levelInfo.title}
                </span>
              </div>

              <dl className="flex flex-col gap-2 text-body-md">
                <div className="flex items-center justify-between">
                  <dt className="text-ink-2">
                    {stage.isBoss ? 'Boss Checkpoint Base XP' : 'Stage Base XP'}
                  </dt>
                  <dd className="font-label text-label-md text-ink tabular-nums">
                    +{reward.baseXp} XP
                  </dd>
                </div>
                {reward.comboBonus > 0 && (
                  <div className="flex items-center justify-between">
                    <dt className="text-ink-2">Combo Streak Bonus ({maxCombo}x)</dt>
                    <dd className="font-label text-label-md text-amber-600 dark:text-amber-400 tabular-nums">
                      +{reward.comboBonus} XP
                    </dd>
                  </div>
                )}
                {reward.accuracyBonus > 0 && (
                  <div className="flex items-center justify-between">
                    <dt className="text-ink-2">Accuracy Bonus ({reward.accuracyPct}%)</dt>
                    <dd className="font-label text-label-md text-success tabular-nums">
                      +{reward.accuracyBonus} XP
                    </dd>
                  </div>
                )}
                {reward.firstClearBonus > 0 && (
                  <div className="flex items-center justify-between">
                    <dt className="text-ink-2">First-Clear Bonus</dt>
                    <dd className="font-label text-label-md text-primary tabular-nums">
                      +{reward.firstClearBonus} XP
                    </dd>
                  </div>
                )}
                <div className="pt-2 mt-1 border-t border-line flex items-center justify-between">
                  <dt className="font-title text-title-md text-ink">Total Earned</dt>
                  <dd className="font-display text-headline-sm text-primary tabular-nums">
                    +{reward.totalXp} XP
                  </dd>
                </div>
              </dl>

              {/* Daily XP Goal Bar */}
              <div className="bg-surface-2 rounded-2xl p-3 flex flex-col gap-1.5 mt-1">
                <div className="flex items-center justify-between font-label text-label-sm tabular-nums">
                  <span className={dailyGoalMet ? 'text-success font-bold' : 'text-ink-2'}>
                    {streakUpdate.dailyGoalJustReached
                      ? '🎉 Daily XP Goal Reached!'
                      : dailyGoalMet
                        ? '✨ Daily XP Goal Completed'
                        : '⚡ Daily XP Goal'}
                  </span>
                  <span className="text-ink font-bold">
                    {xpToday} / {safeGoal} XP
                  </span>
                </div>
                <div className="w-full h-2.5 rounded-full bg-surface overflow-hidden border border-line/70">
                  <motion.div
                    initial={{ width: 0 }}
                    animate={{ width: `${dailyPct}%` }}
                    transition={{ duration: 0.6, ease: 'easeOut' }}
                    className={`h-full rounded-full ${dailyGoalMet ? 'bg-success' : 'bg-primary'}`}
                  />
                </div>
              </div>
            </motion.section>
          )}

          {/* Action Buttons */}
          <div className="flex flex-col gap-2.5 pt-1">
            {reward.passed && nextStageAfterClear ? (
              <button
                type="button"
                onClick={() => startStagePractice(nextStageAfterClear.id)}
                className="w-full py-3.5 px-5 rounded-2xl bg-primary text-on-primary border-b-4 border-inverse font-label text-label-lg flex items-center justify-center gap-2 cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all shadow-sm"
              >
                <span>Màn tiếp theo · Next Stage</span>
                <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                  arrow_forward
                </span>
              </button>
            ) : !reward.passed ? (
              <button
                type="button"
                onClick={handleRetryStage}
                className="w-full py-3.5 px-5 rounded-2xl bg-primary text-on-primary border-b-4 border-inverse font-label text-label-lg flex items-center justify-center gap-2 cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all shadow-sm"
              >
                <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                  replay
                </span>
                <span>Thử lại màn này · Retry Stage</span>
              </button>
            ) : null}

            <div className={`grid gap-2.5 ${reward.passed ? 'grid-cols-2' : 'grid-cols-1'}`}>
              <button
                type="button"
                onClick={handleExitToRoadmap}
                className={`py-3 px-4 rounded-2xl font-label text-label-md flex items-center justify-center gap-1.5 cursor-pointer ios-press ${
                  reward.passed && !nextStageAfterClear
                    ? 'bg-primary text-on-primary border-b-4 border-inverse'
                    : 'bg-surface border-2 border-b-4 border-line text-ink hover:border-primary'
                }`}
              >
                <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                  route
                </span>
                <span>Về lộ trình · Roadmap</span>
              </button>

              {reward.passed ? (
                <button
                  type="button"
                  onClick={handleRetryStage}
                  className="py-3 px-4 rounded-2xl bg-surface-2 border-2 border-b-4 border-line text-ink font-label text-label-md flex items-center justify-center gap-1.5 hover:border-primary cursor-pointer ios-press"
                >
                  <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                    replay
                  </span>
                  <span>Chơi lại · Replay</span>
                </button>
              ) : null}
            </div>
          </div>
        </main>
      </div>
    );
  }

  // ===== ACTIVE LESSON RUNNER =====
  const kindMeta = currentExercise ? KIND_META[currentExercise.kind] : KIND_META['meaning-choice'];
  const wordBank = currentExercise?.wordBank ?? [];

  return (
    <div className="flex flex-col min-h-[100dvh] bg-background">
      {/* Top Bar: Exit X, Progress Bar, Live Combo Streak, 5 Hearts */}
      <header className="sticky top-0 z-20 ios-glass-header ios-safe-top px-4 md:px-6 pt-3 pb-3 border-b border-line/60">
        <div className="max-w-2xl mx-auto flex items-center gap-3">
          <button
            type="button"
            onClick={handleExit}
            aria-label="Exit Stage Practice"
            className="w-10 h-10 rounded-full bg-surface border border-line text-ink hover:bg-surface-2 flex items-center justify-center shrink-0 cursor-pointer ios-press"
          >
            <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
              close
            </span>
          </button>

          {/* Progress Bar */}
          <div className="flex-1 flex flex-col gap-1 min-w-0">
            <div className="w-full h-3.5 bg-surface-2 rounded-full overflow-hidden border border-line/80 p-0.5">
              <motion.div
                className={`h-full rounded-full ${
                  progressPct >= 100 ? 'bg-success' : 'bg-primary'
                }`}
                initial={false}
                animate={{ width: `${Math.max(6, progressPct)}%` }}
                transition={{ duration: 0.35, ease: 'easeOut' }}
              />
            </div>
            <div className="flex items-center justify-between font-label text-[11px] text-ink-2 tabular-nums px-0.5">
              <span className="truncate">
                {stage.isBoss ? `🏆 ${stage.level} Boss` : `${stage.level} · Stage ${stage.order}`}
              </span>
              <span className="shrink-0">
                {completedUniqueIds.length}/{initialTotal}
              </span>
            </div>
          </div>

          {/* Live Combo Streak Pill */}
          <AnimatePresence>
            {combo >= 2 && (
              <motion.div
                key={`combo-${combo}`}
                initial={{ scale: 0.6, opacity: 0 }}
                animate={{ scale: 1, opacity: 1 }}
                exit={{ scale: 0.6, opacity: 0 }}
                transition={{ type: 'spring', stiffness: 450, damping: 20 }}
                className="px-2.5 py-1 rounded-full bg-amber-500/20 border border-amber-500/50 text-amber-700 dark:text-amber-300 font-label text-label-sm tabular-nums shrink-0 flex items-center gap-1"
              >
                <span aria-hidden="true">🔥</span>
                <span>{combo}x</span>
              </motion.div>
            )}
          </AnimatePresence>

          {/* Hearts Counter */}
          <motion.div
            key={`hearts-${hearts}`}
            animate={feedback.status === 'wrong' ? { x: [0, -4, 4, -3, 0] } : { x: 0 }}
            transition={{ duration: 0.3 }}
            aria-label={`${hearts} hearts remaining`}
            className={`px-3 py-1.5 rounded-full border font-label text-label-md tabular-nums shrink-0 flex items-center gap-1 ${
              hearts <= 1
                ? 'bg-danger/15 border-danger/50 text-danger'
                : 'bg-surface border-line text-danger'
            }`}
          >
            <span aria-hidden="true">❤️</span>
            <span>{hearts}</span>
          </motion.div>
        </div>
      </header>

      {/* Main Exercise Area */}
      <main className="flex-1 px-4 md:px-6 pt-5 pb-40 max-w-2xl mx-auto w-full flex flex-col gap-5">
        {currentExercise && (
          <AnimatePresence mode="wait">
            <motion.div
              key={currentEntry.uid}
              initial={{ opacity: 0, x: 24 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: -24 }}
              transition={{ duration: 0.2 }}
              className="flex flex-col gap-5"
            >
              {/* Exercise Kind Header */}
              <div className="flex items-center justify-between gap-2 flex-wrap">
                <div className="flex items-center gap-2 flex-wrap">
                  <span
                    className={`inline-flex items-center gap-1.5 px-3 py-1 rounded-full font-label text-label-sm ${kindMeta.badgeClass}`}
                  >
                    <span className="material-symbols-outlined text-[15px]" aria-hidden="true">
                      {kindMeta.icon}
                    </span>
                    <span>{kindMeta.label}</span>
                  </span>
                  {currentEntry.isRetry && (
                    <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-amber-500/15 text-amber-700 dark:text-amber-300 font-label text-label-sm">
                      <span className="material-symbols-outlined text-[14px]" aria-hidden="true">
                        refresh
                      </span>
                      <span>Missed Earlier</span>
                    </span>
                  )}
                </div>
                <span className="font-label text-label-sm text-ink-2">
                  {stage.title}
                </span>
              </div>

              {/* Prompt Heading */}
              <h1 className="font-headline text-headline-md text-ink text-pretty">
                {currentExercise.prompt}
              </h1>

              {/* ===== 1. MEANING CHOICE ===== */}
              {currentExercise.kind === 'meaning-choice' && (
                <div className="flex flex-col gap-4">
                  <div className="bg-surface border-2 border-line rounded-3xl p-5 shadow-sm flex items-center justify-between gap-3">
                    <div className="flex flex-col gap-1 min-w-0">
                      <span className="font-display text-headline-md text-primary break-words">
                        {stage.isBoss ? currentExercise.prompt.replace(/^What does "|"\s*mean\?$/g, '') : stage.title}
                      </span>
                      {currentExercise.subtitle && (
                        <span className="font-body text-body-sm text-ink-2">
                          {currentExercise.subtitle}
                        </span>
                      )}
                    </div>
                    {currentExercise.targetSpeech && (
                      <button
                        type="button"
                        onClick={() =>
                          triggerSpeech(currentExercise.targetSpeech, currentExercise.langCode, false)
                        }
                        aria-label="Play example audio"
                        className="w-12 h-12 rounded-2xl bg-primary-soft text-on-primary-soft border-b-4 border-primary/30 flex items-center justify-center shrink-0 cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all"
                      >
                        <span className="material-symbols-outlined text-[24px]">volume_up</span>
                      </button>
                    )}
                  </div>

                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    {(currentExercise.options ?? []).map((option, idx) => {
                      const isSelected = selectedOption === option;
                      const isAnswered = feedback.status !== 'idle';
                      const isRightOption =
                        isAnswered &&
                        option.trim().toLowerCase() ===
                          currentExercise.correctAnswer.trim().toLowerCase();
                      const isWrongSelected =
                        isAnswered && isSelected && feedback.status === 'wrong';

                      return (
                        <button
                          key={`${option}-${idx}`}
                          type="button"
                          disabled={isAnswered}
                          onClick={() => {
                            haptic('selection');
                            setSelectedOption(option);
                          }}
                          className={`text-left rounded-2xl p-4 border-2 border-b-4 flex items-center gap-3 transition-all cursor-pointer active:translate-y-0.5 active:border-b-2 disabled:cursor-default ${
                            isRightOption
                              ? 'bg-emerald-500/15 border-success text-ink'
                              : isWrongSelected
                                ? 'bg-rose-500/15 border-danger text-ink'
                                : isSelected
                                  ? 'bg-primary-soft border-primary text-ink shadow-sm'
                                  : 'bg-surface border-line hover:border-primary/60 text-ink'
                          }`}
                        >
                          <span
                            className={`w-7 h-7 rounded-xl font-label text-label-sm flex items-center justify-center shrink-0 border ${
                              isSelected
                                ? 'bg-primary text-on-primary border-primary'
                                : 'bg-surface-2 text-ink-2 border-line'
                            }`}
                          >
                            {idx + 1}
                          </span>
                          <span className="font-title text-title-md text-pretty flex-1">
                            {option}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}

              {/* ===== 2. FILL BLANK ===== */}
              {currentExercise.kind === 'fill-blank' && (
                <div className="flex flex-col gap-4">
                  <div className="bg-surface border-2 border-line rounded-3xl p-5 shadow-sm flex flex-col gap-3">
                    <div className="font-headline text-headline-sm text-ink leading-relaxed break-words">
                      <span>{currentExercise.sentenceBefore ?? ''}</span>
                      <span
                        className={`inline-block mx-1.5 px-3 py-0.5 rounded-xl border-2 align-baseline transition-colors ${
                          feedback.status === 'correct'
                            ? 'bg-emerald-500/20 border-success text-success font-bold'
                            : feedback.status === 'wrong'
                              ? 'bg-rose-500/20 border-danger text-danger font-bold'
                              : selectedOption
                                ? 'bg-primary-soft border-primary text-primary font-bold'
                                : 'bg-surface-2 border-dashed border-primary/50 text-ink-2 min-w-[72px] text-center'
                        }`}
                      >
                        {selectedOption || '______'}
                      </span>
                      <span>{currentExercise.sentenceAfter ?? ''}</span>
                    </div>
                    {currentExercise.subtitle && (
                      <p className="font-body text-body-md text-ink-2 border-t border-line/70 pt-2.5">
                        {currentExercise.subtitle}
                      </p>
                    )}
                  </div>

                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    {(currentExercise.options ?? []).map((option, idx) => {
                      const isSelected = selectedOption === option;
                      const isAnswered = feedback.status !== 'idle';
                      const isRightOption =
                        isAnswered &&
                        option.trim().toLowerCase() ===
                          currentExercise.correctAnswer.trim().toLowerCase();
                      const isWrongSelected =
                        isAnswered && isSelected && feedback.status === 'wrong';

                      return (
                        <button
                          key={`${option}-${idx}`}
                          type="button"
                          disabled={isAnswered}
                          onClick={() => {
                            haptic('selection');
                            setSelectedOption(option);
                          }}
                          className={`text-left rounded-2xl p-4 border-2 border-b-4 flex items-center gap-3 transition-all cursor-pointer active:translate-y-0.5 active:border-b-2 disabled:cursor-default ${
                            isRightOption
                              ? 'bg-emerald-500/15 border-success text-ink'
                              : isWrongSelected
                                ? 'bg-rose-500/15 border-danger text-ink'
                                : isSelected
                                  ? 'bg-primary-soft border-primary text-ink shadow-sm'
                                  : 'bg-surface border-line hover:border-primary/60 text-ink'
                          }`}
                        >
                          <span
                            className={`w-7 h-7 rounded-xl font-label text-label-sm flex items-center justify-center shrink-0 border ${
                              isSelected
                                ? 'bg-primary text-on-primary border-primary'
                                : 'bg-surface-2 text-ink-2 border-line'
                            }`}
                          >
                            {idx + 1}
                          </span>
                          <span className="font-title text-title-lg text-pretty flex-1">
                            {option}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}

              {/* ===== 3. LISTEN & MATCH ===== */}
              {currentExercise.kind === 'listen-match' && (
                <div className="flex flex-col gap-5">
                  <div className="bg-surface border-2 border-line rounded-3xl p-6 shadow-sm flex flex-col items-center gap-4">
                    <div className="flex items-center justify-center gap-4">
                      {/* Main Speaker Button (1.0x) */}
                      <button
                        type="button"
                        onClick={() =>
                          triggerSpeech(currentExercise.targetSpeech, currentExercise.langCode, false)
                        }
                        aria-label="Play audio at normal speed"
                        className={`w-20 h-20 rounded-3xl bg-primary text-on-primary border-b-4 border-inverse flex items-center justify-center shadow-md cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all ${
                          audioPulse === 'normal' ? 'scale-105 ring-4 ring-primary/35' : ''
                        }`}
                      >
                        <span className="material-symbols-outlined text-[36px]">volume_up</span>
                      </button>

                      {/* Slow Turtle Button (0.75x) */}
                      <button
                        type="button"
                        onClick={() =>
                          triggerSpeech(currentExercise.targetSpeech, currentExercise.langCode, true)
                        }
                        aria-label="Play audio slowly at 0.75x speed"
                        className={`h-14 px-4 rounded-2xl bg-primary-soft text-on-primary-soft border-2 border-b-4 border-primary/40 flex items-center gap-2 font-label text-label-md cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all ${
                          audioPulse === 'slow' ? 'scale-105 ring-4 ring-primary/30' : ''
                        }`}
                      >
                        <span className="text-[20px] leading-none" aria-hidden="true">
                          🐢
                        </span>
                        <span>0.75x</span>
                      </button>
                    </div>
                    {currentExercise.subtitle && (
                      <span className="font-body text-body-sm text-ink-2 text-center">
                        {currentExercise.subtitle}
                      </span>
                    )}
                  </div>

                  <div className="grid grid-cols-1 gap-3">
                    {(currentExercise.options ?? []).map((option, idx) => {
                      const isSelected = selectedOption === option;
                      const isAnswered = feedback.status !== 'idle';
                      const isRightOption =
                        isAnswered &&
                        option.trim().toLowerCase() ===
                          currentExercise.correctAnswer.trim().toLowerCase();
                      const isWrongSelected =
                        isAnswered && isSelected && feedback.status === 'wrong';

                      return (
                        <button
                          key={`${option}-${idx}`}
                          type="button"
                          disabled={isAnswered}
                          onClick={() => {
                            haptic('selection');
                            setSelectedOption(option);
                          }}
                          className={`text-left rounded-2xl p-4 border-2 border-b-4 flex items-center gap-3 transition-all cursor-pointer active:translate-y-0.5 active:border-b-2 disabled:cursor-default ${
                            isRightOption
                              ? 'bg-emerald-500/15 border-success text-ink'
                              : isWrongSelected
                                ? 'bg-rose-500/15 border-danger text-ink'
                                : isSelected
                                  ? 'bg-primary-soft border-primary text-ink shadow-sm'
                                  : 'bg-surface border-line hover:border-primary/60 text-ink'
                          }`}
                        >
                          <span
                            className={`w-7 h-7 rounded-xl font-label text-label-sm flex items-center justify-center shrink-0 border ${
                              isSelected
                                ? 'bg-primary text-on-primary border-primary'
                                : 'bg-surface-2 text-ink-2 border-line'
                            }`}
                          >
                            {idx + 1}
                          </span>
                          <span className="font-title text-title-md text-pretty flex-1">
                            {option}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}

              {/* ===== 4. SENTENCE BUILD (DUOLINGO WORD BANK) ===== */}
              {currentExercise.kind === 'sentence-build' && (
                <div className="flex flex-col gap-5">
                  {/* Cue Card */}
                  <div className="bg-surface border-2 border-line rounded-3xl p-4 shadow-sm flex items-center justify-between gap-3">
                    <div className="flex flex-col gap-0.5 min-w-0">
                      <span className="font-label text-label-sm text-ink-2">
                        Target Meaning / Pattern
                      </span>
                      <span className="font-title text-title-md text-ink text-pretty">
                        {currentExercise.subtitle || stage.subtitle}
                      </span>
                    </div>
                    {currentExercise.targetSpeech && (
                      <button
                        type="button"
                        onClick={() =>
                          triggerSpeech(currentExercise.targetSpeech, currentExercise.langCode, false)
                        }
                        aria-label="Hear target sentence"
                        className="w-10 h-10 rounded-full bg-primary-soft text-on-primary-soft flex items-center justify-center shrink-0 cursor-pointer ios-press"
                      >
                        <span className="material-symbols-outlined text-[20px]">volume_up</span>
                      </button>
                    )}
                  </div>

                  {/* Answer Tray */}
                  <div className="flex flex-col gap-2">
                    <div className="flex items-center justify-between">
                      <span className="font-label text-label-sm text-ink-2">
                        Your Sentence (tap a placed word to remove)
                      </span>
                      {selectedTokenIndices.length > 0 && feedback.status === 'idle' && (
                        <button
                          type="button"
                          onClick={() => {
                            haptic('light');
                            setSelectedTokenIndices([]);
                          }}
                          className="font-label text-label-sm text-primary hover:underline cursor-pointer"
                        >
                          Clear
                        </button>
                      )}
                    </div>

                    <div
                      className={`min-h-[84px] rounded-3xl border-2 p-3.5 flex flex-wrap items-start content-start gap-2 transition-colors ${
                        feedback.status === 'correct'
                          ? 'bg-emerald-500/10 border-success'
                          : feedback.status === 'wrong'
                            ? 'bg-rose-500/10 border-danger'
                            : 'bg-surface border-dashed border-primary/45'
                      }`}
                    >
                      {selectedTokenIndices.length === 0 ? (
                        <span className="font-body text-body-md text-ink-2/70 self-center mx-auto py-3">
                          Tap word chips below in order…
                        </span>
                      ) : (
                        selectedTokenIndices.map((bankIdx, pos) => (
                          <motion.button
                            key={`placed-${bankIdx}-${pos}`}
                            layout
                            initial={{ scale: 0.85, opacity: 0 }}
                            animate={{ scale: 1, opacity: 1 }}
                            type="button"
                            disabled={feedback.status !== 'idle'}
                            onClick={() => {
                              haptic('light');
                              setSelectedTokenIndices((prev) =>
                                prev.filter((_, i) => i !== pos)
                              );
                            }}
                            className="px-3.5 py-2 rounded-2xl bg-primary-soft border-2 border-b-4 border-primary text-ink font-title text-title-md cursor-pointer active:translate-y-0.5 active:border-b-2 disabled:cursor-default"
                          >
                            {wordBank[bankIdx]}
                          </motion.button>
                        ))
                      )}
                    </div>

                    {selectedTokenIndices.length > 0 && (
                      <p className="font-body text-body-sm text-ink-2 px-1">
                        Preview:{' '}
                        <span className="font-semibold text-ink">{builtSentence}</span>
                      </p>
                    )}
                  </div>

                  {/* Word Bank Chips */}
                  <div className="flex flex-wrap items-center justify-center gap-2.5 pt-1">
                    {wordBank.map((token, idx) => {
                      const isUsed = selectedTokenIndices.includes(idx);
                      return (
                        <button
                          key={`bank-${idx}-${token}`}
                          type="button"
                          disabled={isUsed || feedback.status !== 'idle'}
                          onClick={() => {
                            haptic('selection');
                            setSelectedTokenIndices((prev) => [...prev, idx]);
                          }}
                          className={`px-4 py-2.5 rounded-2xl border-2 border-b-4 font-title text-title-md transition-all ${
                            isUsed
                              ? 'bg-surface-2 border-line/60 border-b-2 text-transparent select-none cursor-default'
                              : 'bg-surface border-line hover:border-primary text-ink shadow-sm cursor-pointer active:translate-y-0.5 active:border-b-2'
                          }`}
                        >
                          {token}
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}

              {/* ===== 5. TYPE ANSWER ===== */}
              {currentExercise.kind === 'type-answer' && (
                <div className="flex flex-col gap-4">
                  <div className="bg-surface border-2 border-line rounded-3xl p-5 shadow-sm flex flex-col gap-3">
                    {(currentExercise.sentenceBefore || currentExercise.sentenceAfter) ? (
                      <div className="font-headline text-headline-sm text-ink leading-relaxed break-words">
                        <span>{currentExercise.sentenceBefore ?? ''}</span>
                        <span className="inline-block mx-1.5 px-3 py-0.5 rounded-xl bg-primary-soft border-2 border-primary/50 text-primary font-bold">
                          {typedAnswer.trim() || '______'}
                        </span>
                        <span>{currentExercise.sentenceAfter ?? ''}</span>
                      </div>
                    ) : (
                      <div className="font-headline text-headline-sm text-ink">
                        {stage.title}
                      </div>
                    )}
                    {currentExercise.subtitle && (
                      <p className="font-body text-body-md text-ink-2 border-t border-line/70 pt-2.5">
                        {currentExercise.subtitle}
                      </p>
                    )}
                  </div>

                  <div className="flex flex-col gap-2">
                    <div className="flex items-center justify-between gap-2">
                      <label htmlFor="stage-type-input" className="font-label text-label-sm text-ink-2">
                        Type your answer
                      </label>
                      {currentExercise.hint && (
                        <button
                          type="button"
                          onClick={() => {
                            haptic('light');
                            setShowHint((v) => !v);
                          }}
                          className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-surface-2 text-primary font-label text-label-sm cursor-pointer ios-press"
                        >
                          <span className="material-symbols-outlined text-[15px]" aria-hidden="true">
                            lightbulb
                          </span>
                          <span>{showHint ? 'Hide Hint' : 'Show Hint'}</span>
                        </button>
                      )}
                    </div>

                    {showHint && currentExercise.hint && (
                      <div className="bg-amber-500/10 border border-amber-500/35 rounded-2xl px-3.5 py-2.5 font-body text-body-sm text-ink">
                        💡 <strong>Hint:</strong> {currentExercise.hint}
                      </div>
                    )}

                    <input
                      id="stage-type-input"
                      type="text"
                      autoFocus
                      value={typedAnswer}
                      disabled={feedback.status !== 'idle'}
                      onChange={(e) => setTypedAnswer(e.target.value)}
                      placeholder="Type the grammar pattern here…"
                      autoComplete="off"
                      autoCorrect="off"
                      spellCheck={false}
                      className="w-full bg-surface border-2 border-line focus:border-primary rounded-2xl px-4 py-3.5 font-title text-title-lg text-ink focus:outline-none focus-visible:ring-2 focus-visible:ring-primary disabled:opacity-75"
                    />
                  </div>
                </div>
              )}
            </motion.div>
          </AnimatePresence>
        )}
      </main>

      {/* Bottom Check Bar (when idle) */}
      {feedback.status === 'idle' && (
        <div className="fixed bottom-0 inset-x-0 md:left-64 lg:left-72 z-30 ios-glass-bar border-t border-line px-4 md:px-6 pt-3 pb-4 ios-safe-bottom">
          <div className="max-w-2xl mx-auto">
            <button
              type="button"
              disabled={!canCheck}
              onClick={handleCheck}
              className={`w-full py-3.5 rounded-2xl font-label text-label-lg border-b-4 transition-all cursor-pointer active:translate-y-0.5 active:border-b-2 ${
                canCheck
                  ? 'bg-primary text-on-primary border-inverse shadow-sm hover:opacity-95'
                  : 'bg-surface-2 text-ink-2 border-line cursor-not-allowed active:translate-y-0 active:border-b-4'
              }`}
            >
              Kiểm tra · Check
            </button>
          </div>
        </div>
      )}

      {/* Instant Bottom Feedback Drawer (Duolingo signature!) */}
      <AnimatePresence>
        {feedback.status !== 'idle' && currentExercise && (
          <motion.div
            initial={{ y: '100%' }}
            animate={{ y: 0 }}
            exit={{ y: '100%', pointerEvents: 'none' }}
            transition={{ type: 'spring', stiffness: 420, damping: 36 }}
            role="status"
            aria-live="polite"
            className={`fixed bottom-0 inset-x-0 md:left-64 lg:left-72 z-40 border-t-2 px-4 md:px-6 pt-4 pb-5 ios-safe-bottom shadow-2xl ${
              feedback.status === 'correct'
                ? 'bg-emerald-50 dark:bg-emerald-950/95 border-success'
                : 'bg-rose-50 dark:bg-rose-950/95 border-danger'
            }`}
          >
            <div className="max-w-2xl mx-auto flex flex-col gap-3">
              <div className="flex items-start justify-between gap-3">
                <div className="flex items-start gap-2.5 min-w-0">
                  <span
                    className={`material-symbols-outlined material-symbols-filled text-[26px] shrink-0 mt-0.5 ${
                      feedback.status === 'correct' ? 'text-success' : 'text-danger'
                    }`}
                    aria-hidden="true"
                  >
                    {feedback.status === 'correct' ? 'check_circle' : 'cancel'}
                  </span>
                  <div className="flex flex-col gap-0.5 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span
                        className={`font-headline text-headline-sm ${
                          feedback.status === 'correct'
                            ? 'text-emerald-800 dark:text-emerald-200'
                            : 'text-rose-800 dark:text-rose-200'
                        }`}
                      >
                        {feedback.status === 'correct'
                          ? 'Chính xác! · Nice!'
                          : 'Chưa đúng · Not quite'}
                      </span>
                      {feedback.status === 'correct' && combo >= 2 && (
                        <span className="px-2 py-0.5 rounded-full bg-amber-500/20 text-amber-800 dark:text-amber-200 font-label text-label-sm">
                          🔥 {combo}x Combo{feedback.comboBonusAwarded ? ' (+3 XP)' : ''}
                        </span>
                      )}
                      {feedback.status === 'wrong' && (
                        <span className="px-2 py-0.5 rounded-full bg-danger/15 text-danger font-label text-label-sm">
                          -1 ❤️
                        </span>
                      )}
                    </div>

                    {feedback.status === 'wrong' && (
                      <p className="font-title text-title-md text-ink mt-0.5 break-words">
                        <span className="text-ink-2 font-body text-body-sm">Correct answer: </span>
                        {currentExercise.correctAnswer}
                      </p>
                    )}

                    <p className="font-body text-body-sm text-ink-2 text-pretty">
                      {currentExercise.explanation}
                    </p>

                    {feedback.status === 'wrong' && hearts > 0 && (
                      <span className="font-label text-[11px] text-ink-2/90">
                        ↻ Re-queued at the end of this stage so you can master it.
                      </span>
                    )}
                  </div>
                </div>

                {currentExercise.targetSpeech && (
                  <button
                    type="button"
                    onClick={() =>
                      triggerSpeech(currentExercise.targetSpeech, currentExercise.langCode, false)
                    }
                    aria-label="Listen to explanation sentence"
                    className="w-10 h-10 rounded-full bg-surface border border-line text-ink flex items-center justify-center shrink-0 cursor-pointer ios-press"
                  >
                    <span className="material-symbols-outlined text-[20px]">volume_up</span>
                  </button>
                )}
              </div>

              <button
                type="button"
                onClick={handleContinue}
                className={`w-full py-3.5 rounded-2xl font-label text-label-lg border-b-4 cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all ${
                  feedback.status === 'correct'
                    ? 'bg-success text-on-success border-emerald-900'
                    : 'bg-danger text-on-danger border-rose-900'
                }`}
              >
                {feedback.status === 'correct' ? 'Tiếp tục · Continue' : 'Đã hiểu · Got it'}
              </button>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Out of Hearts Modal */}
      <IosSheet
        open={outOfHeartsOpen}
        onClose={handleExitToRoadmap}
        title="Hết tim rồi! · Out of Hearts"
        subtitle={`${stage.title} · 0/${STAGE_DEFAULT_HEARTS} ❤️ remaining`}
      >
        <div className="flex flex-col gap-3">
          <div className="bg-rose-500/10 border border-danger/30 rounded-2xl p-4 flex items-center gap-3">
            <span className="text-[32px] leading-none" aria-hidden="true">
              💔
            </span>
            <p className="font-body text-body-sm text-ink text-pretty">
              You ran out of hearts on this stage. Refill your hearts and try again to earn stars &amp; XP.
            </p>
          </div>

          <button
            type="button"
            onClick={handleRetryStage}
            className="w-full py-3.5 rounded-2xl bg-primary text-on-primary border-b-4 border-inverse font-label text-label-lg cursor-pointer active:translate-y-0.5 active:border-b-2 transition-all"
          >
            Refill 5 Hearts &amp; Retry
          </button>

          <button
            type="button"
            onClick={handleExitToRoadmap}
            className="w-full py-3 rounded-2xl bg-surface-2 border border-line text-ink font-label text-label-md hover:border-primary cursor-pointer ios-press"
          >
            Back to Roadmap
          </button>
        </div>
      </IosSheet>
    </div>
  );
}
