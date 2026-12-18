import type { GrammarPointItem, TrackKey } from '../types';

export type SrsRating = 'Again' | 'Hard' | 'Good' | 'Easy';
export type SrsMultiplierKey = '0.75x' | '1.0x' | '1.25x' | '1.5x';

export interface GrammarProgressEntry {
  srsStageNum: number;
  srsStage: string;
  score: number;
  status: 'pending' | 'mastered';
  reviewsCount: number;
  correctCount: number;
  lastReviewedAt: string;
  dueAt?: string;
  nextDueLabel: string;
}

export interface StudyHistoryEntry {
  id: string;
  grammarId?: string;
  track: TrackKey;
  title: string;
  subtitle: string;
  dateLabel: string;
  xp: number;
  kind: 'srs' | 'flashcard' | 'test' | 'listening' | 'writing' | 'news';
  rating?: SrsRating;
  correct?: boolean;
  timestamp?: string;
}

export interface RetentionBreakdown {
  retentionPct: number;
  masteredPct: number;
  learningPct: number;
  newPct: number;
  masteredCount: number;
  pendingCount: number;
  totalReviews: number;
}

const MULTIPLIER_VALUE: Record<SrsMultiplierKey, number> = {
  '0.75x': 0.75,
  '1.0x': 1.0,
  '1.25x': 1.25,
  '1.5x': 1.5,
};

const BASE_INTERVAL_HOURS: Record<SrsRating, number> = {
  Again: 1 / 6, // 10m
  Hard: 12,     // 12h
  Good: 48,     // 2d
  Easy: 120,    // 5d
};

export function formatIntervalHours(hours: number): string {
  if (hours < 1) {
    const mins = Math.max(1, Math.round(hours * 60));
    return `${mins}m`;
  }
  if (hours < 24) {
    return `${Math.round(hours)}h`;
  }
  const days = Math.max(1, Math.round((hours / 24) * 10) / 10);
  return Number.isInteger(days) ? `${days}d` : `${days.toFixed(1)}d`;
}

export function getIntervalHours(
  stageNum: number,
  multiplier: SrsMultiplierKey
): Record<SrsRating, number> {
  const mult = MULTIPLIER_VALUE[multiplier] ?? 1.0;
  const stageFactor = Math.max(1, 1 + (Math.max(1, stageNum) - 4) * 0.25);

  return {
    Again: BASE_INTERVAL_HOURS.Again,
    Hard: BASE_INTERVAL_HOURS.Hard * mult,
    Good: BASE_INTERVAL_HOURS.Good * mult * stageFactor,
    Easy: BASE_INTERVAL_HOURS.Easy * mult * stageFactor,
  };
}

export function getIntervalLabels(
  stageNum: number,
  multiplier: SrsMultiplierKey
): Record<SrsRating, string> {
  const hours = getIntervalHours(stageNum, multiplier);

  return {
    Again: formatIntervalHours(hours.Again),
    Hard: formatIntervalHours(hours.Hard),
    Good: formatIntervalHours(hours.Good),
    Easy: formatIntervalHours(hours.Easy),
  };
}

export function applySrsReview(
  current: Pick<
    GrammarPointItem,
    'srsStageNum' | 'score' | 'reviewsCount'
  > & { correctCount?: number },
  rating: SrsRating,
  multiplier: SrsMultiplierKey,
  nowIso: string = new Date().toISOString()
): GrammarProgressEntry {
  const intervalHours = getIntervalHours(current.srsStageNum, multiplier)[rating];
  let nextStageNum = current.srsStageNum;
  let nextScore = current.score;
  let correctDelta = 0;

  if (rating === 'Again') {
    nextStageNum = Math.max(1, current.srsStageNum - 1);
    nextScore = Math.max(25, current.score - 15);
  } else if (rating === 'Hard') {
    nextStageNum = Math.min(10, current.srsStageNum);
    nextScore = Math.min(100, current.score + 4);
    correctDelta = 1;
  } else if (rating === 'Good') {
    nextStageNum = Math.min(10, current.srsStageNum + 1);
    nextScore = Math.min(100, current.score + 10);
    correctDelta = 1;
  } else {
    nextStageNum = Math.min(10, current.srsStageNum + 2);
    nextScore = Math.min(100, current.score + 16);
    correctDelta = 1;
  }

  const status: 'pending' | 'mastered' = nextStageNum >= 6 ? 'mastered' : 'pending';
  const srsStage = nextStageNum >= 6 ? 'Master' : `SRS Stage ${nextStageNum}`;
  const prevCorrect =
    typeof current.correctCount === 'number' && Number.isFinite(current.correctCount)
      ? Math.max(0, Math.round(current.correctCount))
      : 0;
  const parsedMs = Date.parse(nowIso);
  const baseMs = Number.isFinite(parsedMs) ? parsedMs : Date.now();
  const dueAt = new Date(baseMs + Math.round(intervalHours * 3600) * 1000).toISOString();

  return {
    srsStageNum: nextStageNum,
    srsStage,
    score: nextScore,
    status,
    reviewsCount: Math.max(0, current.reviewsCount) + 1,
    correctCount: prevCorrect + correctDelta,
    lastReviewedAt: nowIso,
    dueAt,
    nextDueLabel: formatIntervalHours(intervalHours),
  };
}

