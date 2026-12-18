import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import {
  DEFAULT_SAVED_IDS,
  FLASHCARDS_BY_TRACK,
  GRAMMAR_POINTS,
  HERO_NEWS_IMAGE,
  INITIAL_NOTIFICATIONS,
  KANJI_VOCAB_BY_TRACK,
  KENJI_AVATAR_IMAGE,
  LISTENING_BY_TRACK,
  NEWS_BY_TRACK,
  QUIZZES_BY_TRACK,
  SRS_ITEMS_BY_TRACK,
  TRACK_META,
} from '../data/tracksData';
import type {
  ChatMessage,
  CloudHealthInfo,
  CurriculumBundle,
  CustomQuizSet,
  DailyCheckin,
  FlashcardItem,
  GrammarPointItem,
  LessonStage,
  ListeningProgress,
  NewsArticle,
  NewsSegment,
  NotificationItem,
  PracticedCharEntry,
  ProgressBackupPayload,
  QuizAttempt,
  QuizQuestion,
  RouteId,
  StageCompletionRecord,
  StageRewardResult,
  StreakUpdateResult,
  SyncStatus,
  TrackKey,
  TranslationLang,
  VoicePreset,
} from '../types';
import {
  DEFAULT_LEVEL_BY_TRACK,
  getNextLevel,
  isLevelUnlocked,
  normalizeLevelMap,
  normalizeTrackLevel,
} from '../utils/levelRoadmap';
import {
  applyDailyActivity,
  DEFAULT_DAILY_XP_GOAL,
  DEFAULT_STREAK_FREEZES,
  findStageById,
  getLocalDateIso,
  reconcileStreakOnLaunch,
} from '../utils/gamificationEngine';
import {
  buildApiHeaders,
  buildApiUrl,
  fetchWithTimeout,
  getStoredApiAuthToken,
  getStoredBackendUrl,
  saveApiAuthToken,
  saveBackendUrl,
} from '../utils/apiBase';
import { decideSyncDirection } from '../utils/syncDecision';
import { triggerHaptic, type HapticStyle } from '../utils/haptics';
import {
  applySrsReview,
  mergeGrammarWithProgress,
  type GrammarProgressEntry,
  type SrsMultiplierKey,
  type SrsRating,
  type StudyHistoryEntry,
} from '../utils/srsEngine';

export type FuriganaMode = 'always' | 'off';
export type SrsMultiplier = SrsMultiplierKey;
export type { TranslationLang };
export type NavDirection = 'push' | 'pop' | 'tab';
export type FlashcardSourceMode = 'deck' | 'saved' | 'custom';

export interface StageExerciseSummary {
  grammarId: string;
  correct: boolean;
}

export interface StageCompletionOutcome {
  reward: StageRewardResult;
  streakUpdate: StreakUpdateResult;
  promotedLevel: string | null;
}

export function getTodayWeekdayIndex(date: Date = new Date()): number {
  return (date.getDay() + 6) % 7;
}

const PROFILE_ID = 'default';
const PRIMARY_TAB_ROUTES: RouteId[] = ['review', 'roadmap', 'stats', 'profile', 'settings'];

const ROUTE_TITLES: Record<RouteId, string> = {
  review: 'Review',
  roadmap: 'Roadmap',
  stats: 'Stats',
  profile: 'Profile',
  settings: 'Settings',
  'srs-session': 'SRS Session',
  'stage-practice': 'Stage Practice',
  flashcards: 'Flashcards',
  tests: 'Tests',
  'daily-news': 'Daily News',
  'kanji-vocab': 'Writing',
  listening: 'Listening',
  'ai-studio': 'AI Tutor',
  'grammar-list': 'Deck',
  'grammar-point': 'Grammar',
  saved: 'Saved',
  notifications: 'Inbox',
};

const TRACK_THEME_COLORS: Record<TrackKey, { light: string; dark: string }> = {
  jlpt: { light: '#FFF3F6', dark: '#1B1015' },
  toeic: { light: '#FFF8F1', dark: '#1A130D' },
  hsk: { light: '#FFF4F2', dark: '#1B1110' },
  topik: { light: '#FDF3FA', dark: '#191018' },
};

const WELCOME_CHAT_MESSAGE: ChatMessage = {
  id: 'welcome',
  sender: 'Bunpro AI',
  text: 'Ask me anything about grammar, nuance, or example sentences. Tap a prompt chip above or type your own question below.',
  isUser: false,
};

const INITIAL_STUDY_HISTORY: StudyHistoryEntry[] = [
  {
    id: 'hist-1',
    grammarId: 'jlpt-wake',
    track: 'jlpt',
    title: '～わけにはいかない',
    subtitle: 'Master · SRS Reviewed',
    dateLabel: 'Dec 8',
    xp: 15,
    kind: 'srs',
  },
  {
    id: 'hist-2',
    grammarId: 'jlpt-zaru',
    track: 'jlpt',
    title: '～ざるを得ない',
    subtitle: 'SRS Stage 4 · Practiced',
    dateLabel: 'Dec 7',
    xp: 15,
    kind: 'srs',
  },
  {
    id: 'hist-3',
    grammarId: 'jlpt-okagede',
    track: 'jlpt',
    title: '～おかげで',
    subtitle: 'SRS Stage 8 · Mastered',
    dateLabel: 'Dec 6',
    xp: 20,
    kind: 'srs',
  },
];

const SF_SYMBOL_TO_WEB_ICON: Record<string, string> = {
  'flame.fill': 'local_fire_department',
  'trophy.fill': 'emoji_events',
  'hand.wave.fill': 'waving_hand',
  'speaker.wave.2.fill': 'volume_up',
  'rectangle.stack.fill': 'style',
  'bell.fill': 'notifications',
};

const ICON_STYLE_TO_WEB_BG: Record<string, string> = {
  primarySoft: 'bg-primary-soft text-on-primary-soft',
  secondary: 'bg-secondary text-on-secondary',
  tertiary: 'bg-tertiary text-on-tertiary',
  surface2: 'bg-surface-2 text-on-surface-2',
};

function buildLocalCurriculum(): CurriculumBundle {
  return {
    id: 'default',
    version: 1,
    updatedAt: new Date(0).toISOString(),
    source: 'fallback',
    trackMeta: TRACK_META,
    grammarPoints: GRAMMAR_POINTS,
    flashcardsByTrack: FLASHCARDS_BY_TRACK,
    srsItemsByTrack: SRS_ITEMS_BY_TRACK,
    quizzesByTrack: QUIZZES_BY_TRACK,
    newsByTrack: NEWS_BY_TRACK,
    kanjiVocabByTrack: KANJI_VOCAB_BY_TRACK,
    listeningByTrack: LISTENING_BY_TRACK,
    defaultSavedIds: DEFAULT_SAVED_IDS,
    initialNotifications: INITIAL_NOTIFICATIONS,
    assets: {
      heroNewsImage: HERO_NEWS_IMAGE,
      kenjiAvatarImage: KENJI_AVATAR_IMAGE,
    },
  };
}

function mergeCurriculumBundle(raw: unknown): CurriculumBundle | null {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const obj = raw as Partial<CurriculumBundle>;
  const fallback = buildLocalCurriculum();
  if (!Array.isArray(obj.grammarPoints) || obj.grammarPoints.length === 0) {
    return null;
  }
  return {
    id: typeof obj.id === 'string' && obj.id ? obj.id : fallback.id,
    version: typeof obj.version === 'number' ? obj.version : fallback.version,
    updatedAt: typeof obj.updatedAt === 'string' ? obj.updatedAt : fallback.updatedAt,
    source: obj.source === 'mongodb' ? 'mongodb' : 'fallback',
    trackMeta: {
      ...fallback.trackMeta,
      ...(obj.trackMeta || {}),
    },
    grammarPoints: obj.grammarPoints,
    flashcardsByTrack: {
      ...fallback.flashcardsByTrack,
      ...(obj.flashcardsByTrack || {}),
    },
    srsItemsByTrack: {
      ...fallback.srsItemsByTrack,
      ...(obj.srsItemsByTrack || {}),
    },
    quizzesByTrack: {
      ...fallback.quizzesByTrack,
      ...(obj.quizzesByTrack || {}),
    },
    newsByTrack: {
      ...fallback.newsByTrack,
      ...(obj.newsByTrack || {}),
    },
    kanjiVocabByTrack: {
      ...fallback.kanjiVocabByTrack,
      ...(obj.kanjiVocabByTrack || {}),
    },
    listeningByTrack: {
      ...fallback.listeningByTrack,
      ...(obj.listeningByTrack || {}),
    },
    defaultSavedIds: Array.isArray(obj.defaultSavedIds)
      ? obj.defaultSavedIds
      : fallback.defaultSavedIds,
    initialNotifications: Array.isArray(obj.initialNotifications)
      ? obj.initialNotifications
      : fallback.initialNotifications,
    assets: {
      heroNewsImage: obj.assets?.heroNewsImage || fallback.assets.heroNewsImage,
      kenjiAvatarImage: obj.assets?.kenjiAvatarImage || fallback.assets.kenjiAvatarImage,
    },
  };
}

const RESERVED_OBJECT_KEYS = new Set(['__proto__', 'constructor', 'prototype']);
const VALID_TRACK_KEYS = new Set<TrackKey>(['jlpt', 'toeic', 'hsk', 'topik']);
const VALID_STUDY_HISTORY_KINDS = new Set<StudyHistoryEntry['kind']>([
  'srs',
  'flashcard',
  'test',
  'listening',
  'writing',
  'news',
]);
const VALID_SRS_RATINGS = new Set<SrsRating>(['Again', 'Hard', 'Good', 'Easy']);
const RECOGNIZED_PROFILE_KEYS = new Set([
  'learnerName',
  'activeTrack',
  'currentLevelByTrack',
  'xpEarned',
  'srsMultiplier',
  'dailyGoalMinutes',
  'streakDays',
  'isFreshStart',
  'completedStages',
  'xpToday',
  'dailyXpGoal',
  'lastStreakDate',
  'longestStreak',
  'streakFreezes',
]);
const RECOGNIZED_BACKUP_KEYS = new Set([
  ...RECOGNIZED_PROFILE_KEYS,
  'grammarProgress',
  'savedGrammarIds',
  'customFlashcards',
  'customNews',
  'customQuizzes',
  'customQuizSets',
  'studyHistory',
  'dailyCheckins',
  'weeklyCheckins',
  'notifications',
  'chatMessages',
  'readNewsIds',
  'quizAttempts',
  'listeningProgress',
  'practicedChars',
  'practicedCharDetails',
]);

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return Boolean(value && typeof value === 'object' && !Array.isArray(value));
}

function hasRecognizedBackupField(record: Record<string, unknown>): boolean {
  if (Object.keys(record).some((key) => RECOGNIZED_BACKUP_KEYS.has(key))) {
    return true;
  }
  return (
    isPlainObject(record.profile) &&
    Object.keys(record.profile).some((key) => RECOGNIZED_PROFILE_KEYS.has(key))
  );
}

function sanitizePlainArray<T>(raw: unknown): T[] {
  return Array.isArray(raw) ? (raw.filter(isPlainObject) as unknown as T[]) : [];
}

function sanitizeOptionalPlainArray<T>(raw: unknown): T[] | undefined {
  return Array.isArray(raw) ? (raw.filter(isPlainObject) as unknown as T[]) : undefined;
}

function sanitizeGrammarProgress(raw: unknown): Record<string, GrammarProgressEntry> {
  if (!isPlainObject(raw)) return {};
  const result: Record<string, GrammarProgressEntry> = {};
  for (const [key, val] of Object.entries(raw)) {
    if (!key || RESERVED_OBJECT_KEYS.has(key) || !isPlainObject(val)) continue;
    const stageNum =
      typeof val.srsStageNum === 'number' && Number.isFinite(val.srsStageNum)
        ? Math.min(10, Math.max(1, Math.round(val.srsStageNum)))
        : 1;
    const score =
      typeof val.score === 'number' && Number.isFinite(val.score)
        ? Math.min(100, Math.max(0, Math.round(val.score)))
        : 0;
    const reviewsCount =
      typeof val.reviewsCount === 'number' && Number.isFinite(val.reviewsCount)
        ? Math.max(0, Math.round(val.reviewsCount))
        : 0;
    const correctCount =
      typeof val.correctCount === 'number' && Number.isFinite(val.correctCount)
        ? Math.max(0, Math.round(val.correctCount))
        : Math.round((reviewsCount * score) / 100);
    result[key] = {
      srsStageNum: stageNum,
      srsStage:
        typeof val.srsStage === 'string' && val.srsStage
          ? val.srsStage
          : stageNum >= 6
            ? 'Master'
            : `SRS Stage ${stageNum}`,
      score,
      status: val.status === 'mastered' ? 'mastered' : 'pending',
      reviewsCount,
      correctCount,
      lastReviewedAt: typeof val.lastReviewedAt === 'string' ? val.lastReviewedAt : '',
      ...(typeof val.dueAt === 'string' && val.dueAt ? { dueAt: val.dueAt } : {}),
      nextDueLabel: typeof val.nextDueLabel === 'string' ? val.nextDueLabel : '',
    };
  }
  return result;
}

function sanitizeCustomFlashcards(raw: unknown): FlashcardItem[] {
  if (!Array.isArray(raw)) return [];
  const result: FlashcardItem[] = [];
  for (const item of raw) {
    if (!isPlainObject(item)) continue;
    if (
      typeof item.id !== 'string' ||
      !item.id ||
      typeof item.pattern !== 'string' ||
      typeof item.meaning !== 'string'
    ) {
      continue;
    }
    result.push({
      id: item.id,
      track: normalizeTrackKey(item.track, 'jlpt'),
      lang: typeof item.lang === 'string' ? item.lang : 'ja-JP',
      ...(typeof item.level === 'string' && item.level ? { level: item.level } : {}),
      stage: typeof item.stage === 'string' ? item.stage : '',
      pattern: item.pattern,
      pos: typeof item.pos === 'string' ? item.pos : '',
      meaning: item.meaning,
      nuance: typeof item.nuance === 'string' ? item.nuance : '',
      jp: typeof item.jp === 'string' ? item.jp : '',
      en: typeof item.en === 'string' ? item.en : '',
      isCustom: true,
      ...(typeof item.srsStageNum === 'number' && Number.isFinite(item.srsStageNum)
        ? { srsStageNum: item.srsStageNum }
        : {}),
      ...(typeof item.reviewsCount === 'number' && Number.isFinite(item.reviewsCount)
        ? { reviewsCount: item.reviewsCount }
        : {}),
      ...(typeof item.correctCount === 'number' && Number.isFinite(item.correctCount)
        ? { correctCount: item.correctCount }
        : {}),
      ...(typeof item.lastReviewedAt === 'string' ? { lastReviewedAt: item.lastReviewedAt } : {}),
      ...(typeof item.dueAt === 'string' ? { dueAt: item.dueAt } : {}),
    });
  }
  return result;
}

function sanitizeNewsSegments(raw: unknown): NewsSegment[] {
  if (!Array.isArray(raw)) return [];
  const result: NewsSegment[] = [];
  for (const seg of raw) {
    if (!isPlainObject(seg) || typeof seg.text !== 'string') continue;
    const dictWord =
      isPlainObject(seg.dictWord) && typeof seg.dictWord.word === 'string'
        ? {
            word: seg.dictWord.word,
            reading: typeof seg.dictWord.reading === 'string' ? seg.dictWord.reading : '',
            meaning: typeof seg.dictWord.meaning === 'string' ? seg.dictWord.meaning : '',
          }
        : undefined;
    result.push({
      text: seg.text,
      ...(typeof seg.ruby === 'string' ? { ruby: seg.ruby } : {}),
      ...(dictWord ? { dictWord } : {}),
      ...(typeof seg.grammarId === 'string' ? { grammarId: seg.grammarId } : {}),
    });
  }
  return result;
}

function sanitizeCustomNews(raw: unknown): NewsArticle[] {
  if (!Array.isArray(raw)) return [];
  const result: NewsArticle[] = [];
  for (const item of raw) {
    if (!isPlainObject(item) || typeof item.id !== 'string' || !item.id) continue;
    if (!Array.isArray(item.titleSegments) || !Array.isArray(item.paragraphs)) continue;
    const titleSegments = sanitizeNewsSegments(item.titleSegments);
    const paragraphs = item.paragraphs
      .filter((p): p is unknown[] => Array.isArray(p))
      .map((p) => sanitizeNewsSegments(p));
    result.push({
      id: item.id,
      track: normalizeTrackKey(item.track, 'jlpt'),
      lang: typeof item.lang === 'string' ? item.lang : 'ja-JP',
      ...(typeof item.level === 'string' && item.level ? { level: item.level } : {}),
      badge: typeof item.badge === 'string' ? item.badge : 'AI Read',
      date: typeof item.date === 'string' ? item.date : '',
      readTime: typeof item.readTime === 'string' ? item.readTime : '',
      titleSegments: titleSegments.length > 0 ? titleSegments : [{ text: item.id }],
      paragraphs,
      translation: typeof item.translation === 'string' ? item.translation : '',
      speech: typeof item.speech === 'string' ? item.speech : '',
      grammarIds: Array.isArray(item.grammarIds)
        ? item.grammarIds.filter((g): g is string => typeof g === 'string')
        : [],
      isCustom: true,
    });
  }
  return result;
}