export function mergeGrammarWithProgress(
  base: GrammarPointItem,
  override?: GrammarProgressEntry
): GrammarPointItem {
  if (!override) return base;
  const hasRatio =
    override.reviewsCount > 0 &&
    typeof override.correctCount === 'number' &&
    Number.isFinite(override.correctCount);
  const retentionPct = hasRatio
    ? Math.min(100, Math.max(0, (override.correctCount / override.reviewsCount) * 100))
    : Math.min(100, Math.max(50, override.score));
  return {
    ...base,
    srsStageNum: override.srsStageNum,
    srsStage: override.srsStage,
    score: override.score,
    status: override.status,
    reviewsCount: override.reviewsCount,
    correctCount: override.correctCount,
    dueAt: override.dueAt,
    retention: `${retentionPct.toFixed(1)}%`,
  };
}

export function calculateRetentionBreakdown(
  items: GrammarPointItem[]
): RetentionBreakdown {
  if (items.length === 0) {
    return {
      retentionPct: 84.5,
      masteredPct: 55,
      learningPct: 21,
      newPct: 10,
      masteredCount: 0,
      pendingCount: 0,
      totalReviews: 0,
    };
  }

  let mastered = 0;
  let learning = 0;
  let stageNew = 0;
  let scoreSum = 0;
  let totalReviews = 0;

  for (const item of items) {
    scoreSum += item.score;
    totalReviews += item.reviewsCount;
    if (item.srsStageNum >= 6 || item.status === 'mastered') {
      mastered += 1;
    } else if (item.srsStageNum >= 2) {
      learning += 1;
    } else {
      stageNew += 1;
    }
  }

  const total = items.length;
  const masteredPct = Math.round((mastered / total) * 100);
  const learningPct = Math.round((learning / total) * 100);
  const newPct = Math.max(0, 100 - masteredPct - learningPct);
  const retentionPct = Math.round((scoreSum / total) * 10) / 10;

  return {
    retentionPct,
    masteredPct,
    learningPct,
    newPct: stageNew > 0 ? Math.max(1, newPct) : newPct,
    masteredCount: mastered,
    pendingCount: total - mastered,
    totalReviews,
  };
}

export function evaluatePronunciationMatch(expected: string, heard: string): number {
  const clean = (s: string) =>
    s
      .toLowerCase()
      .replace(/[\s「」『』.,!?。、！？'"()（）\-]/g, '');

  const a = clean(expected);
  const b = clean(heard);
  if (!a || !b) return 0;
  if (a === b) return 99;

  // Bigram / character overlap (Dice coefficient works across JP/ZH/KO/EN)
  const charsA = Array.from(a);
  const charsB = Array.from(b);
  const counts = new Map<string, number>();
  for (const ch of charsA) {
    counts.set(ch, (counts.get(ch) || 0) + 1);
  }
  let shared = 0;
  for (const ch of charsB) {
    const c = counts.get(ch) || 0;
    if (c > 0) {
      shared += 1;
      counts.set(ch, c - 1);
    }
  }
  const dice = (2 * shared) / (charsA.length + charsB.length);
  return Math.max(35, Math.min(99, Math.round(dice * 100)));
}

export function calculateLearnerLevel(xp: number): {
  level: number;
  xpIntoLevel: number;
  xpForNextLevel: number;
  progressPct: number;
} {
  const safeXp = Math.max(0, Math.floor(xp));
  const perLevel = 200;
  const level = Math.floor(safeXp / perLevel) + 1;
  const xpIntoLevel = safeXp % perLevel;
  return {
    level,
    xpIntoLevel,
    xpForNextLevel: perLevel,
    progressPct: Math.round((xpIntoLevel / perLevel) * 100),
  };
}