function sanitizeCustomQuizzes(raw: unknown): Partial<Record<TrackKey, QuizQuestion[]>> {
  if (!isPlainObject(raw)) return {};
  const result: Partial<Record<TrackKey, QuizQuestion[]>> = {};
  for (const [key, val] of Object.entries(raw)) {
    if (RESERVED_OBJECT_KEYS.has(key) || !VALID_TRACK_KEYS.has(key as TrackKey)) continue;
    if (!Array.isArray(val)) continue;
    const valid: QuizQuestion[] = [];
    for (const q of val) {
      if (
        !isPlainObject(q) ||
        typeof q.prompt !== 'string' ||
        !q.prompt.trim() ||
        !Array.isArray(q.options) ||
        q.options.length < 2 ||
        !q.options.every((opt): opt is string => typeof opt === 'string') ||
        typeof q.answer !== 'number' ||
        !Number.isInteger(q.answer) ||
        q.answer < 0 ||
        q.answer >= q.options.length
      ) {
        continue;
      }
      valid.push({
        cat: typeof q.cat === 'string' ? q.cat : '',
        ...(typeof q.level === 'string' && q.level ? { level: q.level } : {}),
        prompt: q.prompt,
        en: typeof q.en === 'string' ? q.en : '',
        options: [...q.options],
        answer: q.answer,
      });
    }
    result[key as TrackKey] = valid;
  }
  return result;
}

function sanitizeStudyHistory(raw: unknown): StudyHistoryEntry[] {
  if (!Array.isArray(raw)) return [];
  const result: StudyHistoryEntry[] = [];
  for (const item of raw) {
    if (!isPlainObject(item) || typeof item.id !== 'string' || !item.id || typeof item.title !== 'string') {
      continue;
    }
    result.push({
      id: item.id,
      ...(typeof item.grammarId === 'string' && item.grammarId ? { grammarId: item.grammarId } : {}),
      track: normalizeTrackKey(item.track, 'jlpt'),
      title: item.title,
      subtitle: typeof item.subtitle === 'string' ? item.subtitle : '',
      dateLabel: typeof item.dateLabel === 'string' ? item.dateLabel : '',
      xp: typeof item.xp === 'number' && Number.isFinite(item.xp) ? Math.max(0, Math.round(item.xp)) : 0,
      kind:
        typeof item.kind === 'string' &&
        VALID_STUDY_HISTORY_KINDS.has(item.kind as StudyHistoryEntry['kind'])
          ? (item.kind as StudyHistoryEntry['kind'])
          : 'srs',
      ...(typeof item.rating === 'string' && VALID_SRS_RATINGS.has(item.rating as SrsRating)
        ? { rating: item.rating as SrsRating }
        : {}),
      ...(typeof item.correct === 'boolean' ? { correct: item.correct } : {}),
      ...(typeof item.timestamp === 'string' && item.timestamp ? { timestamp: item.timestamp } : {}),
    });
  }
  return result;
}

function sanitizeChatMessages(raw: unknown): ChatMessage[] {
  if (!Array.isArray(raw)) return [];
  const result: ChatMessage[] = [];
  for (const item of raw) {
    if (!isPlainObject(item) || typeof item.id !== 'string' || !item.id || typeof item.text !== 'string') {
      continue;
    }
    const isUser = Boolean(item.isUser);
    result.push({
      id: item.id,
      sender: typeof item.sender === 'string' ? item.sender : isUser ? 'You' : 'Bunpro AI',
      text: item.text,
      isUser,
      ...(typeof item.track === 'string' && VALID_TRACK_KEYS.has(item.track as TrackKey)
        ? { track: item.track as TrackKey }
        : {}),
      ...(typeof item.createdAt === 'string' ? { createdAt: item.createdAt } : {}),
    });
  }
  return result;
}

function normalizeNotification(item: Partial<NotificationItem>): NotificationItem {
  const sfSymbol = typeof item.sfSymbol === 'string' && item.sfSymbol ? item.sfSymbol : undefined;
  const iconStyle = typeof item.iconStyle === 'string' && item.iconStyle ? item.iconStyle : undefined;
  const icon =
    (typeof item.icon === 'string' && item.icon) ||
    (sfSymbol && Object.hasOwn(SF_SYMBOL_TO_WEB_ICON, sfSymbol)
      ? SF_SYMBOL_TO_WEB_ICON[sfSymbol]
      : undefined) ||
    'notifications';
  const iconBgClass =
    (typeof item.iconBgClass === 'string' && item.iconBgClass) ||
    (iconStyle && Object.hasOwn(ICON_STYLE_TO_WEB_BG, iconStyle)
      ? ICON_STYLE_TO_WEB_BG[iconStyle]
      : undefined) ||
    'bg-primary-soft text-on-primary-soft';

  return {
    id: typeof item.id === 'string' ? item.id : `n-${Date.now()}`,
    section: item.section === 'earlier' ? 'earlier' : 'today',
    icon,
    iconBgClass,
    title: typeof item.title === 'string' ? item.title : 'Study Update',
    body: typeof item.body === 'string' ? item.body : '',
    time: typeof item.time === 'string' ? item.time : 'Just now',
    unread: Boolean(item.unread),
    ...(sfSymbol ? { sfSymbol } : {}),
    ...(iconStyle ? { iconStyle } : {}),
    ...(typeof item.targetRoute === 'string' && item.targetRoute
      ? { targetRoute: item.targetRoute as RouteId }
      : {}),
    ...(typeof item.targetGrammarId === 'string' && item.targetGrammarId
      ? { targetGrammarId: item.targetGrammarId }
      : {}),
    ...(typeof item.createdAt === 'string' && item.createdAt ? { createdAt: item.createdAt } : {}),
  };
}

function normalizeNotificationsList(raw: unknown): NotificationItem[] {
  if (!Array.isArray(raw)) return [];
  return raw.filter(isPlainObject).map((item) => normalizeNotification(item as Partial<NotificationItem>));
}

function normalizeDateIso(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim().slice(0, 10);
  return /^\d{4}-\d{2}-\d{2}$/.test(trimmed) ? trimmed : null;
}

function normalizeCompletedStages(raw: unknown): Record<string, StageCompletionRecord> {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return {};
  const result: Record<string, StageCompletionRecord> = {};
  for (const [key, val] of Object.entries(raw as Record<string, unknown>)) {
    if (RESERVED_OBJECT_KEYS.has(key) || !val || typeof val !== 'object' || Array.isArray(val)) {
      continue;
    }
    const obj = val as Partial<StageCompletionRecord>;
    const stageId = typeof obj.stageId === 'string' && obj.stageId.trim() ? obj.stageId.trim() : key;
    if (!stageId || RESERVED_OBJECT_KEYS.has(stageId)) continue;
    const track = normalizeTrackKey(obj.track, 'jlpt');
    result[stageId] = {
      stageId,
      track,
      level: normalizeTrackLevel(track, typeof obj.level === 'string' ? obj.level : undefined),
      stars:
        typeof obj.stars === 'number' && Number.isFinite(obj.stars)
          ? Math.min(3, Math.max(0, Math.round(obj.stars)))
          : 0,
      bestAccuracy:
        typeof obj.bestAccuracy === 'number' && Number.isFinite(obj.bestAccuracy)
          ? Math.min(100, Math.max(0, Math.round(obj.bestAccuracy)))
          : 0,
      attempts:
        typeof obj.attempts === 'number' && Number.isFinite(obj.attempts)
          ? Math.max(1, Math.round(obj.attempts))
          : 1,
      xpEarned:
        typeof obj.xpEarned === 'number' && Number.isFinite(obj.xpEarned)
          ? Math.max(0, Math.round(obj.xpEarned))
          : 0,
      completedAt:
        typeof obj.completedAt === 'string' && obj.completedAt
          ? obj.completedAt
          : new Date().toISOString(),
    };
  }
  return result;
}

function normalizeDailyCheckins(raw: unknown): DailyCheckin[] {
  if (!Array.isArray(raw)) return [];
  const list: DailyCheckin[] = [];
  for (const item of raw) {
    if (!item || typeof item !== 'object' || Array.isArray(item)) continue;
    const obj = item as Partial<DailyCheckin>;
    const dateIso = normalizeDateIso(obj.dateIso);
    if (!dateIso) continue;
    list.push({
      dateIso,
      completedMinutes:
        typeof obj.completedMinutes === 'number' && Number.isFinite(obj.completedMinutes)
          ? Math.max(0, Math.round(obj.completedMinutes))
          : 0,
      reviewsCount:
        typeof obj.reviewsCount === 'number' && Number.isFinite(obj.reviewsCount)
          ? Math.max(0, Math.round(obj.reviewsCount))
          : 0,
    });
  }
  return list.slice(0, 60);
}

function isServerPayloadFreshEmpty(p: Partial<ProgressBackupPayload>): boolean {
  const created = p.profile?.createdAt;
  const updated = p.profile?.updatedAt;
  const untouchedAutoProfile = !created || !updated || created === updated;
  return (
    untouchedAutoProfile &&
    p.isFreshStart === true &&
    (p.xpEarned ?? 0) === 0 &&
    (p.reviewsCompletedToday ?? 0) === 0 &&
    (p.streakDays ?? 0) === 0 &&
    (p.savedGrammarIds?.length ?? 0) === 0 &&
    Object.keys(p.grammarProgress || {}).length === 0 &&
    Object.keys(p.completedStages || {}).length === 0 &&
    (p.customFlashcards?.length ?? 0) === 0 &&
    (p.customNews?.length ?? 0) === 0 &&
    Object.keys(p.customQuizzes || {}).length === 0 &&
    (p.customQuizSets?.length ?? 0) === 0 &&
    (p.readNewsIds?.length ?? 0) === 0 &&
    (p.quizAttempts?.length ?? 0) === 0 &&
    (p.listeningProgress?.length ?? 0) === 0 &&
    (p.practicedChars?.length ?? 0) === 0 &&
    (p.practicedCharDetails?.length ?? 0) === 0 &&
    (p.studyHistory?.length ?? 0) === 0 &&
    (p.dailyCheckins?.length ?? 0) === 0 &&
    (p.notifications?.length ?? 0) === 0 &&
    (p.chatMessages?.length ?? 0) === 0
  );
}

const UNAUTHORIZED_SYNC_ERROR = 'Unauthorized — set API Auth Token in Settings';

function hasLocalPayloadData(p: ProgressBackupPayload): boolean {
  return (
    !p.isFreshStart ||
    p.xpEarned > 0 ||
    p.reviewsCompletedToday > 0 ||
    p.streakDays > 0 ||
    Object.keys(p.grammarProgress).length > 0 ||
    Object.keys(p.completedStages || {}).length > 0 ||
    p.studyHistory.length > 0 ||
    (p.dailyCheckins?.length ?? 0) > 0 ||
    p.customFlashcards.length > 0 ||
    p.customNews.length > 0 ||
    Object.values(p.customQuizzes || {}).some((l) => Array.isArray(l) && l.length > 0) ||
    (p.customQuizSets?.length ?? 0) > 0 ||
    p.savedGrammarIds.length > 0 ||
    p.readNewsIds.length > 0 ||
    p.quizAttempts.length > 0 ||
    p.listeningProgress.length > 0 ||
    p.practicedChars.length > 0 ||
    (p.practicedCharDetails?.length ?? 0) > 0
  );
}

function computeSyncSignature(p: Omit<ProgressBackupPayload, 'exportedAt' | 'updatedAt' | 'profile'>): string {
  return JSON.stringify(p);
}

interface AppContextValue {
  route: RouteId;
  previousRoute: RouteId;
  routeStack: RouteId[];
  navDirection: NavDirection;
  canGoBack: boolean;
  backLabel: string;
  navigate: (to: RouteId, grammarId?: string) => void;
  goBack: () => void;
  activeTrack: TrackKey;
  setActiveTrack: (track: TrackKey) => void;
  currentLevelByTrack: Record<TrackKey, string>;
  currentTrackLevel: string;
  setCurrentLevelForTrack: (track: TrackKey, level: string) => void;
  advanceTrackLevel: (track: TrackKey) => string | null;
  isGrammarUnlocked: (grammar: GrammarPointItem) => boolean;
  isItemLevelUnlocked: (track: TrackKey, level?: string | null) => boolean;
  completedStages: Record<string, StageCompletionRecord>;
  xpToday: number;
  dailyXpGoal: number;
  setDailyXpGoal: (goal: number) => void;
  lastStreakDate: string | null;
  longestStreak: number;
  streakFreezes: number;
  streakCompletedToday: boolean;
  dailyCheckins: DailyCheckin[];
  activeStageId: string | null;
  startStagePractice: (stageId: string) => void;
  completeStagePractice: (
    stage: LessonStage,
    reward: StageRewardResult,
    exercisesSummary?: StageExerciseSummary[]
  ) => StageCompletionOutcome;
  darkMode: boolean;
  setDarkMode: (dark: boolean) => void;
  selectedGrammarId: string;
  setSelectedGrammarId: (id: string) => void;
  curriculum: CurriculumBundle;
  curriculumSource: 'mongodb' | 'fallback' | 'cache';
  grammarPoints: GrammarPointItem[];
  selectedGrammar: GrammarPointItem;
  recordSrsReview: (grammarId: string, rating: SrsRating) => GrammarProgressEntry | null;
  savedGrammarIds: string[];
  toggleSavedGrammar: (id: string) => boolean;
  customFlashcards: FlashcardItem[];
  addCustomFlashcard: (card: Omit<FlashcardItem, 'id'>) => void;
  deleteCustomFlashcard: (id: string) => void;
  flashcardSourceMode: FlashcardSourceMode;
  setFlashcardSourceMode: (mode: FlashcardSourceMode) => void;
  customNews: NewsArticle[];
  addCustomNews: (article: Omit<NewsArticle, 'id'>) => void;
  readNewsIds: string[];
  markNewsRead: (articleId: string) => void;
  customQuizzes: Partial<Record<TrackKey, QuizQuestion[]>>;
  addCustomQuiz: (track: TrackKey, questions: QuizQuestion[]) => void;
  quizAttempts: QuizAttempt[];
  recordQuizAttempt: (attempt: Omit<QuizAttempt, 'id' | 'completedAt'>) => void;
  listeningProgress: ListeningProgress[];
  recordListeningProgress: (entry: {
    track: TrackKey;
    episodeId: string;
    comprehensionPassed?: boolean;
    selectedAnswer?: number | null;
    shadowScore?: number;
  }) => void;
  practicedChars: string[];
  markCharPracticed: (charKey: string) => void;
  voicePreset: VoicePreset;
  setVoicePreset: (preset: VoicePreset) => void;
  srsMultiplier: SrsMultiplier;
  setSrsMultiplier: (mult: SrsMultiplier) => void;
  vacationMode: boolean;
  setVacationMode: (on: boolean) => void;
  hapticsEnabled: boolean;
  setHapticsEnabled: (on: boolean) => void;
  haptic: (style?: HapticStyle) => void;
  translationLang: TranslationLang;
  setTranslationLang: (lang: TranslationLang) => void;
  furiganaOn: boolean;
  setFuriganaOn: (on: boolean) => void;
  learnerName: string;
  setLearnerName: (name: string) => void;
  dailyGoalMinutes: number;
  setDailyGoalMinutes: (mins: number) => void;
  weeklyCheckins: boolean[];
  toggleTodayCheckin: () => void;
  studyHistory: StudyHistoryEntry[];
  addStudyHistory: (entry: Omit<StudyHistoryEntry, 'id' | 'dateLabel'>) => void;
  notifications: NotificationItem[];
  unreadCount: number;
  markAllNotificationsRead: () => void;
  markNotificationRead: (id: string) => void;
  dismissNotification: (id: string) => void;
  xpEarned: number;
  addXp: (amount: number) => void;
  reviewsCompletedToday: number;
  incrementReviewsCompleted: () => void;
  chatMessages: ChatMessage[];
  setChatMessages: React.Dispatch<React.SetStateAction<ChatMessage[]>>;
  toastMessage: string | null;
  showToast: (msg: string) => void;
  exportProgressJson: () => string;
  importProgressJson: (raw: string) => Promise<{ ok: boolean; error?: string }>;
  resetAllProgress: () => void;
  syncStatus: SyncStatus;
  lastSyncedAt: string | null;
  lastSyncError: string | null;
  cloudHealth: CloudHealthInfo | null;
  geminiConfigured: boolean;
  syncNow: () => Promise<boolean>;
  pullFromCloud: () => Promise<boolean>;
  pushToCloud: () => Promise<boolean>;
  backendServerUrl: string;
  setBackendServerUrl: (url: string) => string;
  apiAuthToken: string;
  setApiAuthToken: (token: string) => string;
  geminiApiKey: string;
  setGeminiApiKey: (key: string) => void;
  geminiModel: string;
  setGeminiModel: (model: string) => void;
  elevenLabsApiKey: string;
  setElevenLabsApiKey: (key: string) => void;
  elevenLabsVoiceId: string;
  setElevenLabsVoiceId: (voiceId: string) => void;
  elevenLabsModel: string;
  setElevenLabsModel: (model: string) => void;
  isFreshStart: boolean;
  streakDays: number;
}

const AppContext = createContext<AppContextValue | null>(null);

function readStorage<T>(key: string, fallback: T): T {
  try {
    const raw = localStorage.getItem(key);
    if (raw === null) return fallback;
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

function writeStorage(key: string, value: unknown): void {
  try {
    localStorage.setItem(key, typeof value === 'string' ? value : JSON.stringify(value));
  } catch {
    // ignore quota / private mode errors
  }
}

function removeStorage(key: string): void {
  try {
    localStorage.removeItem(key);
  } catch {
    // ignore storage errors
  }
}

function readArrayStorage<T>(key: string, fallback: T[]): T[] {
  const parsed = readStorage<unknown>(key, null);
  return Array.isArray(parsed) ? (parsed as T[]) : fallback;
}

function readOptionalArrayStorage(key: string): unknown[] | undefined {
  const parsed = readStorage<unknown>(key, undefined);
  return Array.isArray(parsed) ? parsed : undefined;
}

function readNumberStorage(key: string, fallback: number): number {
  const parsed = readStorage<unknown>(key, fallback);
  return typeof parsed === 'number' && Number.isFinite(parsed) ? parsed : fallback;
}

function readRecordStorage<T>(key: string, fallback: Record<string, T>): Record<string, T> {
  const parsed = readStorage<unknown>(key, null);
  return isPlainObject(parsed) ? (parsed as Record<string, T>) : fallback;
}

function readStringStorage(key: string, fallback: string): string {
  try {
    return localStorage.getItem(key) || fallback;
  } catch {
    return fallback;
  }
}

const PENDING_PUSH_KEY = 'bunpro_pending_push_v1';
const PENDING_REPLACE_PUSH_KEY = 'bunpro_pending_replace_push_v1';

function hasPendingReplacePush(): boolean {
  return readStringStorage(PENDING_REPLACE_PUSH_KEY, 'false') === 'true';
}

function readOptionalStringStorage(key: string): string | null {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
}

const EXISTING_PROGRESS_KEYS = [
  'bunpro_fresh_start_v1',
  'bunpro_xp_earned',
  'bunpro_streak_days',
  'bunpro_grammar_progress_v1',
  'bunpro_completed_stages_v1',
  'bunpro_study_history_v1',
] as const;

function hasExistingLocalProgress(): boolean {
  try {
    return EXISTING_PROGRESS_KEYS.some((key) => localStorage.getItem(key) !== null);
  } catch {
    return false;
  }
}

function normalizeTrackKey(raw: unknown, fallback: TrackKey = 'jlpt'): TrackKey {
  return raw === 'jlpt' || raw === 'toeic' || raw === 'hsk' || raw === 'topik'
    ? raw
    : fallback;
}

function normalizeVoicePreset(raw: unknown, fallback: VoicePreset = 'keiko'): VoicePreset {
  return raw === 'keiko' || raw === 'kenji' || raw === 'haruka' ? raw : fallback;
}

function normalizeMultiplier(raw: unknown, fallback: SrsMultiplier = '1.0x'): SrsMultiplier {
  return raw === '0.75x' || raw === '1.0x' || raw === '1.25x' || raw === '1.5x'
    ? raw
    : fallback;
}

function normalizeTranslationLang(
  raw: unknown,
  fallback: TranslationLang = 'English'
): TranslationLang {
  return raw === 'English' || raw === 'Vietnamese' || raw === 'Japanese' ? raw : fallback;
}

export function AppProvider({ children }: { children: React.ReactNode }) {
  const [isLegacyProfile] = useState<boolean>(() => {
    if (!hasExistingLocalProgress()) {
      writeStorage('bunpro_fresh_start_v1', 'true');
      return false;
    }
    return readStringStorage('bunpro_fresh_start_v1', 'false') !== 'true';
  });
  const [routeStack, setRouteStack] = useState<RouteId[]>(['review']);
  const [navDirection, setNavDirection] = useState<NavDirection>('tab');

  const route = routeStack[routeStack.length - 1] || 'review';
  const previousRoute =
    routeStack.length > 1 ? routeStack[routeStack.length - 2] : 'review';
  const canGoBack = routeStack.length > 1 && !PRIMARY_TAB_ROUTES.includes(route);
  const backLabel = ROUTE_TITLES[previousRoute] || 'Back';

  const [curriculum, setCurriculum] = useState<CurriculumBundle>(() => {
    const cached = readStorage<unknown>('bunpro_curriculum_v1', null);
    const merged = mergeCurriculumBundle(cached);
    return merged ?? buildLocalCurriculum();
  });
  const [curriculumSource, setCurriculumSource] = useState<'mongodb' | 'fallback' | 'cache'>(() => {
    const cached = readStorage<unknown>('bunpro_curriculum_v1', null);
    return mergeCurriculumBundle(cached) ? 'cache' : 'fallback';
  });

  const [activeTrack, setActiveTrackState] = useState<TrackKey>(() =>
    normalizeTrackKey(readStringStorage('bunpro_active_track', 'jlpt'))
  );
  const [currentLevelByTrack, setCurrentLevelByTrackState] = useState<Record<TrackKey, string>>(() =>
    normalizeLevelMap(readRecordStorage<string>('bunpro_current_levels_v1', {}) as Partial<Record<TrackKey, string>>)
  );
  const [darkMode, setDarkModeState] = useState<boolean>(
    () => readStringStorage('bunpro_dark_mode', 'false') === 'true'
  );
  const [selectedGrammarId, setSelectedGrammarId] = useState<string>(() => {
    const initialTrack = normalizeTrackKey(readStringStorage('bunpro_active_track', 'jlpt'));
    const initialLevels = normalizeLevelMap(
      readRecordStorage<string>('bunpro_current_levels_v1', {}) as Partial<Record<TrackKey, string>>
    );
    const firstUnlocked = curriculum.grammarPoints.find(
      (g) => g.track === initialTrack && isLevelUnlocked(initialTrack, g.level, initialLevels[initialTrack])
    );
    return firstUnlocked?.id || 'jlpt-n5-wa';
  });
  const [grammarProgress, setGrammarProgress] = useState<Record<string, GrammarProgressEntry>>(() =>
    sanitizeGrammarProgress(readRecordStorage<unknown>('bunpro_grammar_progress_v1', {}))
  );
  const [savedGrammarIds, setSavedGrammarIds] = useState<string[]>(() =>
    readArrayStorage<unknown>(
      'bunpro_saved_grammar_ids',
      isLegacyProfile ? DEFAULT_SAVED_IDS : []
    ).filter((s): s is string => typeof s === 'string')
  );
  const [customFlashcards, setCustomFlashcards] = useState<FlashcardItem[]>(() =>
    sanitizeCustomFlashcards(readArrayStorage<unknown>('bunpro_custom_flashcards_v2', []))
  );
  const [flashcardSourceMode, setFlashcardSourceMode] = useState<FlashcardSourceMode>('deck');
  const [customNews, setCustomNews] = useState<NewsArticle[]>(() =>
    sanitizeCustomNews(readArrayStorage<unknown>('bunpro_custom_news_v2', []))
  );
  const [readNewsIds, setReadNewsIds] = useState<string[]>(() =>
    readArrayStorage<unknown>('bunpro_read_news_ids_v1', []).filter(
      (s): s is string => typeof s === 'string'
    )
  );
  const [customQuizzes, setCustomQuizzes] = useState<Partial<Record<TrackKey, QuizQuestion[]>>>(() =>
    sanitizeCustomQuizzes(readRecordStorage<unknown>('bunpro_custom_quizzes_v2', {}))
  );
  const [customQuizSets, setCustomQuizSets] = useState<CustomQuizSet[] | undefined>(() =>
    sanitizeOptionalPlainArray<CustomQuizSet>(readOptionalArrayStorage('bunpro_custom_quiz_sets_v1'))
  );
  const [quizAttempts, setQuizAttempts] = useState<QuizAttempt[]>(() =>
    sanitizePlainArray<QuizAttempt>(readArrayStorage<unknown>('bunpro_quiz_attempts_v1', []))
  );
  const [listeningProgress, setListeningProgress] = useState<ListeningProgress[]>(() =>
    sanitizePlainArray<ListeningProgress>(
      readArrayStorage<unknown>('bunpro_listening_progress_v1', [])
    )
  );
  const [practicedChars, setPracticedChars] = useState<string[]>(() =>
    readArrayStorage<unknown>('bunpro_practiced_chars_v1', []).filter(
      (s): s is string => typeof s === 'string'
    )
  );
  const [practicedCharDetails, setPracticedCharDetails] = useState<PracticedCharEntry[] | undefined>(
    () =>
      sanitizeOptionalPlainArray<PracticedCharEntry>(
        readOptionalArrayStorage('bunpro_practiced_char_details_v1')
      )
  );
  const [voicePreset, setVoicePresetState] = useState<VoicePreset>(() =>
    normalizeVoicePreset(readStringStorage('bunpro_voice_preset', 'keiko'))
  );
  const [srsMultiplier, setSrsMultiplierState] = useState<SrsMultiplier>(() =>
    normalizeMultiplier(readStringStorage('bunpro_srs_multiplier', '1.0x'))
  );
  const [vacationMode, setVacationModeState] = useState<boolean>(
    () => readStringStorage('bunpro_vacation_mode', 'false') === 'true'
  );
  const [hapticsEnabled, setHapticsEnabledState] = useState<boolean>(
    () => readStringStorage('bunpro_haptics_enabled', 'true') !== 'false'
  );
  const [translationLang, setTranslationLangState] = useState<TranslationLang>(() =>
    normalizeTranslationLang(readStringStorage('bunpro_translation_lang', 'English'))
  );
  const [furiganaOn, setFuriganaOnState] = useState<boolean>(
    () => readStringStorage('bunpro_furigana_on', 'true') !== 'false'
  );
  const [learnerName, setLearnerNameState] = useState<string>(() =>
    readStringStorage('bunpro_learner_name', 'Kenji')
  );
  const [dailyGoalMinutes, setDailyGoalMinutesState] = useState<number>(() =>
    Math.min(240, Math.max(5, Math.round(readNumberStorage('bunpro_daily_goal_mins', 20))))
  );
  const [weeklyCheckins, setWeeklyCheckins] = useState<boolean[]>(() => {
    const fallback = isLegacyProfile
      ? [true, true, true, false, false, false, false]
      : [false, false, false, false, false, false, false];
    const stored = readArrayStorage<unknown>('bunpro_weekly_checkins', fallback);
    return stored.length === 7 ? stored.map(Boolean) : fallback;
  });
  const [studyHistory, setStudyHistory] = useState<StudyHistoryEntry[]>(() =>
    sanitizeStudyHistory(
      readArrayStorage<unknown>(
        'bunpro_study_history_v1',
        isLegacyProfile ? INITIAL_STUDY_HISTORY : []
      )
    )
  );
  const [notifications, setNotifications] = useState<NotificationItem[]>(() =>
    normalizeNotificationsList(
      readArrayStorage<unknown>(
        'bunpro_notifications_v2',
        isLegacyProfile ? INITIAL_NOTIFICATIONS : []
      )
    )
  );
  const [xpEarned, setXpEarned] = useState<number>(() =>
    Math.max(0, Math.round(readNumberStorage('bunpro_xp_earned', isLegacyProfile ? 240 : 0)))
  );
  const [reviewsCompletedToday, setReviewsCompletedToday] = useState<number>(() =>
    Math.max(0, Math.round(readNumberStorage('bunpro_reviews_today', isLegacyProfile ? 18 : 0)))
  );
  const [chatMessages, setChatMessages] = useState<ChatMessage[]>(() => {
    const stored = sanitizeChatMessages(readArrayStorage<unknown>('bunpro_chat_messages_v1', []));
    return stored.length > 0 ? stored : [WELCOME_CHAT_MESSAGE];
  });
  const [toastMessage, setToastMessage] = useState<string | null>(null);

  const [backendServerUrl, setBackendServerUrlState] = useState<string>(() =>
    getStoredBackendUrl()
  );
  const backendServerUrlRef = useRef<string>(backendServerUrl);
  backendServerUrlRef.current = backendServerUrl;

  // shortcut: single-user SPA keeps the API auth token and optional client API keys in localStorage without server session cookies.
  const [apiAuthToken, setApiAuthTokenState] = useState<string>(() =>
    getStoredApiAuthToken()
  );
  const apiAuthTokenRef = useRef<string>(apiAuthToken);
  apiAuthTokenRef.current = apiAuthToken;

  const [geminiApiKey, setGeminiApiKeyState] = useState<string>(() =>
    readStringStorage('bunpro_ai_gemini_key', '')
  );
  const [geminiModel, setGeminiModelState] = useState<string>(() =>
    readStringStorage('bunpro_ai_gemini_model', 'gemini-2.5-flash')
  );
  const [elevenLabsApiKey, setElevenLabsApiKeyState] = useState<string>(() =>
    readStringStorage('bunpro_elevenlabs_api_key', '')
  );
  const [elevenLabsVoiceId, setElevenLabsVoiceIdState] = useState<string>(() =>
    readStringStorage('bunpro_elevenlabs_voice_id', '')
  );
  const [elevenLabsModel, setElevenLabsModelState] = useState<string>(() =>
    readStringStorage('bunpro_elevenlabs_model', 'eleven_multilingual_v2')
  );
  const [isFreshStart, setIsFreshStart] = useState<boolean>(() => !isLegacyProfile);
  const [streakDays, setStreakDays] = useState<number>(() =>
    Math.max(0, Math.round(readNumberStorage('bunpro_streak_days', isLegacyProfile ? 28 : 0)))
  );
  const [completedStages, setCompletedStages] = useState<Record<string, StageCompletionRecord>>(() =>
    normalizeCompletedStages(readStorage<unknown>('bunpro_completed_stages_v1', {}))
  );
  const [xpToday, setXpToday] = useState<number>(() =>
    Math.max(0, Math.round(readNumberStorage('bunpro_xp_today_v1', 0)))
  );
  const [dailyXpGoal, setDailyXpGoalState] = useState<number>(() => {
    const raw = readNumberStorage('bunpro_daily_xp_goal_v1', DEFAULT_DAILY_XP_GOAL);
    return Math.min(500, Math.max(10, Math.round(raw)));
  });
  const [lastStreakDate, setLastStreakDate] = useState<string | null>(() =>
    normalizeDateIso(readOptionalStringStorage('bunpro_last_streak_date_v1'))
  );
  const [longestStreak, setLongestStreak] = useState<number>(() => {
    const storedLongest = readNumberStorage('bunpro_longest_streak_v1', 0);
    const storedStreak = readNumberStorage('bunpro_streak_days', isLegacyProfile ? 28 : 0);
    return Math.max(Math.max(0, Math.round(storedLongest)), Math.max(0, Math.round(storedStreak)));
  });
  const [streakFreezes, setStreakFreezes] = useState<number>(() => {
    const raw = readNumberStorage('bunpro_streak_freezes_v1', DEFAULT_STREAK_FREEZES);
    return Math.min(10, Math.max(0, Math.round(raw)));
  });
  const [dailyCheckins, setDailyCheckins] = useState<DailyCheckin[]>(() =>
    normalizeDailyCheckins(readStorage<unknown>('bunpro_daily_checkins_v1', []))
  );
  const [activeStageId, setActiveStageId] = useState<string | null>(null);

  // Refs for synchronous access in streak/XP activity updates
  const streakDaysRef = useRef<number>(streakDays);
  streakDaysRef.current = streakDays;
  const longestStreakRef = useRef<number>(longestStreak);
  longestStreakRef.current = longestStreak;
  const xpTodayRef = useRef<number>(xpToday);
  xpTodayRef.current = xpToday;
  const dailyXpGoalRef = useRef<number>(dailyXpGoal);
  dailyXpGoalRef.current = dailyXpGoal;
  const lastStreakDateRef = useRef<string | null>(lastStreakDate);
  lastStreakDateRef.current = lastStreakDate;
  const streakFreezesRef = useRef<number>(streakFreezes);
  streakFreezesRef.current = streakFreezes;
  const vacationModeRef = useRef<boolean>(vacationMode);
  vacationModeRef.current = vacationMode;
  const completedStagesRef = useRef<Record<string, StageCompletionRecord>>(completedStages);
  completedStagesRef.current = completedStages;
  const grammarProgressRef = useRef<Record<string, GrammarProgressEntry>>(grammarProgress);
  grammarProgressRef.current = grammarProgress;
  const weeklyCheckinsRef = useRef<boolean[]>(weeklyCheckins);
  weeklyCheckinsRef.current = weeklyCheckins;
  const reviewsCompletedTodayRef = useRef<number>(reviewsCompletedToday);
  reviewsCompletedTodayRef.current = reviewsCompletedToday;
  const reviewsDateRef = useRef<string | null>(
    normalizeDateIso(readOptionalStringStorage('bunpro_reviews_date_v1'))
  );

  // Cloud Sync state
  const [syncStatus, setSyncStatus] = useState<SyncStatus>('syncing');
  const [lastSyncedAt, setLastSyncedAt] = useState<string | null>(() =>
    readOptionalStringStorage('bunpro_last_synced_at_v1')
  );
  const [lastSyncError, setLastSyncError] = useState<string | null>(null);
  const [cloudHealth, setCloudHealth] = useState<CloudHealthInfo | null>(null);

  const selectedGrammarIdRef = useRef<string>(selectedGrammarId);
  selectedGrammarIdRef.current = selectedGrammarId;
  const hasBootstrappedRef = useRef(false);
  const skipNextReconcileSigRef = useRef(false);
  const pushRequestSeqRef = useRef(0);
  const debounceTimerRef = useRef<number | null>(null);

  // Reconcile daily XP, daily reviews, and calendar streak on mount
  useEffect(() => {
    const todayIso = getLocalDateIso();
    const reconciled = reconcileStreakOnLaunch(
      {
        streakDays: streakDaysRef.current,
        longestStreak: longestStreakRef.current,
        xpToday: xpTodayRef.current,
        dailyXpGoal: dailyXpGoalRef.current,
        lastStreakDate: lastStreakDateRef.current,
        streakFreezes: streakFreezesRef.current,
      },
      todayIso,
      vacationModeRef.current
    );

    let didReconcileChange = false;
    if (reconciled.streakDays !== streakDaysRef.current) {
      streakDaysRef.current = reconciled.streakDays;
      setStreakDays(reconciled.streakDays);
      writeStorage('bunpro_streak_days', reconciled.streakDays);
      didReconcileChange = true;
    }
    if (reconciled.longestStreak !== longestStreakRef.current) {
      longestStreakRef.current = reconciled.longestStreak;
      setLongestStreak(reconciled.longestStreak);
      writeStorage('bunpro_longest_streak_v1', reconciled.longestStreak);
      didReconcileChange = true;
    }
    if (reconciled.xpToday !== xpTodayRef.current) {
      xpTodayRef.current = reconciled.xpToday;
      setXpToday(reconciled.xpToday);
      writeStorage('bunpro_xp_today_v1', reconciled.xpToday);
      didReconcileChange = true;
    }
    if (reconciled.streakFreezes !== streakFreezesRef.current) {
      streakFreezesRef.current = reconciled.streakFreezes;
      setStreakFreezes(reconciled.streakFreezes);
      writeStorage('bunpro_streak_freezes_v1', reconciled.streakFreezes);
      didReconcileChange = true;
    }
    if (reviewsDateRef.current !== todayIso) {
      const hadReviewsToday = reviewsCompletedTodayRef.current > 0;
      if (hadReviewsToday) {
        reviewsCompletedTodayRef.current = 0;
        setReviewsCompletedToday(0);
        writeStorage('bunpro_reviews_today', 0);
        didReconcileChange = true;
      }
      if (hadReviewsToday || reviewsDateRef.current !== null) {
        reviewsDateRef.current = todayIso;
        writeStorage('bunpro_reviews_date_v1', todayIso);
      }
    }
    if (didReconcileChange) {
      skipNextReconcileSigRef.current = true;
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const haptic = useCallback(
    (style: HapticStyle = 'light') => {
      triggerHaptic(style, hapticsEnabled);
    },
    [hapticsEnabled]
  );

  const showToast = useCallback((msg: string) => {
    setToastMessage(msg);
  }, []);

  useEffect(() => {
    if (!toastMessage) return;
    const t = window.setTimeout(() => setToastMessage(null), 2200);
    return () => window.clearTimeout(t);
  }, [toastMessage]);

  useEffect(() => {
    writeStorage('bunpro_chat_messages_v1', chatMessages);
  }, [chatMessages]);

  useEffect(() => {
    const root = document.documentElement;
    root.setAttribute('data-track', activeTrack);
    if (darkMode) {
      root.classList.add('dark');
    } else {
      root.classList.remove('dark');
    }
    const metaTheme = document.querySelector('meta[name="theme-color"]');
    if (metaTheme) {
      const color = darkMode
        ? TRACK_THEME_COLORS[activeTrack].dark
        : TRACK_THEME_COLORS[activeTrack].light;
      metaTheme.setAttribute('content', color);
    }
  }, [activeTrack, darkMode]);

  const grammarPoints = useMemo(
    () =>
      curriculum.grammarPoints.map((g) => {
        const override = grammarProgress[g.id];
        if (!override && isFreshStart) {
          return {
            ...g,
            srsStage: 'SRS Stage 1',
            srsStageNum: 1,
            score: 0,
            status: 'pending' as const,
            reviewsCount: 0,
            retention: '0.0%',
          };
        }
        return mergeGrammarWithProgress(g, override);
      }),
    [curriculum.grammarPoints, grammarProgress, isFreshStart]
  );

  const buildUnsignedPayload = useCallback(
    (): Omit<ProgressBackupPayload, 'exportedAt' | 'updatedAt' | 'profile'> => ({
      version: 2,
      learnerName,
      activeTrack,
      currentLevelByTrack,
      xpEarned,
      reviewsCompletedToday,
      srsMultiplier,
      dailyGoalMinutes,
      savedGrammarIds,
      grammarProgress,
      customFlashcards,
      customNews,
      customQuizzes,
      ...(customQuizSets !== undefined ? { customQuizSets } : {}),
      readNewsIds,
      quizAttempts,
      listeningProgress,
      practicedChars,
      ...(practicedCharDetails !== undefined ? { practicedCharDetails } : {}),
      studyHistory,
      dailyCheckins,
      weeklyCheckins,
      notifications,
      chatMessages,
      streakDays,
      isFreshStart,
      darkMode,
      voicePreset,
      vacationMode,
      hapticsEnabled,
      translationLang,
      furiganaOn,
      completedStages,
      xpToday,
      dailyXpGoal,
      lastStreakDate,
      longestStreak,
      streakFreezes,
    }),
    [
      learnerName,
      activeTrack,
      currentLevelByTrack,
      xpEarned,
      reviewsCompletedToday,
      srsMultiplier,
      dailyGoalMinutes,
      savedGrammarIds,
      grammarProgress,
      customFlashcards,
      customNews,
      customQuizzes,
      customQuizSets,
      readNewsIds,
      quizAttempts,
      listeningProgress,
      practicedChars,
      practicedCharDetails,
      studyHistory,
      dailyCheckins,
      weeklyCheckins,
      notifications,
      chatMessages,
      streakDays,
      isFreshStart,
      darkMode,
      voicePreset,
      vacationMode,
      hapticsEnabled,
      translationLang,
      furiganaOn,
      completedStages,
      xpToday,
      dailyXpGoal,
      lastStreakDate,
      longestStreak,
      streakFreezes,
    ]
  );

  const payloadSignature = useMemo(
    () => computeSyncSignature(buildUnsignedPayload()),
    [buildUnsignedPayload]
  );
  const payloadSignatureRef = useRef(payloadSignature);
  payloadSignatureRef.current = payloadSignature;
  const lastAppliedSignatureRef = useRef<string>(payloadSignature);

  const buildProgressBackupPayload = useCallback(
    (): ProgressBackupPayload => ({
      ...buildUnsignedPayload(),
      exportedAt: new Date().toISOString(),
    }),
    [buildUnsignedPayload]
  );

  const buildPayloadRef = useRef(buildProgressBackupPayload);
  buildPayloadRef.current = buildProgressBackupPayload;

  const applyBackupPayload = useCallback(
    (rawInput: Record<string, unknown>): ProgressBackupPayload => {
      const profileRecord = isPlainObject(rawInput.profile) ? rawInput.profile : null;
      const rawLearnerName = rawInput.learnerName ?? profileRecord?.learnerName;
      const nextLearnerName =
        typeof rawLearnerName === 'string' && rawLearnerName.trim()
          ? rawLearnerName.trim()
          : 'Kenji';
      const nextActiveTrack = normalizeTrackKey(
        rawInput.activeTrack ?? profileRecord?.activeTrack,
        'jlpt'
      );
      const rawLevels =
        (rawInput.currentLevelByTrack as Partial<Record<TrackKey, string>> | undefined) ??
        (profileRecord?.currentLevelByTrack as Partial<Record<TrackKey, string>> | undefined) ??
        null;
      const nextCurrentLevelByTrack = normalizeLevelMap(rawLevels);
      const rawXpEarned = rawInput.xpEarned ?? profileRecord?.xpEarned;
      const nextXpEarned =
        typeof rawXpEarned === 'number' && Number.isFinite(rawXpEarned)
          ? Math.max(0, Math.round(rawXpEarned))
          : 0;
      const parsedReviewsCompletedToday =
        typeof rawInput.reviewsCompletedToday === 'number' &&
        Number.isFinite(rawInput.reviewsCompletedToday)
          ? Math.max(0, Math.round(rawInput.reviewsCompletedToday))
          : 0;
      const todayIso = getLocalDateIso();
      const payloadTimestamp =
        (typeof rawInput.updatedAt === 'string' && rawInput.updatedAt) ||
        (typeof rawInput.exportedAt === 'string' && rawInput.exportedAt) ||
        null;
      const parsedPayloadDate = payloadTimestamp ? new Date(payloadTimestamp) : null;
      const nextReviewsDate =
        parsedPayloadDate && !Number.isNaN(parsedPayloadDate.getTime())
          ? getLocalDateIso(parsedPayloadDate)
          : todayIso;
      const nextReviewsCompletedToday =
        nextReviewsDate === todayIso ? parsedReviewsCompletedToday : 0;
      const nextSrsMultiplier = normalizeMultiplier(
        rawInput.srsMultiplier ?? profileRecord?.srsMultiplier,
        '1.0x'
      );
      const rawDailyGoalMinutes = rawInput.dailyGoalMinutes ?? profileRecord?.dailyGoalMinutes;
      const nextDailyGoalMinutes =
        typeof rawDailyGoalMinutes === 'number' &&
        Number.isFinite(rawDailyGoalMinutes)
          ? Math.min(240, Math.max(5, Math.round(rawDailyGoalMinutes)))
          : 20;
      const nextSavedGrammarIds = Array.isArray(rawInput.savedGrammarIds)
        ? rawInput.savedGrammarIds.filter((s): s is string => typeof s === 'string')
        : [];
      const nextGrammarProgress = sanitizeGrammarProgress(rawInput.grammarProgress);
      const nextCustomFlashcards = sanitizeCustomFlashcards(rawInput.customFlashcards);
      const nextCustomNews = sanitizeCustomNews(rawInput.customNews);
      const nextCustomQuizzes = sanitizeCustomQuizzes(rawInput.customQuizzes);
      const nextCustomQuizSets = sanitizeOptionalPlainArray<CustomQuizSet>(rawInput.customQuizSets);
      const nextReadNewsIds = Array.isArray(rawInput.readNewsIds)
        ? rawInput.readNewsIds.filter((s): s is string => typeof s === 'string')
        : [];
      const nextQuizAttempts = sanitizePlainArray<QuizAttempt>(rawInput.quizAttempts);
      const nextListeningProgress = sanitizePlainArray<ListeningProgress>(rawInput.listeningProgress);
      const nextPracticedChars = Array.isArray(rawInput.practicedChars)
        ? rawInput.practicedChars.filter((s): s is string => typeof s === 'string')
        : [];
      const nextPracticedCharDetails = sanitizeOptionalPlainArray<PracticedCharEntry>(
        rawInput.practicedCharDetails
      );
      const nextStudyHistory = sanitizeStudyHistory(rawInput.studyHistory);
      const nextDailyCheckins = normalizeDailyCheckins(rawInput.dailyCheckins);
      const nextWeeklyCheckins =
        Array.isArray(rawInput.weeklyCheckins) && rawInput.weeklyCheckins.length === 7
          ? rawInput.weeklyCheckins.map(Boolean)
          : [false, false, false, false, false, false, false];
      const nextNotifications = normalizeNotificationsList(rawInput.notifications);
      const rawChat = sanitizeChatMessages(rawInput.chatMessages);
      const nextChatMessages = rawChat.length > 0 ? rawChat : [WELCOME_CHAT_MESSAGE];
      const rawStreakDays = rawInput.streakDays ?? profileRecord?.streakDays;
      const parsedStreakDays =
        typeof rawStreakDays === 'number' && Number.isFinite(rawStreakDays)
          ? Math.max(0, Math.round(rawStreakDays))
          : 0;
      const rawIsFreshStart = rawInput.isFreshStart ?? profileRecord?.isFreshStart;
      const nextIsFreshStart =
        typeof rawIsFreshStart === 'boolean' ? rawIsFreshStart : false;
      const nextDarkMode =
        typeof rawInput.darkMode === 'boolean' ? rawInput.darkMode : false;
      const nextVoicePreset = normalizeVoicePreset(rawInput.voicePreset, 'keiko');
      const nextVacationMode =
        typeof rawInput.vacationMode === 'boolean' ? rawInput.vacationMode : false;
      const nextHapticsEnabled =
        typeof rawInput.hapticsEnabled === 'boolean' ? rawInput.hapticsEnabled : true;
      const nextTranslationLang = normalizeTranslationLang(rawInput.translationLang, 'English');
      const nextFuriganaOn =
        typeof rawInput.furiganaOn === 'boolean' ? rawInput.furiganaOn : true;

      const nextCompletedStages = normalizeCompletedStages(
        rawInput.completedStages ?? profileRecord?.completedStages
      );
      const rawXpToday = rawInput.xpToday ?? profileRecord?.xpToday;
      const parsedXpToday =
        typeof rawXpToday === 'number' && Number.isFinite(rawXpToday)
          ? Math.max(0, Math.round(rawXpToday))
          : 0;
      const rawDailyXpGoal = rawInput.dailyXpGoal ?? profileRecord?.dailyXpGoal;
      const parsedDailyXpGoal =
        typeof rawDailyXpGoal === 'number' && Number.isFinite(rawDailyXpGoal)
          ? Math.min(500, Math.max(10, Math.round(rawDailyXpGoal)))
          : DEFAULT_DAILY_XP_GOAL;
      const parsedLastStreakDate = normalizeDateIso(
        rawInput.lastStreakDate ?? profileRecord?.lastStreakDate
      );
      const rawLongestStreak = rawInput.longestStreak ?? profileRecord?.longestStreak;
      const parsedLongestStreak = Math.max(
        parsedStreakDays,
        typeof rawLongestStreak === 'number' && Number.isFinite(rawLongestStreak)
          ? Math.max(0, Math.round(rawLongestStreak))
          : 0
      );
      const rawStreakFreezes = rawInput.streakFreezes ?? profileRecord?.streakFreezes;
      const parsedStreakFreezes =
        typeof rawStreakFreezes === 'number' && Number.isFinite(rawStreakFreezes)
          ? Math.min(10, Math.max(0, Math.round(rawStreakFreezes)))
          : DEFAULT_STREAK_FREEZES;

      const reconciledStreak = reconcileStreakOnLaunch(
        {
          streakDays: parsedStreakDays,
          longestStreak: parsedLongestStreak,
          xpToday: parsedXpToday,
          dailyXpGoal: parsedDailyXpGoal,
          lastStreakDate: parsedLastStreakDate,
          streakFreezes: parsedStreakFreezes,
        },
        todayIso,
        nextVacationMode
      );
      const nextStreakDays = reconciledStreak.streakDays;
      const nextLongestStreak = reconciledStreak.longestStreak;
      const nextXpToday = reconciledStreak.xpToday;
      const nextDailyXpGoal = reconciledStreak.dailyXpGoal;
      const nextLastStreakDate = reconciledStreak.lastStreakDate;
      const nextStreakFreezes = reconciledStreak.streakFreezes;

      const unsigned: Omit<ProgressBackupPayload, 'exportedAt' | 'updatedAt' | 'profile'> = {
        version: 2,
        learnerName: nextLearnerName,
        activeTrack: nextActiveTrack,
        currentLevelByTrack: nextCurrentLevelByTrack,
        xpEarned: nextXpEarned,
        reviewsCompletedToday: nextReviewsCompletedToday,
        srsMultiplier: nextSrsMultiplier,
        dailyGoalMinutes: nextDailyGoalMinutes,
        savedGrammarIds: nextSavedGrammarIds,
        grammarProgress: nextGrammarProgress,
        customFlashcards: nextCustomFlashcards,
        customNews: nextCustomNews,
        customQuizzes: nextCustomQuizzes,
        ...(nextCustomQuizSets !== undefined ? { customQuizSets: nextCustomQuizSets } : {}),
        readNewsIds: nextReadNewsIds,
        quizAttempts: nextQuizAttempts,
        listeningProgress: nextListeningProgress,
        practicedChars: nextPracticedChars,
        ...(nextPracticedCharDetails !== undefined
          ? { practicedCharDetails: nextPracticedCharDetails }
          : {}),
        studyHistory: nextStudyHistory,
        dailyCheckins: nextDailyCheckins,
        weeklyCheckins: nextWeeklyCheckins,
        notifications: nextNotifications,
        chatMessages: nextChatMessages,
        streakDays: nextStreakDays,
        isFreshStart: nextIsFreshStart,
        darkMode: nextDarkMode,
        voicePreset: nextVoicePreset,
        vacationMode: nextVacationMode,
        hapticsEnabled: nextHapticsEnabled,
        translationLang: nextTranslationLang,
        furiganaOn: nextFuriganaOn,
        completedStages: nextCompletedStages,
        xpToday: nextXpToday,
        dailyXpGoal: nextDailyXpGoal,
        lastStreakDate: nextLastStreakDate,
        longestStreak: nextLongestStreak,
        streakFreezes: nextStreakFreezes,
      };

      if (debounceTimerRef.current !== null) {
        window.clearTimeout(debounceTimerRef.current);
        debounceTimerRef.current = null;
      }
      pushRequestSeqRef.current += 1;
      const appliedSignature = computeSyncSignature(unsigned);
      lastAppliedSignatureRef.current = appliedSignature;
      payloadSignatureRef.current = appliedSignature;
      skipNextReconcileSigRef.current = false;

      writeStorage('bunpro_learner_name', nextLearnerName);
      writeStorage('bunpro_active_track', nextActiveTrack);
      writeStorage('bunpro_current_levels_v1', nextCurrentLevelByTrack);
      writeStorage('bunpro_xp_earned', nextXpEarned);
      writeStorage('bunpro_reviews_today', nextReviewsCompletedToday);
      writeStorage('bunpro_srs_multiplier', nextSrsMultiplier);
      writeStorage('bunpro_daily_goal_mins', nextDailyGoalMinutes);
      writeStorage('bunpro_saved_grammar_ids', nextSavedGrammarIds);
      writeStorage('bunpro_grammar_progress_v1', nextGrammarProgress);
      writeStorage('bunpro_custom_flashcards_v2', nextCustomFlashcards);
      writeStorage('bunpro_custom_news_v2', nextCustomNews);
      writeStorage('bunpro_custom_quizzes_v2', nextCustomQuizzes);
      if (nextCustomQuizSets !== undefined) {
        writeStorage('bunpro_custom_quiz_sets_v1', nextCustomQuizSets);
      } else {
        removeStorage('bunpro_custom_quiz_sets_v1');
      }
      writeStorage('bunpro_read_news_ids_v1', nextReadNewsIds);
      writeStorage('bunpro_quiz_attempts_v1', nextQuizAttempts);
      writeStorage('bunpro_listening_progress_v1', nextListeningProgress);
      writeStorage('bunpro_practiced_chars_v1', nextPracticedChars);
      if (nextPracticedCharDetails !== undefined) {
        writeStorage('bunpro_practiced_char_details_v1', nextPracticedCharDetails);
      } else {
        removeStorage('bunpro_practiced_char_details_v1');
      }
      writeStorage('bunpro_study_history_v1', nextStudyHistory);
      writeStorage('bunpro_daily_checkins_v1', nextDailyCheckins);
      writeStorage('bunpro_weekly_checkins', nextWeeklyCheckins);
      writeStorage('bunpro_notifications_v2', nextNotifications);
      writeStorage('bunpro_chat_messages_v1', nextChatMessages);
      writeStorage('bunpro_streak_days', nextStreakDays);
      writeStorage('bunpro_completed_stages_v1', nextCompletedStages);
      writeStorage('bunpro_xp_today_v1', nextXpToday);
      writeStorage('bunpro_daily_xp_goal_v1', nextDailyXpGoal);
      if (nextLastStreakDate) {
        writeStorage('bunpro_last_streak_date_v1', nextLastStreakDate);
      } else {
        removeStorage('bunpro_last_streak_date_v1');
      }
      writeStorage('bunpro_longest_streak_v1', nextLongestStreak);
      writeStorage('bunpro_streak_freezes_v1', nextStreakFreezes);
      writeStorage('bunpro_fresh_start_v1', String(nextIsFreshStart));
      writeStorage('bunpro_dark_mode', String(nextDarkMode));
      writeStorage('bunpro_voice_preset', nextVoicePreset);
      writeStorage('bunpro_vacation_mode', String(nextVacationMode));
      writeStorage('bunpro_haptics_enabled', String(nextHapticsEnabled));
      writeStorage('bunpro_translation_lang', nextTranslationLang);
      writeStorage('bunpro_furigana_on', String(nextFuriganaOn));
      writeStorage(PENDING_PUSH_KEY, 'false');
      writeStorage(PENDING_REPLACE_PUSH_KEY, 'false');

      if (
        nextReviewsCompletedToday > 0 ||
        parsedReviewsCompletedToday > 0 ||
        reviewsDateRef.current !== null
      ) {
        reviewsDateRef.current = todayIso;
        writeStorage('bunpro_reviews_date_v1', todayIso);
      }

      streakDaysRef.current = nextStreakDays;
      longestStreakRef.current = nextLongestStreak;
      xpTodayRef.current = nextXpToday;
      dailyXpGoalRef.current = nextDailyXpGoal;
      lastStreakDateRef.current = nextLastStreakDate;
      streakFreezesRef.current = nextStreakFreezes;
      vacationModeRef.current = nextVacationMode;
      completedStagesRef.current = nextCompletedStages;
      grammarProgressRef.current = nextGrammarProgress;
      weeklyCheckinsRef.current = nextWeeklyCheckins;
      reviewsCompletedTodayRef.current = nextReviewsCompletedToday;

      setLearnerNameState(nextLearnerName);
      setActiveTrackState(nextActiveTrack);
      setCurrentLevelByTrackState(nextCurrentLevelByTrack);
      setXpEarned(nextXpEarned);
      setReviewsCompletedToday(nextReviewsCompletedToday);
      setSrsMultiplierState(nextSrsMultiplier);
      setDailyGoalMinutesState(nextDailyGoalMinutes);
      setSavedGrammarIds(nextSavedGrammarIds);
      setGrammarProgress(nextGrammarProgress);
      setCustomFlashcards(nextCustomFlashcards);
      setCustomNews(nextCustomNews);
      setReadNewsIds(nextReadNewsIds);
      setCustomQuizzes(nextCustomQuizzes);
      setCustomQuizSets(nextCustomQuizSets);
      setQuizAttempts(nextQuizAttempts);
      setListeningProgress(nextListeningProgress);
      setPracticedChars(nextPracticedChars);
      setPracticedCharDetails(nextPracticedCharDetails);
      setStudyHistory(nextStudyHistory);
      setDailyCheckins(nextDailyCheckins);
      setWeeklyCheckins(nextWeeklyCheckins);
      setNotifications(nextNotifications);
      setChatMessages(nextChatMessages);
      setStreakDays(nextStreakDays);
      setCompletedStages(nextCompletedStages);
      setXpToday(nextXpToday);
      setDailyXpGoalState(nextDailyXpGoal);
      setLastStreakDate(nextLastStreakDate);
      setLongestStreak(nextLongestStreak);
      setStreakFreezes(nextStreakFreezes);
      setIsFreshStart(nextIsFreshStart);
      setDarkModeState(nextDarkMode);
      setVoicePresetState(nextVoicePreset);
      setVacationModeState(nextVacationMode);
      setHapticsEnabledState(nextHapticsEnabled);
      setTranslationLangState(nextTranslationLang);
      setFuriganaOnState(nextFuriganaOn);

      const currentSelected = curriculum.grammarPoints.find(
        (g) => g.id === selectedGrammarIdRef.current
      );
      const keepSelected = Boolean(
        currentSelected &&
          currentSelected.track === nextActiveTrack &&
          isLevelUnlocked(
            nextActiveTrack,
            currentSelected.level,
            nextCurrentLevelByTrack[nextActiveTrack]
          )
      );
      if (!keepSelected) {
        const firstForTrack =
          curriculum.grammarPoints.find(
            (g) =>
              g.track === nextActiveTrack &&
              isLevelUnlocked(nextActiveTrack, g.level, nextCurrentLevelByTrack[nextActiveTrack])
          ) || curriculum.grammarPoints.find((g) => g.track === nextActiveTrack);
        if (firstForTrack) {
          setSelectedGrammarId(firstForTrack.id);
        }
      }

      return {
        ...unsigned,
        exportedAt:
          typeof rawInput.exportedAt === 'string' && rawInput.exportedAt
            ? rawInput.exportedAt
            : new Date().toISOString(),
        ...(typeof rawInput.updatedAt === 'string' ? { updatedAt: rawInput.updatedAt } : {}),
      };
    },
    [curriculum.grammarPoints]
  );

  const applyBackupPayloadRef = useRef(applyBackupPayload);
  applyBackupPayloadRef.current = applyBackupPayload;

  const fetchCurriculum = useCallback(async () => {
    const targetUrl = backendServerUrlRef.current;
    try {
      const res = await fetchWithTimeout(
        buildApiUrl('/api/curriculum', targetUrl),
        { headers: buildApiHeaders(undefined, apiAuthTokenRef.current) },
        15_000
      );
      if (!res.ok || backendServerUrlRef.current !== targetUrl) return;
      const json = (await res.json()) as unknown;
      if (backendServerUrlRef.current !== targetUrl) return;
      const merged = mergeCurriculumBundle(json);
      if (merged) {
        setCurriculum(merged);
        setCurriculumSource(merged.source === 'mongodb' ? 'mongodb' : 'fallback');
        writeStorage('bunpro_curriculum_v1', merged);
      }
    } catch {
      // Keep local/cached curriculum fallback when offline
    }
  }, []);

  const fetchHealth = useCallback(async (): Promise<CloudHealthInfo | null> => {
    const targetUrl = backendServerUrlRef.current;
    try {
      const res = await fetchWithTimeout(
        buildApiUrl('/api/health', targetUrl),
        undefined,
        15_000
      );
      if (backendServerUrlRef.current !== targetUrl) return null;
      if (!res.ok) {
        const errInfo: CloudHealthInfo = {
          ok: false,
          status: 'error',
          db: 'disconnected',
          profileCount: 0,
          curriculumCount: 0,
          error: `Health HTTP ${res.status}`,
        };
        setCloudHealth(errInfo);
        return null;
      }
      const raw: unknown = await res.json();
      if (backendServerUrlRef.current !== targetUrl) return null;
      if (!isPlainObject(raw)) {
        throw new Error('Invalid JSON response from server.');
      }
      const rawStatus = typeof raw.status === 'string' && raw.status ? raw.status : undefined;
      const db: CloudHealthInfo['db'] = raw.db === 'mongodb' ? 'mongodb' : 'disconnected';
      const health: CloudHealthInfo = {
        ok:
          typeof raw.ok === 'boolean'
            ? raw.ok
            : rawStatus?.toLowerCase() === 'ok' || (raw.status == null && db === 'mongodb'),
        status: rawStatus ?? (db === 'mongodb' ? 'ok' : 'error'),
        db,
        profileCount:
          typeof raw.profileCount === 'number' && Number.isFinite(raw.profileCount)
            ? raw.profileCount
            : 0,
        curriculumCount:
          typeof raw.curriculumCount === 'number' && Number.isFinite(raw.curriculumCount)
            ? raw.curriculumCount
            : 0,
        ...(typeof raw.geminiConfigured === 'boolean'
          ? { geminiConfigured: raw.geminiConfigured }
          : {}),
        ...(typeof raw.authRequired === 'boolean' ? { authRequired: raw.authRequired } : {}),
        ...(typeof raw.error === 'string' ? { error: raw.error } : {}),
      };
      setCloudHealth(health);
      return health;
    } catch (err) {
      if (backendServerUrlRef.current !== targetUrl) return null;
      const errMsg = err instanceof Error ? err.message : 'Server unreachable';
      setCloudHealth({
        ok: false,
        status: 'offline',
        db: 'disconnected',
        profileCount: 0,
        curriculumCount: 0,
        error: errMsg,
      });
      return null;
    }
  }, []);

  const pushPayloadToCloud = useCallback(
    async (
      payload: ProgressBackupPayload,
      options?: { replace?: boolean }
    ): Promise<boolean> => {
      const shouldReplace = Boolean(options?.replace) || hasPendingReplacePush();
      const baseUpdatedAt = !shouldReplace
        ? readOptionalStringStorage('bunpro_last_synced_at_v1')
        : null;
      const { exportedAt: _exportedAt, updatedAt: _updatedAt, profile: _profile, ...sentUnsigned } =
        payload;
      const sentSignature = computeSyncSignature(sentUnsigned);
      const requestSeq = ++pushRequestSeqRef.current;

      if (shouldReplace) {
        writeStorage(PENDING_PUSH_KEY, 'true');
        writeStorage(PENDING_REPLACE_PUSH_KEY, 'true');
      }
      setSyncStatus('syncing');
      try {
        const res = await fetchWithTimeout(
          buildApiUrl('/api/import', backendServerUrlRef.current),
          {
            method: 'POST',
            headers: buildApiHeaders(
              {
                'Content-Type': 'application/json',
                'X-Profile-Id': PROFILE_ID,
                ...(shouldReplace ? { 'X-Sync-Replace': 'true' } : {}),
                ...(baseUpdatedAt ? { 'X-Base-Updated-At': baseUpdatedAt } : {}),
              },
              apiAuthTokenRef.current
            ),
            body: JSON.stringify(payload),
          },
          15_000
        );
        const rawJson: unknown = await res.json().catch(() => null);
        const json = isPlainObject(rawJson) ? rawJson : null;
        if (!res.ok || json?.imported !== true) {
          if (requestSeq === pushRequestSeqRef.current) {
            const errMsg = typeof json?.error === 'string' ? json.error : '';
            const msg =
              res.status === 401
                ? UNAUTHORIZED_SYNC_ERROR
                : errMsg || `Sync push failed (HTTP ${res.status})`;
            setSyncStatus(res.status === 503 ? 'offline' : 'error');
            setLastSyncError(msg);
            writeStorage(PENDING_PUSH_KEY, 'true');
            if (shouldReplace) {
              writeStorage(PENDING_REPLACE_PUSH_KEY, 'true');
            }
          }
          return false;
        }
        if (requestSeq !== pushRequestSeqRef.current) {
          return true;
        }
        pushRequestSeqRef.current += 1;
        const hasNewerLocalEdit = payloadSignatureRef.current !== sentSignature;
        writeStorage(PENDING_REPLACE_PUSH_KEY, 'false');
        const bootstrapPayload =
          isPlainObject(json.bootstrap) && hasRecognizedBackupField(json.bootstrap)
            ? json.bootstrap
            : null;
        if (!hasNewerLocalEdit || shouldReplace) {
          if (!hasNewerLocalEdit && !shouldReplace && bootstrapPayload) {
            applyBackupPayloadRef.current(bootstrapPayload);
          }
          const syncedTs =
            (bootstrapPayload && typeof bootstrapPayload.updatedAt === 'string' && bootstrapPayload.updatedAt) ||
            new Date().toISOString();
          setLastSyncedAt(syncedTs);
          writeStorage('bunpro_last_synced_at_v1', syncedTs);
        }
        setLastSyncError(null);
        setSyncStatus('synced');
        writeStorage(PENDING_PUSH_KEY, hasNewerLocalEdit ? 'true' : 'false');
        void fetchHealth();
        return true;
      } catch (err) {
        if (requestSeq === pushRequestSeqRef.current) {
          const msg = err instanceof Error ? err.message : 'Network error during cloud push';
          setSyncStatus('offline');
          setLastSyncError(msg);
          writeStorage(PENDING_PUSH_KEY, 'true');
          if (shouldReplace) {
            writeStorage(PENDING_REPLACE_PUSH_KEY, 'true');
          }
        }
        return false;
      }
    },
    [fetchHealth]
  );

  const pullFromCloud = useCallback(async (): Promise<boolean> => {
    const seqBeforePull = pushRequestSeqRef.current;
    setSyncStatus('syncing');
    await fetchCurriculum();
    const health = await fetchHealth();
    if (pushRequestSeqRef.current !== seqBeforePull) {
      return false;
    }
    if (!health || health.db !== 'mongodb') {
      setSyncStatus('offline');
      setLastSyncError(health?.error || 'MongoDB is disconnected or unreachable.');
      return false;
    }
    try {
      const res = await fetchWithTimeout(
        buildApiUrl('/api/bootstrap', backendServerUrlRef.current),
        { headers: buildApiHeaders({ 'X-Profile-Id': PROFILE_ID }, apiAuthTokenRef.current) },
        15_000
      );
      const rawJson: unknown = await res.json().catch(() => null);
      if (pushRequestSeqRef.current !== seqBeforePull) {
        return false;
      }
      if (!res.ok) {
        const errMsg = isPlainObject(rawJson) && typeof rawJson.error === 'string' ? rawJson.error : '';
        const msg =
          res.status === 401
            ? UNAUTHORIZED_SYNC_ERROR
            : errMsg || `Pull failed (HTTP ${res.status})`;
        setSyncStatus(res.status === 503 ? 'offline' : 'error');
        setLastSyncError(msg);
        return false;
      }
      if (!isPlainObject(rawJson) || !hasRecognizedBackupField(rawJson)) {
        setSyncStatus('error');
        setLastSyncError('Invalid JSON response from sync server.');
        return false;
      }
      const applied = applyBackupPayload(rawJson);
      const syncedTs = applied.updatedAt || applied.exportedAt;
      setLastSyncedAt(syncedTs);
      setLastSyncError(null);
      setSyncStatus('synced');
      writeStorage('bunpro_last_synced_at_v1', syncedTs);
      writeStorage(PENDING_PUSH_KEY, 'false');
      writeStorage(PENDING_REPLACE_PUSH_KEY, 'false');
      return true;
    } catch (err) {
      if (pushRequestSeqRef.current !== seqBeforePull) {
        return false;
      }
      const msg = err instanceof Error ? err.message : 'Network error during cloud pull';
      setSyncStatus('offline');
      setLastSyncError(msg);
      return false;
    }
  }, [applyBackupPayload, fetchCurriculum, fetchHealth]);

  const pushToCloud = useCallback(async (): Promise<boolean> => {
    const seqBeforePush = pushRequestSeqRef.current;
    setSyncStatus('syncing');
    const health = await fetchHealth();
    if (pushRequestSeqRef.current !== seqBeforePush) {
      return false;
    }
    if (!health || health.db !== 'mongodb') {
      setSyncStatus('offline');
      setLastSyncError(health?.error || 'MongoDB is disconnected or unreachable.');
      return false;
    }
    const localPayload = buildPayloadRef.current();
    const pendingReplace = hasPendingReplacePush();
    if (
      !hasLocalPayloadData(localPayload) &&
      !pendingReplace &&
      !readOptionalStringStorage('bunpro_last_synced_at_v1')
    ) {
      setSyncStatus('error');
      setLastSyncError('No local progress to push yet — pull from cloud first or complete an activity.');
      return false;
    }
    return pushPayloadToCloud(localPayload, pendingReplace ? { replace: true } : undefined);
  }, [fetchHealth, pushPayloadToCloud]);

  const syncNow = useCallback(async (): Promise<boolean> => {
    const seqBeforePull = pushRequestSeqRef.current;
    setSyncStatus('syncing');
    await fetchCurriculum();
    const health = await fetchHealth();
    if (pushRequestSeqRef.current !== seqBeforePull) {
      return false;
    }
    if (!health || health.db !== 'mongodb') {
      setSyncStatus('offline');
      setLastSyncError(health?.error || 'MongoDB is disconnected or unreachable.');
      return false;
    }

    try {
      const res = await fetchWithTimeout(
        buildApiUrl('/api/bootstrap', backendServerUrlRef.current),
        { headers: buildApiHeaders({ 'X-Profile-Id': PROFILE_ID }, apiAuthTokenRef.current) },
        15_000
      );
      const rawJson: unknown = await res.json().catch(() => null);
      if (pushRequestSeqRef.current !== seqBeforePull) {
        return false;
      }
      if (!res.ok) {
        const errMsg = isPlainObject(rawJson) && typeof rawJson.error === 'string' ? rawJson.error : '';
        setSyncStatus(res.status === 503 ? 'offline' : 'error');
        setLastSyncError(
          res.status === 401
            ? UNAUTHORIZED_SYNC_ERROR
            : errMsg || `Bootstrap failed (HTTP ${res.status})`
        );
        return false;
      }
      if (!isPlainObject(rawJson) || !hasRecognizedBackupField(rawJson)) {
        setSyncStatus('error');
        setLastSyncError('Invalid JSON response from sync server.');
        return false;
      }
      const serverPayload = rawJson as unknown as ProgressBackupPayload;

      const localPayload = buildPayloadRef.current();
      const localHasData = hasLocalPayloadData(localPayload);
      const remoteHasData = !isServerPayloadFreshEmpty(serverPayload);
      const pendingPush = readStringStorage(PENDING_PUSH_KEY, 'false') === 'true';
      const pendingReplace = hasPendingReplacePush();
      const lastSynced = readOptionalStringStorage('bunpro_last_synced_at_v1');
      const hasMatchingBase = Boolean(
        lastSynced && serverPayload.updatedAt && lastSynced === serverPayload.updatedAt
      );
      const direction = decideSyncDirection({
        localHasData,
        remoteHasData,
        hasPendingLocalChanges: pendingPush,
        hasPendingReplacePush: pendingReplace,
        hasMatchingBase,
      });

      if (direction === 'push') {
        return pushPayloadToCloud(localPayload, pendingReplace ? { replace: true } : undefined);
      }

      const applied = applyBackupPayload(rawJson);
      const syncedTs = applied.updatedAt || applied.exportedAt;
      setLastSyncedAt(syncedTs);
      setLastSyncError(null);
      setSyncStatus('synced');
      writeStorage('bunpro_last_synced_at_v1', syncedTs);
      return true;
    } catch (err) {
      if (pushRequestSeqRef.current !== seqBeforePull) {
        return false;
      }
      const msg = err instanceof Error ? err.message : 'Network error during sync';
      setSyncStatus('offline');
      setLastSyncError(msg);
      return false;
    }
  }, [applyBackupPayload, fetchCurriculum, fetchHealth, pushPayloadToCloud]);

  // Initial mount bootstrap: fetch /api/curriculum, check /api/health, hydrate/push /api/bootstrap
  useEffect(() => {
    let cancelled = false;
    const bootstrap = async () => {
      const seqBeforePull = pushRequestSeqRef.current;
      setSyncStatus('syncing');
      await fetchCurriculum();
      if (cancelled) return;

      const health = await fetchHealth();
      if (cancelled) return;
      if (pushRequestSeqRef.current !== seqBeforePull) {
        hasBootstrappedRef.current = true;
        return;
      }

      if (!health || health.db !== 'mongodb') {
        hasBootstrappedRef.current = true;
        setSyncStatus('offline');
        setLastSyncError(health?.error || 'MongoDB disconnected — running on offline cache');
        return;
      }

      try {
        const res = await fetchWithTimeout(
          buildApiUrl('/api/bootstrap', backendServerUrlRef.current),
          { headers: buildApiHeaders({ 'X-Profile-Id': PROFILE_ID }, apiAuthTokenRef.current) },
          15_000
        );
        if (cancelled) return;
        const rawJson: unknown = await res.json().catch(() => null);
        if (cancelled) return;
        if (pushRequestSeqRef.current !== seqBeforePull) {
          hasBootstrappedRef.current = true;
          return;
        }
        if (!res.ok) {
          const errMsg = isPlainObject(rawJson) && typeof rawJson.error === 'string' ? rawJson.error : '';
          hasBootstrappedRef.current = true;
          setSyncStatus(res.status === 503 ? 'offline' : 'error');
          setLastSyncError(
            res.status === 401
              ? UNAUTHORIZED_SYNC_ERROR
              : errMsg || `Bootstrap failed (HTTP ${res.status})`
          );
          return;
        }
        if (!isPlainObject(rawJson) || !hasRecognizedBackupField(rawJson)) {
          hasBootstrappedRef.current = true;
          setSyncStatus('error');
          setLastSyncError('Invalid JSON response from sync server.');
          return;
        }
        const serverPayload = rawJson as unknown as ProgressBackupPayload;

        const localPayload = buildPayloadRef.current();
        const localHasData = hasLocalPayloadData(localPayload);
        const remoteHasData = !isServerPayloadFreshEmpty(serverPayload);
        const pendingPush =
          readStringStorage(PENDING_PUSH_KEY, 'false') === 'true' ||
          (payloadSignatureRef.current !== lastAppliedSignatureRef.current &&
            !skipNextReconcileSigRef.current);
        const pendingReplace = hasPendingReplacePush();
        const lastSynced = readOptionalStringStorage('bunpro_last_synced_at_v1');
        const hasMatchingBase = Boolean(
          lastSynced && serverPayload.updatedAt && lastSynced === serverPayload.updatedAt
        );
        const direction = decideSyncDirection({
          localHasData,
          remoteHasData,
          hasPendingLocalChanges: pendingPush,
          hasPendingReplacePush: pendingReplace,
          hasMatchingBase,
        });

        if (direction === 'push') {
          lastAppliedSignatureRef.current = payloadSignatureRef.current;
          skipNextReconcileSigRef.current = false;
          hasBootstrappedRef.current = true;
          await pushPayloadToCloud(localPayload, pendingReplace ? { replace: true } : undefined);
          return;
        }

        const applied = applyBackupPayloadRef.current(rawJson);
        const syncedTs = applied.updatedAt || applied.exportedAt;
        setLastSyncedAt(syncedTs);
        setLastSyncError(null);
        setSyncStatus('synced');
        writeStorage('bunpro_last_synced_at_v1', syncedTs);
        hasBootstrappedRef.current = true;
      } catch (err) {
        if (cancelled) return;
        hasBootstrappedRef.current = true;
        if (pushRequestSeqRef.current !== seqBeforePull) {
          return;
        }
        setSyncStatus('offline');
        setLastSyncError(err instanceof Error ? err.message : 'Unable to reach cloud sync server');
      }
    };

    void bootstrap();
    return () => {
      cancelled = true;
    };
    // Run once on mount
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // Auto-debounce-push whenever study progress, settings, or custom content changes
  useEffect(() => {
    if (lastAppliedSignatureRef.current === payloadSignature) return;

    lastAppliedSignatureRef.current = payloadSignature;
    if (skipNextReconcileSigRef.current) {
      skipNextReconcileSigRef.current = false;
      return;
    }
    const localPayload = buildPayloadRef.current();
    const pendingReplace = hasPendingReplacePush();
    if (
      !hasLocalPayloadData(localPayload) &&
      !pendingReplace &&
      !readOptionalStringStorage('bunpro_last_synced_at_v1')
    ) {
      writeStorage(PENDING_PUSH_KEY, 'false');
      return;
    }

    writeStorage(PENDING_PUSH_KEY, 'true');
    if (!hasBootstrappedRef.current) return;

    if (debounceTimerRef.current !== null) {
      window.clearTimeout(debounceTimerRef.current);
    }
    debounceTimerRef.current = window.setTimeout(() => {
      debounceTimerRef.current = null;
      const latestPayload = buildPayloadRef.current();
      const shouldReplace = hasPendingReplacePush();
      if (
        !hasLocalPayloadData(latestPayload) &&
        !shouldReplace &&
        !readOptionalStringStorage('bunpro_last_synced_at_v1')
      ) {
        writeStorage(PENDING_PUSH_KEY, 'false');
        return;
      }
      void pushPayloadToCloud(latestPayload, shouldReplace ? { replace: true } : undefined);
    }, 1200);

    return () => {
      if (debounceTimerRef.current !== null) {
        window.clearTimeout(debounceTimerRef.current);
      }
    };
  }, [payloadSignature, pushPayloadToCloud]);

  const currentTrackLevel = normalizeTrackLevel(activeTrack, currentLevelByTrack[activeTrack]);

  const setCurrentLevelForTrack = useCallback(
    (track: TrackKey, level: string) => {
      const normalized = normalizeTrackLevel(track, level);
      haptic('light');
      setCurrentLevelByTrackState((prev) => {
        const next = { ...prev, [track]: normalized };
        writeStorage('bunpro_current_levels_v1', next);
        return next;
      });
      if (track === activeTrack) {
        const currentSelected = curriculum.grammarPoints.find((g) => g.id === selectedGrammarId);
        if (
          currentSelected &&
          currentSelected.track === track &&
          !isLevelUnlocked(track, currentSelected.level, normalized)
        ) {
          const firstUnlocked = curriculum.grammarPoints.find(
            (g) => g.track === track && isLevelUnlocked(track, g.level, normalized)
          );
          if (firstUnlocked) {
            setSelectedGrammarId(firstUnlocked.id);
          }
        }
      }
    },
    [activeTrack, curriculum.grammarPoints, haptic, selectedGrammarId]
  );

  const advanceTrackLevel = useCallback(
    (track: TrackKey): string | null => {
      const current = normalizeTrackLevel(track, currentLevelByTrack[track]);
      const nextLevel = getNextLevel(track, current);
      if (!nextLevel) return null;
      setCurrentLevelForTrack(track, nextLevel);
      return nextLevel;
    },
    [currentLevelByTrack, setCurrentLevelForTrack]
  );

  const isItemLevelUnlocked = useCallback(
    (track: TrackKey, level?: string | null): boolean =>
      isLevelUnlocked(track, level, currentLevelByTrack[track]),
    [currentLevelByTrack]
  );

  const isGrammarUnlocked = useCallback(
    (grammar: GrammarPointItem): boolean =>
      isLevelUnlocked(grammar.track, grammar.level, currentLevelByTrack[grammar.track]),
    [currentLevelByTrack]
  );

  const setActiveTrack = useCallback(
    (track: TrackKey) => {
      haptic('light');
      setActiveTrackState(track);
      writeStorage('bunpro_active_track', track);
      const trackLevel = normalizeTrackLevel(track, currentLevelByTrack[track]);
      const firstForTrack =
        curriculum.grammarPoints.find(
          (g) => g.track === track && isLevelUnlocked(track, g.level, trackLevel)
        ) || curriculum.grammarPoints.find((g) => g.track === track);
      if (firstForTrack) {
        setSelectedGrammarId(firstForTrack.id);
      }
    },
    [curriculum.grammarPoints, currentLevelByTrack, haptic]
  );

  const setDarkMode = useCallback(
    (dark: boolean) => {
      haptic('light');
      setDarkModeState(dark);
      writeStorage('bunpro_dark_mode', String(dark));
    },
    [haptic]
  );

  const navigate = useCallback(
    (to: RouteId, grammarId?: string) => {
      haptic('light');
      if (grammarId) {
        setSelectedGrammarId(grammarId);
      }
      if (PRIMARY_TAB_ROUTES.includes(to)) {
        setNavDirection('tab');
        setRouteStack([to]);
      } else {
        setNavDirection('push');
        setRouteStack((prev) => {
          if (prev[prev.length - 1] === to) return prev;
          return [...prev.slice(-6), to];
        });
      }
      window.scrollTo({ top: 0, behavior: 'instant' as ScrollBehavior });
    },
    [haptic]
  );

  const goBack = useCallback(() => {
    haptic('light');
    setNavDirection('pop');
    setRouteStack((prev) => {
      if (prev.length > 1) {
        return prev.slice(0, -1);
      }
      return ['review'];
    });
    window.scrollTo({ top: 0, behavior: 'instant' as ScrollBehavior });
  }, [haptic]);

  const addReviewsCompletedToday = useCallback((delta: number) => {
    const todayIso = getLocalDateIso();
    const base = reviewsDateRef.current === todayIso ? reviewsCompletedTodayRef.current : 0;
    const next = base + delta;
    reviewsCompletedTodayRef.current = next;
    setReviewsCompletedToday(next);
    writeStorage('bunpro_reviews_today', next);
    if (reviewsDateRef.current !== todayIso) {
      reviewsDateRef.current = todayIso;
      writeStorage('bunpro_reviews_date_v1', todayIso);
    }
  }, []);

  const recordDailyXpActivity = useCallback(
    (
      gainedXp: number,
      minutesDelta: number = 1,
      reviewsDelta: number = 0,
      countsAsActivity: boolean = false
    ): StreakUpdateResult => {
      const safeXp = Math.max(0, Math.round(Number.isFinite(gainedXp) ? gainedXp : 0));
      const todayIso = getLocalDateIso();
      const result = applyDailyActivity(
        {
          streakDays: streakDaysRef.current,
          longestStreak: longestStreakRef.current,
          xpToday: xpTodayRef.current,
          dailyXpGoal: dailyXpGoalRef.current,
          lastStreakDate: lastStreakDateRef.current,
          streakFreezes: streakFreezesRef.current,
        },
        safeXp,
        todayIso,
        vacationModeRef.current,
        countsAsActivity || reviewsDelta > 0
      );

      if (safeXp > 0) {
        setXpEarned((prev) => {
          const next = prev + safeXp;
          writeStorage('bunpro_xp_earned', next);
          return next;
        });
      }

      const { nextState } = result;
      if (nextState.streakDays !== streakDaysRef.current) {
        streakDaysRef.current = nextState.streakDays;
        setStreakDays(nextState.streakDays);
        writeStorage('bunpro_streak_days', nextState.streakDays);
      }
      if (nextState.longestStreak !== longestStreakRef.current) {
        longestStreakRef.current = nextState.longestStreak;
        setLongestStreak(nextState.longestStreak);
        writeStorage('bunpro_longest_streak_v1', nextState.longestStreak);
      }
      if (nextState.xpToday !== xpTodayRef.current) {
        xpTodayRef.current = nextState.xpToday;
        setXpToday(nextState.xpToday);
        writeStorage('bunpro_xp_today_v1', nextState.xpToday);
      }
      if (nextState.lastStreakDate !== lastStreakDateRef.current) {
        lastStreakDateRef.current = nextState.lastStreakDate;
        setLastStreakDate(nextState.lastStreakDate);
        if (nextState.lastStreakDate) {
          writeStorage('bunpro_last_streak_date_v1', nextState.lastStreakDate);
        }
      }
      if (nextState.streakFreezes !== streakFreezesRef.current) {
        streakFreezesRef.current = nextState.streakFreezes;
        setStreakFreezes(nextState.streakFreezes);
        writeStorage('bunpro_streak_freezes_v1', nextState.streakFreezes);
      }

      if (safeXp > 0 || reviewsDelta > 0 || countsAsActivity) {
        const todayIdx = getTodayWeekdayIndex();
        if (!weeklyCheckinsRef.current[todayIdx]) {
          const next = [...weeklyCheckinsRef.current];
          next[todayIdx] = true;
          weeklyCheckinsRef.current = next;
          setWeeklyCheckins(next);
          writeStorage('bunpro_weekly_checkins', next);
        }

        setDailyCheckins((prev) => {
          const idx = prev.findIndex((c) => c.dateIso === todayIso);
          let next: DailyCheckin[];
          if (idx >= 0) {
            next = prev.map((c, i) =>
              i === idx
                ? {
                    ...c,
                    completedMinutes: c.completedMinutes + Math.max(0, minutesDelta),
                    reviewsCount: c.reviewsCount + Math.max(0, reviewsDelta),
                  }
                : c
            );
          } else {
            next = [
              {
                dateIso: todayIso,
                completedMinutes: Math.max(1, minutesDelta),
                reviewsCount: Math.max(0, reviewsDelta),
              },
              ...prev,
            ].slice(0, 60);
          }
          writeStorage('bunpro_daily_checkins_v1', next);
          return next;
        });
      }

      return result;
    },
    []
  );

  const addStudyHistory = useCallback(
    (entry: Omit<StudyHistoryEntry, 'id' | 'dateLabel'>) => {
      const full: StudyHistoryEntry = {
        ...entry,
        id: `hist-${Date.now()}-${Math.random().toString(36).slice(2, 5)}`,
        dateLabel: 'Today',
      };
      setStudyHistory((prev) => {
        const next = [full, ...prev].slice(0, 30);
        writeStorage('bunpro_study_history_v1', next);
        return next;
      });
      recordDailyXpActivity(0, 0, 0, true);
    },
    [recordDailyXpActivity]
  );

  const startStagePractice = useCallback(
    (stageId: string) => {
      const found = findStageById(stageId, curriculum.grammarPoints);
      if (found && found.track !== activeTrack) {
        setActiveTrackState(found.track);
        writeStorage('bunpro_active_track', found.track);
      }
      setActiveStageId(stageId);
      navigate('stage-practice');
    },
    [activeTrack, curriculum.grammarPoints, navigate]
  );

  const completeStagePractice = useCallback(
    (
      stage: LessonStage,
      reward: StageRewardResult,
      exercisesSummary?: StageExerciseSummary[]
    ): StageCompletionOutcome => {
      const prevRecord = completedStagesRef.current[stage.id];
      const isFirstClear = !(prevRecord && prevRecord.stars >= 1);
      const effectiveReward: StageRewardResult =
        reward.passed && reward.firstClearBonus > 0 && !isFirstClear
          ? {
              ...reward,
              firstClearBonus: 0,
              totalXp: Math.max(0, reward.totalXp - reward.firstClearBonus),
            }
          : reward;
      const nowIso = new Date().toISOString();

      // 1. Update grammarProgress for practiced grammar points
      const summaryByGrammar = new Map<string, { correct: number; wrong: number }>();
      if (exercisesSummary && exercisesSummary.length > 0) {
        for (const item of exercisesSummary) {
          const cur = summaryByGrammar.get(item.grammarId) || { correct: 0, wrong: 0 };
          if (item.correct) cur.correct += 1;
          else cur.wrong += 1;
          summaryByGrammar.set(item.grammarId, cur);
        }
      } else if (effectiveReward.passed) {
        for (const gid of stage.grammarIds) {
          summaryByGrammar.set(gid, { correct: 1, wrong: 0 });
        }
      }

      if (summaryByGrammar.size > 0) {
        const nextProgressMap: Record<string, GrammarProgressEntry> = {
          ...grammarProgressRef.current,
        };
        let mutated = false;
        for (const [gid, counts] of summaryByGrammar.entries()) {
          const base = curriculum.grammarPoints.find((g) => g.id === gid);
          if (!base) continue;
          const existing = nextProgressMap[gid];
          const effectiveBase =
            isFreshStart && !existing
              ? { ...base, srsStageNum: 1, score: 0, reviewsCount: 0 }
              : base;
          const merged = mergeGrammarWithProgress(effectiveBase, existing);
          let rating: SrsRating = 'Good';
          if (counts.wrong === 0 && effectiveReward.stars === 3) {
            rating = 'Easy';
          } else if (counts.correct >= counts.wrong) {
            rating = 'Good';
          } else if (counts.correct > 0) {
            rating = 'Hard';
          } else {
            rating = 'Again';
          }
          const prevCorrect =
            typeof existing?.correctCount === 'number' && Number.isFinite(existing.correctCount)
              ? existing.correctCount
              : Math.round(
                  (Math.max(0, merged.reviewsCount) * Math.min(100, Math.max(0, merged.score))) / 100
                );
          nextProgressMap[gid] = applySrsReview(
            { ...merged, correctCount: prevCorrect },
            rating,
            srsMultiplier,
            nowIso
          );
          mutated = true;
        }
        if (mutated) {
          grammarProgressRef.current = nextProgressMap;
          setGrammarProgress(nextProgressMap);
          writeStorage('bunpro_grammar_progress_v1', nextProgressMap);
        }
      }

      // 2. Save best stars & accuracy in completedStages
      if (effectiveReward.passed) {
        const nextCompleted: Record<string, StageCompletionRecord> = {
          ...completedStagesRef.current,
          [stage.id]: {
            stageId: stage.id,
            track: stage.track,
            level: normalizeTrackLevel(stage.track, stage.level),
            stars: Math.max(prevRecord?.stars ?? 0, effectiveReward.stars),
            bestAccuracy: Math.max(prevRecord?.bestAccuracy ?? 0, effectiveReward.accuracyPct),
            attempts: (prevRecord?.attempts ?? 0) + 1,
            xpEarned: (prevRecord?.xpEarned ?? 0) + effectiveReward.totalXp,
            completedAt: nowIso,
          },
        };
        completedStagesRef.current = nextCompleted;
        setCompletedStages(nextCompleted);
        writeStorage('bunpro_completed_stages_v1', nextCompleted);
      }

      // 3. Apply XP, calendar streak, daily check-ins, and review counts
      const practicedCount = Math.max(1, exercisesSummary?.length ?? stage.grammarIds.length);
      const streakUpdate = effectiveReward.passed
        ? recordDailyXpActivity(
            effectiveReward.totalXp,
            stage.isBoss ? 5 : 3,
            practicedCount
          )
        : recordDailyXpActivity(0, 0, 0);

      if (effectiveReward.passed) {
        addReviewsCompletedToday(practicedCount);

        addStudyHistory({
          grammarId: stage.grammarIds[0],
          track: stage.track,
          title: stage.title,
          subtitle: stage.isBoss
            ? `Boss Cleared · ${'★'.repeat(effectiveReward.stars)} (${effectiveReward.accuracyPct}%)`
            : `Stage ${stage.order} · ${'★'.repeat(effectiveReward.stars)} (${effectiveReward.accuracyPct}%)`,
          xp: effectiveReward.totalXp,
          kind: stage.isBoss ? 'test' : 'srs',
        });
      }

      // 4. Auto-unlock & advance next level if Boss Checkpoint passed on current track level
      let promotedLevel: string | null = null;
      if (
        stage.isBoss &&
        effectiveReward.passed &&
        normalizeTrackLevel(stage.track, stage.level) ===
          normalizeTrackLevel(stage.track, currentLevelByTrack[stage.track])
      ) {
        promotedLevel = advanceTrackLevel(stage.track);
      }

      return {
        reward: effectiveReward,
        streakUpdate,
        promotedLevel,
      };
    },
    [
      addReviewsCompletedToday,
      addStudyHistory,
      advanceTrackLevel,
      curriculum.grammarPoints,
      currentLevelByTrack,
      isFreshStart,
      recordDailyXpActivity,
      srsMultiplier,
    ]
  );

  const recordSrsReview = useCallback(
    (grammarId: string, rating: SrsRating): GrammarProgressEntry | null => {
      const base = curriculum.grammarPoints.find((g) => g.id === grammarId);
      if (!base) return null;
      const existing = grammarProgressRef.current[grammarId];
      const effectiveBase =
        isFreshStart && !existing
          ? { ...base, srsStageNum: 1, score: 0, reviewsCount: 0 }
          : base;
      const merged = mergeGrammarWithProgress(effectiveBase, existing);
      const prevCorrect =
        typeof existing?.correctCount === 'number' && Number.isFinite(existing.correctCount)
          ? existing.correctCount
          : Math.round(
              (Math.max(0, merged.reviewsCount) * Math.min(100, Math.max(0, merged.score))) / 100
            );
      const updated = applySrsReview(
        { ...merged, correctCount: prevCorrect },
        rating,
        srsMultiplier
      );

      setGrammarProgress((prev) => {
        const next = { ...prev, [grammarId]: updated };
        grammarProgressRef.current = next;
        writeStorage('bunpro_grammar_progress_v1', next);
        return next;
      });

      addStudyHistory({
        grammarId,
        track: base.track,
        title: base.title,
        subtitle: `${updated.srsStage} · Rated ${rating} (${updated.nextDueLabel})`,
        xp: rating === 'Again' ? 5 : 15,
        kind: 'srs',
      });
      return updated;
    },
    [curriculum.grammarPoints, grammarProgress, isFreshStart, srsMultiplier, addStudyHistory]
  );

  const toggleSavedGrammar = useCallback(
    (id: string) => {
      haptic('medium');
      let added = false;
      setSavedGrammarIds((prev) => {
        const exists = prev.includes(id);
        added = !exists;
        const next = exists ? prev.filter((item) => item !== id) : [id, ...prev];
        writeStorage('bunpro_saved_grammar_ids', next);
        return next;
      });
      return added;
    },
    [haptic]
  );

  const addCustomFlashcard = useCallback(
    (card: Omit<FlashcardItem, 'id'>) => {
      haptic('success');
      const newCard: FlashcardItem = {
        ...card,
        id: `custom-fc-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
        isCustom: true,
      };
      setCustomFlashcards((prev) => {
        const next = [newCard, ...prev].slice(0, 40);
        writeStorage('bunpro_custom_flashcards_v2', next);
        return next;
      });
    },
    [haptic]
  );

  const deleteCustomFlashcard = useCallback(
    (id: string) => {
      haptic('warning');
      setCustomFlashcards((prev) => {
        const next = prev.filter((c) => c.id !== id);
        writeStorage('bunpro_custom_flashcards_v2', next);
        return next;
      });
    },
    [haptic]
  );

  const addCustomNews = useCallback((article: Omit<NewsArticle, 'id'>) => {
    const newArticle: NewsArticle = {
      ...article,
      id: `custom-news-${Date.now()}`,
      isCustom: true,
    };
    setCustomNews((prev) => {
      const next = [newArticle, ...prev].slice(0, 8);
      writeStorage('bunpro_custom_news_v2', next);
      return next;
    });
  }, []);

  const markNewsRead = useCallback((articleId: string) => {
    setReadNewsIds((prev) => {
      if (prev.includes(articleId)) return prev;
      const next = [...prev, articleId];
      writeStorage('bunpro_read_news_ids_v1', next);
      return next;
    });
  }, []);

  const addCustomQuiz = useCallback((track: TrackKey, questions: QuizQuestion[]) => {
    setCustomQuizzes((prev) => {
      const existing = prev[track] || [];
      const next = { ...prev, [track]: [...questions, ...existing].slice(0, 12) };
      writeStorage('bunpro_custom_quizzes_v2', next);
      return next;
    });
  }, []);

  const recordQuizAttempt = useCallback(
    (attempt: Omit<QuizAttempt, 'id' | 'completedAt'>) => {
      const full: QuizAttempt = {
        ...attempt,
        id: `qa-${Date.now()}-${Math.random().toString(36).slice(2, 5)}`,
        completedAt: new Date().toISOString(),
      };
      setQuizAttempts((prev) => {
        const next = [full, ...prev].slice(0, 40);
        writeStorage('bunpro_quiz_attempts_v1', next);
        return next;
      });
    },
    []
  );

  const recordListeningProgress = useCallback(
    (entry: {
      track: TrackKey;
      episodeId: string;
      comprehensionPassed?: boolean;
      selectedAnswer?: number | null;
      shadowScore?: number;
    }) => {
      const nowIso = new Date().toISOString();
      setListeningProgress((prev) => {
        const idx = prev.findIndex(
          (item) => item.track === entry.track && item.episodeId === entry.episodeId
        );
        const existing = idx >= 0 ? prev[idx] : null;
        const updated: ListeningProgress = {
          track: entry.track,
          episodeId: entry.episodeId,
          comprehensionPassed:
            entry.comprehensionPassed ?? existing?.comprehensionPassed ?? false,
          selectedAnswer:
            entry.selectedAnswer !== undefined
              ? entry.selectedAnswer
              : existing?.selectedAnswer ?? null,
          bestShadowScore: Math.max(
            existing?.bestShadowScore ?? 0,
            entry.shadowScore ?? 0
          ),
          attemptsCount: (existing?.attemptsCount ?? 0) + 1,
          updatedAt: nowIso,
        };
        const next =
          idx >= 0
            ? prev.map((item, i) => (i === idx ? updated : item))
            : [updated, ...prev].slice(0, 40);
        writeStorage('bunpro_listening_progress_v1', next);
        return next;
      });
    },
    []
  );

  const markCharPracticed = useCallback(
    (charKey: string) => {
      haptic('success');
      setPracticedChars((prev) => {
        if (prev.includes(charKey)) return prev;
        const next = [...prev, charKey];
        writeStorage('bunpro_practiced_chars_v1', next);
        return next;
      });
    },
    [haptic]
  );

  const setVoicePreset = useCallback((preset: VoicePreset) => {
    setVoicePresetState(preset);
    writeStorage('bunpro_voice_preset', preset);
  }, []);

  const setSrsMultiplier = useCallback(
    (mult: SrsMultiplier) => {
      haptic('light');
      setSrsMultiplierState(mult);
      writeStorage('bunpro_srs_multiplier', mult);
    },
    [haptic]
  );

  const setVacationMode = useCallback(
    (on: boolean) => {
      haptic('medium');
      setVacationModeState(on);
      writeStorage('bunpro_vacation_mode', String(on));
    },
    [haptic]
  );

  const setHapticsEnabled = useCallback((on: boolean) => {
    setHapticsEnabledState(on);
    writeStorage('bunpro_haptics_enabled', String(on));
    if (on) triggerHaptic('medium', true);
  }, []);

  const setTranslationLang = useCallback(
    (lang: TranslationLang) => {
      haptic('light');
      setTranslationLangState(lang);
      writeStorage('bunpro_translation_lang', lang);
    },
    [haptic]
  );

  const setFuriganaOn = useCallback(
    (on: boolean) => {
      haptic('light');
      setFuriganaOnState(on);
      writeStorage('bunpro_furigana_on', String(on));
    },
    [haptic]
  );

  const setLearnerName = useCallback((name: string) => {
    const trimmed = name.trim() || 'Kenji';
    setLearnerNameState(trimmed);
    writeStorage('bunpro_learner_name', trimmed);
  }, []);

  const setDailyGoalMinutes = useCallback(
    (mins: number) => {
      haptic('light');
      setDailyGoalMinutesState(mins);
      writeStorage('bunpro_daily_goal_mins', mins);
    },
    [haptic]
  );

  const setDailyXpGoal = useCallback(
    (goal: number) => {
      const clamped = Math.min(500, Math.max(10, Math.round(goal)));
      haptic('light');
      dailyXpGoalRef.current = clamped;
      setDailyXpGoalState(clamped);
      writeStorage('bunpro_daily_xp_goal_v1', clamped);
    },
    [haptic]
  );

  const toggleTodayCheckin = useCallback(() => {
    haptic('success');
    const todayIdx = getTodayWeekdayIndex();
    const checkedOn = !weeklyCheckinsRef.current[todayIdx];
    const next = [...weeklyCheckinsRef.current];
    next[todayIdx] = checkedOn;
    weeklyCheckinsRef.current = next;
    setWeeklyCheckins(next);
    writeStorage('bunpro_weekly_checkins', next);
    if (checkedOn) {
      recordDailyXpActivity(0, 0, 0, true);
    } else {
      const todayIso = getLocalDateIso();
      setDailyCheckins((prev) => {
        const nextDaily = prev.filter((c) => c.dateIso !== todayIso);
        if (nextDaily.length === prev.length) return prev;
        writeStorage('bunpro_daily_checkins_v1', nextDaily);
        return nextDaily;
      });
    }
  }, [haptic, recordDailyXpActivity]);

  const markAllNotificationsRead = useCallback(() => {
    haptic('light');
    setNotifications((prev) => {
      const next = prev.map((n) => ({ ...n, unread: false }));
      writeStorage('bunpro_notifications_v2', next);
      return next;
    });
  }, [haptic]);

  const markNotificationRead = useCallback((id: string) => {
    setNotifications((prev) => {
      const next = prev.map((n) => (n.id === id ? { ...n, unread: false } : n));
      writeStorage('bunpro_notifications_v2', next);
      return next;
    });
  }, []);

  const dismissNotification = useCallback(
    (id: string) => {
      haptic('light');
      setNotifications((prev) => {
        const next = prev.filter((n) => n.id !== id);
        writeStorage('bunpro_notifications_v2', next);
        return next;
      });
    },
    [haptic]
  );

  const addXp = useCallback(
    (amount: number) => {
      if (!Number.isFinite(amount) || amount <= 0) return;
      recordDailyXpActivity(amount, 1, 0);
    },
    [recordDailyXpActivity]
  );

  const incrementReviewsCompleted = useCallback(() => {
    addReviewsCompletedToday(1);
    recordDailyXpActivity(0, 1, 1, true);
  }, [addReviewsCompletedToday, recordDailyXpActivity]);

  const setBackendServerUrl = useCallback((url: string): string => {
    const normalized = saveBackendUrl(url);
    if (normalized !== backendServerUrlRef.current) {
      if (debounceTimerRef.current !== null) {
        window.clearTimeout(debounceTimerRef.current);
        debounceTimerRef.current = null;
      }
      pushRequestSeqRef.current += 1;
      setCloudHealth(null);
      setSyncStatus((prev) => (prev === 'syncing' ? 'offline' : prev));
    }
    backendServerUrlRef.current = normalized;
    setBackendServerUrlState(normalized);
    return normalized;
  }, []);

  const setApiAuthToken = useCallback((token: string): string => {
    const saved = saveApiAuthToken(token);
    if (saved !== apiAuthTokenRef.current) {
      pushRequestSeqRef.current += 1;
      setSyncStatus((prev) => (prev === 'syncing' ? 'offline' : prev));
    }
    apiAuthTokenRef.current = saved;
    setApiAuthTokenState(saved);
    return saved;
  }, []);

  const setGeminiApiKey = useCallback((key: string) => {
    setGeminiApiKeyState(key);
    writeStorage('bunpro_ai_gemini_key', key);
  }, []);

  const setGeminiModel = useCallback((model: string) => {
    const clean = model.trim() || 'gemini-2.5-flash';
    setGeminiModelState(clean);
    writeStorage('bunpro_ai_gemini_model', clean);
  }, []);

  const setElevenLabsApiKey = useCallback((key: string) => {
    setElevenLabsApiKeyState(key);
    writeStorage('bunpro_elevenlabs_api_key', key);
  }, []);

  const setElevenLabsVoiceId = useCallback((voiceId: string) => {
    setElevenLabsVoiceIdState(voiceId);
    writeStorage('bunpro_elevenlabs_voice_id', voiceId);
  }, []);

  const setElevenLabsModel = useCallback((model: string) => {
    const clean = model.trim() || 'eleven_multilingual_v2';
    setElevenLabsModelState(clean);
    writeStorage('bunpro_elevenlabs_model', clean);
  }, []);

  const exportProgressJson = useCallback(() => {
    return JSON.stringify(buildProgressBackupPayload(), null, 2);
  }, [buildProgressBackupPayload]);

  const importProgressJson = useCallback(
    async (raw: string): Promise<{ ok: boolean; error?: string }> => {
      try {
        const parsed = JSON.parse(raw) as unknown;
        if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
          return { ok: false, error: 'Backup JSON must be an object.' };
        }
        const record = parsed as Record<string, unknown>;
        if (!hasRecognizedBackupField(record)) {
          return { ok: false, error: 'Invalid backup JSON: missing recognized backup fields.' };
        }
        const applied = applyBackupPayload(record);
        await pushPayloadToCloud(applied, { replace: true });
        return { ok: true };
      } catch (err) {
        return {
          ok: false,
          error: err instanceof Error ? err.message : 'Invalid JSON backup file.',
        };
      }
    },
    [applyBackupPayload, pushPayloadToCloud]
  );

  const resetAllProgress = useCallback(() => {
    haptic('warning');
    if (debounceTimerRef.current !== null) {
      window.clearTimeout(debounceTimerRef.current);
      debounceTimerRef.current = null;
    }

    const emptyWeek = [false, false, false, false, false, false, false];
    const defaultLevels = { ...DEFAULT_LEVEL_BY_TRACK };
    const resetUnsigned: Omit<ProgressBackupPayload, 'exportedAt' | 'updatedAt' | 'profile'> = {
      version: 2,
      learnerName: 'Kenji',
      activeTrack: 'jlpt',
      currentLevelByTrack: defaultLevels,
      xpEarned: 0,
      reviewsCompletedToday: 0,
      srsMultiplier: '1.0x',
      dailyGoalMinutes: 20,
      savedGrammarIds: [],
      grammarProgress: {},
      customFlashcards: [],
      customNews: [],
      customQuizzes: {},
      customQuizSets: [],
      readNewsIds: [],
      quizAttempts: [],
      listeningProgress: [],
      practicedChars: [],
      practicedCharDetails: [],
      studyHistory: [],
      dailyCheckins: [],
      weeklyCheckins: emptyWeek,
      notifications: [],
      chatMessages: [WELCOME_CHAT_MESSAGE],
      streakDays: 0,
      isFreshStart: true,
      darkMode: false,
      voicePreset: 'keiko',
      vacationMode: false,
      hapticsEnabled: true,
      translationLang: 'English',
      furiganaOn: true,
      completedStages: {},
      xpToday: 0,
      dailyXpGoal: DEFAULT_DAILY_XP_GOAL,
      lastStreakDate: null,
      longestStreak: 0,
      streakFreezes: DEFAULT_STREAK_FREEZES,
    };
    const resetSignature = computeSyncSignature(resetUnsigned);
    lastAppliedSignatureRef.current = resetSignature;
    payloadSignatureRef.current = resetSignature;
    skipNextReconcileSigRef.current = false;

    writeStorage('bunpro_fresh_start_v1', 'true');
    writeStorage('bunpro_current_levels_v1', defaultLevels);
    writeStorage('bunpro_grammar_progress_v1', {});
    writeStorage('bunpro_saved_grammar_ids', []);
    writeStorage('bunpro_custom_flashcards_v2', []);
    writeStorage('bunpro_custom_news_v2', []);
    writeStorage('bunpro_custom_quizzes_v2', {});
    writeStorage('bunpro_custom_quiz_sets_v1', []);
    writeStorage('bunpro_read_news_ids_v1', []);
    writeStorage('bunpro_quiz_attempts_v1', []);
    writeStorage('bunpro_listening_progress_v1', []);
    writeStorage('bunpro_practiced_chars_v1', []);
    writeStorage('bunpro_practiced_char_details_v1', []);
    writeStorage('bunpro_daily_checkins_v1', []);
    writeStorage('bunpro_weekly_checkins', emptyWeek);
    writeStorage('bunpro_study_history_v1', []);
    writeStorage('bunpro_notifications_v2', []);
    writeStorage('bunpro_chat_messages_v1', [WELCOME_CHAT_MESSAGE]);
    writeStorage('bunpro_xp_earned', 0);
    writeStorage('bunpro_reviews_today', 0);
    writeStorage('bunpro_streak_days', 0);
    writeStorage('bunpro_completed_stages_v1', {});
    writeStorage('bunpro_xp_today_v1', 0);
    writeStorage('bunpro_daily_xp_goal_v1', DEFAULT_DAILY_XP_GOAL);
    writeStorage('bunpro_longest_streak_v1', 0);
    writeStorage('bunpro_streak_freezes_v1', DEFAULT_STREAK_FREEZES);

    try {
      [
        'bunpro_active_track',
        'bunpro_dark_mode',
        'bunpro_voice_preset',
        'bunpro_srs_multiplier',
        'bunpro_vacation_mode',
        'bunpro_haptics_enabled',
        'bunpro_translation_lang',
        'bunpro_furigana_on',
        'bunpro_learner_name',
        'bunpro_daily_goal_mins',
        'bunpro_last_streak_date_v1',
        'bunpro_reviews_date_v1',
      ].forEach((k) => localStorage.removeItem(k));
    } catch {
      // ignore
    }

    streakDaysRef.current = 0;
    longestStreakRef.current = 0;
    xpTodayRef.current = 0;
    dailyXpGoalRef.current = DEFAULT_DAILY_XP_GOAL;
    lastStreakDateRef.current = null;
    streakFreezesRef.current = DEFAULT_STREAK_FREEZES;
    vacationModeRef.current = false;
    completedStagesRef.current = {};
    grammarProgressRef.current = {};
    weeklyCheckinsRef.current = emptyWeek;
    reviewsCompletedTodayRef.current = 0;
    reviewsDateRef.current = null;

    setIsFreshStart(true);
    setCurrentLevelByTrackState(defaultLevels);
    setGrammarProgress({});
    setSavedGrammarIds([]);
    setCustomFlashcards([]);
    setCustomNews([]);
    setReadNewsIds([]);
    setCustomQuizzes({});
    setCustomQuizSets([]);
    setQuizAttempts([]);
    setListeningProgress([]);
    setPracticedChars([]);
    setPracticedCharDetails([]);
    setDailyCheckins([]);
    setWeeklyCheckins(emptyWeek);
    setStudyHistory([]);
    setNotifications([]);
    setXpEarned(0);
    setReviewsCompletedToday(0);
    setStreakDays(0);
    setCompletedStages({});
    setXpToday(0);
    setDailyXpGoalState(DEFAULT_DAILY_XP_GOAL);
    setLastStreakDate(null);
    setLongestStreak(0);
    setStreakFreezes(DEFAULT_STREAK_FREEZES);
    setActiveStageId(null);

    setActiveTrackState('jlpt');
    const firstUnlockedJlpt = curriculum.grammarPoints.find(
      (g) => g.track === 'jlpt' && isLevelUnlocked('jlpt', g.level, defaultLevels.jlpt)
    );
    setSelectedGrammarId(firstUnlockedJlpt?.id || 'jlpt-n5-wa');
    setFlashcardSourceMode('deck');
    setDarkModeState(false);
    setVoicePresetState('keiko');
    setSrsMultiplierState('1.0x');
    setVacationModeState(false);
    setHapticsEnabledState(true);
    setTranslationLangState('English');
    setFuriganaOnState(true);
    setLearnerNameState('Kenji');
    setDailyGoalMinutesState(20);
    setChatMessages([WELCOME_CHAT_MESSAGE]);

    void pushPayloadToCloud(
      {
        ...resetUnsigned,
        exportedAt: new Date().toISOString(),
      },
      { replace: true }
    );
  }, [curriculum.grammarPoints, haptic, pushPayloadToCloud]);

  const selectedGrammar =
    grammarPoints.find((g) => g.id === selectedGrammarId) ||
    grammarPoints.find((g) => g.track === activeTrack && isGrammarUnlocked(g)) ||
    grammarPoints.find((g) => g.track === activeTrack) ||
    grammarPoints[0];

  const unreadCount = notifications.filter((n) => n.unread).length;
  const geminiConfigured = Boolean(cloudHealth?.geminiConfigured);
  const streakCompletedToday = lastStreakDate === getLocalDateIso() && streakDays > 0;

  return (
    <AppContext.Provider
      value={{
        route,
        previousRoute,
        routeStack,
        navDirection,
        canGoBack,
        backLabel,
        navigate,
        goBack,
        activeTrack,
        setActiveTrack,
        currentLevelByTrack,
        currentTrackLevel,
        setCurrentLevelForTrack,
        advanceTrackLevel,
        isGrammarUnlocked,
        isItemLevelUnlocked,
        completedStages,
        xpToday,
        dailyXpGoal,
        setDailyXpGoal,
        lastStreakDate,
        longestStreak,
        streakFreezes,
        streakCompletedToday,
        dailyCheckins,
        activeStageId,
        startStagePractice,
        completeStagePractice,
        darkMode,
        setDarkMode,
        selectedGrammarId,
        setSelectedGrammarId,
        curriculum,
        curriculumSource,
        grammarPoints,
        selectedGrammar,
        recordSrsReview,
        savedGrammarIds,
        toggleSavedGrammar,
        customFlashcards,
        addCustomFlashcard,
        deleteCustomFlashcard,
        flashcardSourceMode,
        setFlashcardSourceMode,
        customNews,
        addCustomNews,
        readNewsIds,
        markNewsRead,
        customQuizzes,
        addCustomQuiz,
        quizAttempts,
        recordQuizAttempt,
        listeningProgress,
        recordListeningProgress,
        practicedChars,
        markCharPracticed,
        voicePreset,
        setVoicePreset,
        srsMultiplier,
        setSrsMultiplier,
        vacationMode,
        setVacationMode,
        hapticsEnabled,
        setHapticsEnabled,
        haptic,
        translationLang,
        setTranslationLang,
        furiganaOn,
        setFuriganaOn,
        learnerName,
        setLearnerName,
        dailyGoalMinutes,
        setDailyGoalMinutes,
        weeklyCheckins,
        toggleTodayCheckin,
        studyHistory,
        addStudyHistory,
        notifications,
        unreadCount,
        markAllNotificationsRead,
        markNotificationRead,
        dismissNotification,
        xpEarned,
        addXp,
        reviewsCompletedToday,
        incrementReviewsCompleted,
        chatMessages,
        setChatMessages,
        toastMessage,
        showToast,
        exportProgressJson,
        importProgressJson,
        resetAllProgress,
        syncStatus,
        lastSyncedAt,
        lastSyncError,
        cloudHealth,
        geminiConfigured,
        syncNow,
        pullFromCloud,
        pushToCloud,
        backendServerUrl,
        setBackendServerUrl,
        apiAuthToken,
        setApiAuthToken,
        geminiApiKey,
        setGeminiApiKey,
        geminiModel,
        setGeminiModel,
        elevenLabsApiKey,
        setElevenLabsApiKey,
        elevenLabsVoiceId,
        setElevenLabsVoiceId,
        elevenLabsModel,
        setElevenLabsModel,
        isFreshStart,
        streakDays,
      }}
    >
      {children}
    </AppContext.Provider>
  );
}

export function useApp(): AppContextValue {
  const ctx = useContext(AppContext);
  if (!ctx) {
    throw new Error('useApp must be used inside AppProvider');
  }
  return ctx;
}
