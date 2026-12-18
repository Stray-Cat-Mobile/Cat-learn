import type {
  CurriculumBundle,
  FlashcardItem,
  GrammarPointItem,
  LessonStage,
  LevelStageGroup,
  QuizQuestion,
  SrsPromptItem,
  StageCompletionRecord,
  StageExercise,
  StageRewardResult,
  StreakSnapshot,
  StreakUpdateResult,
  TrackKey,
  TrackMetaInfo,
  XPLevelInfo,
} from '../types';
import {
  getTrackLevels,
  isLevelUnlocked,
  normalizeTrackLevel,
} from './levelRoadmap';

export type {
  LessonStage,
  LevelStageGroup,
  StageCompletionRecord,
  StageExercise,
  StageRewardResult,
  StreakSnapshot,
  StreakUpdateResult,
  XPLevelInfo,
};

export interface StageCurriculumInput
  extends Pick<
    CurriculumBundle,
    'grammarPoints' | 'srsItemsByTrack' | 'flashcardsByTrack' | 'quizzesByTrack'
  > {
  trackMeta?: Partial<Record<TrackKey, Pick<TrackMetaInfo, 'langCode'>>>;
}

export interface StageRewardInput {
  baseXp: number;
  correctCount: number;
  totalCount: number;
  maxCombo: number;
  heartsLeft: number;
  isFirstClear: boolean;
  isBoss: boolean;
}

export interface StreakStateInput {
  streakDays: number;
  longestStreak: number;
  xpToday: number;
  dailyXpGoal: number;
  lastStreakDate: string | null;
  streakFreezes: number;
}

export const DEFAULT_DAILY_XP_GOAL = 50;
export const DEFAULT_STREAK_FREEZES = 2;
export const STAGE_DEFAULT_HEARTS = 5;
export const STAGE_PASS_ACCURACY_PCT = 60;
export const XP_PER_LEVEL = 150;

export const SAKURA_LEVEL_TITLES: readonly string[] = [
  'Sakura Seed',
  'Petal Reader',
  'Kana Walker',
  'Grammar Scholar',
  'Fluent Cat',
  'Sakura Master',
];

export const TRACK_LANG_CODES: Record<TrackKey, string> = {
  jlpt: 'ja-JP',
  toeic: 'en-US',
  hsk: 'zh-CN',
  topik: 'ko-KR',
};

const STAGE_ICONS: readonly string[] = [
  'auto_stories',
  'translate',
  'forum',
  'edit_note',
  'psychology',
  'bolt',
  'local_florist',
];

const CJK_PUNCT_RE = /^[、。？！，.,!?…・]+$/;
const JP_SPLIT_PUNCT = new Set(['、', '。', '？', '！', '，']);
const JP_PARTICLES = new Set(['は', 'が', 'を', 'に', 'で', 'へ', 'と', 'も', 'の']);
const JP_COMPOUND_PAIRS = new Set([
  'には',
  'では',
  'ので',
  'のに',
  'とは',
  'にも',
  'でも',
  'のは',
  'への',
  'との',
  'での',
  'です',
  'でき',
]);

const JP_KANJI_RE = /[\u4E00-\u9FFF\u3400-\u4DBF]/;
const JP_HIRAGANA_RE = /[\u3040-\u309F]/;

function charScriptKind(ch: string): 'kanji' | 'hiragana' | 'other' {
  if (JP_KANJI_RE.test(ch)) return 'kanji';
  if (JP_HIRAGANA_RE.test(ch)) return 'hiragana';
  return 'other';
}

const ZH_MARKERS: readonly string[] = [
  '越来越',
  '因为',
  '所以',
  '虽然',
  '但是',
  '不但',
  '而且',
  '除非',
  '否则',
  '由于',
  '因此',
  '既然',
  '无论',
  '以便',
  '宁可',
  '也不',
  '正在',
  '没有',
  '不是',
  '是',
  '有',
  '把',
  '比',
  '了',
  '得',
  '吗',
  '都',
  '就',
];

const FALLBACK_DISTRACTORS_BY_TRACK: Record<TrackKey, readonly string[]> = {
  jlpt: ['は', 'ている', 'ましょう', 'ために', 'かもしれない', 'わけにはいかない', 'おかげで'],
  toeic: ['is', 'at', 'download', 'reviewed', 'In spite of', 'supposed', 'Notwithstanding'],
  hsk: ['是', '吗', '有', '了', '比', '正在', '把'],
  topik: ['는', '어요', '고 싶어요', '뿐만 아니라', '바람에', '면 돼요', '수록'],
};

const FALLBACK_MEANINGS_BY_TRACK: Record<TrackKey, readonly string[]> = {
  jlpt: [
    'Topic marker particle',
    'Ongoing action or state',
    'Polite invitation or suggestion',
    'Expresses necessity or obligation',
  ],
  toeic: [
    'Core subject-verb agreement',
    'Time preposition rule',
    'Modal verb construction',
    'Formal business contrast clause',
  ],
  hsk: [
    'Equative noun sentence pattern',
    'Yes/No question particle',
    'Action completion aspect marker',
    'Correlative conjunction structure',
  ],
  topik: [
    'Topic and subject particles',
    'Polite present tense ending',
    'Expressing desire or intention',
    'Cause and contrast connector',
  ],
};

function hashString(input: string): number {
  let h = 2166136261;
  for (let i = 0; i < input.length; i += 1) {
    h ^= input.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function nextSeededFloat(state: { value: number }): number {
  state.value = (Math.imul(state.value, 1664525) + 1013904223) >>> 0;
  return state.value / 4294967296;
}

export function deterministicShuffle<T>(items: readonly T[], seed: string): T[] {
  const copy = [...items];
  const state = { value: hashString(seed) || 1 };
  for (let i = copy.length - 1; i > 0; i -= 1) {
    const j = Math.floor(nextSeededFloat(state) * (i + 1));
    const tmp = copy[i];
    copy[i] = copy[j];
    copy[j] = tmp;
  }
  return copy;
}

function deterministicShuffleNonIdentity<T>(items: readonly T[], seed: string): T[] {
  if (items.length <= 1) return [...items];
  const shuffled = deterministicShuffle(items, seed);
  const allSame = items.every((item) => item === items[0]);
  if (allSame) return shuffled;
  const isIdentical = shuffled.every((item, idx) => item === items[idx]);
  if (isIdentical) {
    return [...shuffled.slice(1), shuffled[0]];
  }
  return shuffled;
}

export function isSpaceDelimitedLang(langCode: string): boolean {
  const lower = (langCode || '').toLowerCase();
  return !lower.startsWith('ja') && !lower.startsWith('zh');
}

export function joinWordBankTokens(tokens: readonly string[], langCode: string): string {
  return isSpaceDelimitedLang(langCode) ? tokens.join(' ') : tokens.join('');
}

export function slugifyStageLevel(track: TrackKey, level: string): string {
  const normalized = normalizeTrackLevel(track, level);
  const rawSlug = normalized
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  const prefix = `${track}-`;
  return rawSlug.startsWith(prefix) ? rawSlug.slice(prefix.length) : rawSlug;
}

function extractCleanMeaning(grammar: GrammarPointItem): string {
  const short = (grammar.meaningShort || '').split(' · ')[0].trim();
  if (short) return short;
  const nuance = (grammar.nuance || '').trim();
  if (nuance) return nuance;
  return grammar.title;
}

function extractCorePattern(title: string): string {
  let cleaned = title
    .replace(/\([^)]*\)/g, '')
    .replace(/[～~…・]/g, '')
    .trim();
  if (cleaned.startsWith('-')) {
    cleaned = cleaned.slice(1).trim();
  }
  cleaned = cleaned.replace(/[？?！!。.]$/, '').trim();
  return cleaned || title.trim();
}

function buildGrammarExplanation(grammar: GrammarPointItem): string {
  const meaning = extractCleanMeaning(grammar);
  const detail = (grammar.usage || grammar.nuance || '').trim();
  if (detail && detail.toLowerCase() !== meaning.toLowerCase()) {
    return `${grammar.title}: ${meaning}. ${detail}`;
  }
  return `${grammar.title}: ${meaning}.`;
}

function segmentJapaneseSentence(clean: string): string[] {
  const chars = Array.from(clean);
  const chunks: string[] = [];
  let buf = '';

  for (let i = 0; i < chars.length; i += 1) {
    const ch = chars[i];
    const next = chars[i + 1] ?? '';

    // Split before a Kanji starting a new word after 2+ Hiragana chars (e.g. いい|天気, こんな|難しい)
    if (
      buf.length >= 2 &&
      charScriptKind(ch) === 'kanji' &&
      charScriptKind(chars[i - 1]) === 'hiragana'
    ) {
      chunks.push(buf);
      buf = '';
    }

    buf += ch;

    if (JP_SPLIT_PUNCT.has(ch)) {
      chunks.push(buf);
      buf = '';
      continue;
    }

    if (JP_PARTICLES.has(ch) && Array.from(buf).length >= 2) {
      const pair = ch + next;
      if (!JP_SPLIT_PUNCT.has(next) && !JP_COMPOUND_PAIRS.has(pair) && next !== '') {
        chunks.push(buf);
        buf = '';
      }
    }
  }
  if (buf) chunks.push(buf);
  return chunks;
}

function segmentChineseSentence(clean: string): string[] {
  const chunks: string[] = [];
  let buf = '';
  let i = 0;

  while (i < clean.length) {
    const ch = clean[i];
    if (JP_SPLIT_PUNCT.has(ch)) {
      buf += ch;
      chunks.push(buf);
      buf = '';
      i += 1;
      continue;
    }

    let matchedMarker = '';
    for (const marker of ZH_MARKERS) {
      if (clean.startsWith(marker, i)) {
        matchedMarker = marker;
        break;
      }
    }

    if (matchedMarker) {
      if (buf) {
        chunks.push(buf);
        buf = '';
      }
      chunks.push(matchedMarker);
      i += matchedMarker.length;
    } else {
      buf += ch;
      i += 1;
    }
  }

  if (buf) chunks.push(buf);
  return chunks;
}

function chooseCjkSplitIndex(chars: readonly string[], isJapanese: boolean): number {
  const hasTrailingPunct = chars.length > 2 && CJK_PUNCT_RE.test(chars[chars.length - 1]);
  const effectiveLen = hasTrailingPunct ? chars.length - 1 : chars.length;
  const target = effectiveLen <= 3 ? Math.ceil(effectiveLen / 2) : Math.floor(effectiveLen / 2);

  if (isJapanese && effectiveLen >= 4) {
    // Prefer splitting on a script transition (e.g. Kanji -> Hiragana or Hiragana -> Kanji) nearest midpoint
    let bestBoundary = -1;
    let bestDist = Infinity;
    for (let i = 1; i < effectiveLen; i += 1) {
      if (charScriptKind(chars[i - 1]) !== charScriptKind(chars[i])) {
        const dist = Math.abs(i - target);
        if (dist < bestDist) {
          bestDist = dist;
          bestBoundary = i;
        }
      }
    }
    if (bestBoundary > 0 && bestBoundary < chars.length) {
      return bestBoundary;
    }
  }

  return Math.max(1, Math.min(chars.length - 1, target));
}

function rebalanceCjkChunks(initialChunks: string[], isJapanese: boolean): string[] {
  const chunks = initialChunks.filter((c) => c.length > 0);
  if (chunks.length === 0) return [];

  // Merge standalone punctuation into preceding chunk so tiles stay natural
  for (let i = chunks.length - 1; i > 0; i -= 1) {
    if (CJK_PUNCT_RE.test(chunks[i])) {
      chunks[i - 1] += chunks[i];
      chunks.splice(i, 1);
    }
  }

  // Merge shortest adjacent pair until <= 7 chunks
  while (chunks.length > 7) {
    let bestIdx = 0;
    let bestLen = Infinity;
    for (let i = 0; i < chunks.length - 1; i += 1) {
      const combined = Array.from(chunks[i]).length + Array.from(chunks[i + 1]).length;
      if (combined < bestLen) {
        bestLen = combined;
        bestIdx = i;
      }
    }
    chunks[bestIdx] = chunks[bestIdx] + chunks[bestIdx + 1];
    chunks.splice(bestIdx + 1, 1);
  }

  // Split longest chunk until >= 4 chunks (when enough characters exist)
  while (chunks.length < 4) {
    let longestIdx = -1;
    let longestLen = 1;
    for (let i = 0; i < chunks.length; i += 1) {
      const len = Array.from(chunks[i]).length;
      if (len > longestLen) {
        longestLen = len;
        longestIdx = i;
      }
    }
    if (longestIdx < 0 || longestLen < 2) break;
    const chars = Array.from(chunks[longestIdx]);
    const splitAt = chooseCjkSplitIndex(chars, isJapanese);
    const left = chars.slice(0, splitAt).join('');
    const right = chars.slice(splitAt).join('');
    chunks.splice(longestIdx, 1, left, right);
  }

  return chunks;
}

export function tokenizeSentenceForWordBank(sentence: string, langCode: string): string[] {
  const clean = isSpaceDelimitedLang(langCode)
    ? sentence.trim().replace(/\s+/g, ' ')
    : sentence.trim();
  if (!clean) return [];

  if (isSpaceDelimitedLang(langCode)) {
    const words = clean.split(' ').filter(Boolean);
    if (words.length <= 7) return words;

    const target = words.length >= 13 ? 7 : 6;
    const chunks: string[] = [];
    let start = 0;
    for (let i = 0; i < target; i += 1) {
      const remainingWords = words.length - start;
      const remainingBuckets = target - i;
      const take = Math.ceil(remainingWords / remainingBuckets);
      chunks.push(words.slice(start, start + take).join(' '));
      start += take;
    }
    return chunks;
  }

  const chars = Array.from(clean);
  if (chars.length <= 4) {
    return chars;
  }

  const isJapanese = langCode.toLowerCase().startsWith('ja');
  const initial = isJapanese
    ? segmentJapaneseSentence(clean)
    : segmentChineseSentence(clean);

  return rebalanceCjkChunks(initial, isJapanese);
}

export function buildStagesForLevel(
  track: TrackKey,
  level: string,
  grammarPoints: readonly GrammarPointItem[]
): LessonStage[] {
  const normalizedLevel = normalizeTrackLevel(track, level);
  const seenIds = new Set<string>();
  const levelGrammar = grammarPoints.filter((g) => {
    if (g.track !== track) return false;
    if (normalizeTrackLevel(track, g.level) !== normalizedLevel) return false;
    if (seenIds.has(g.id)) return false;
    seenIds.add(g.id);
    return true;
  });

  if (levelGrammar.length === 0) return [];

  const stages: LessonStage[] = levelGrammar.map((g, idx) => ({
    id: `stage-${g.id}`,
    track,
    level: normalizedLevel,
    order: idx + 1,
    title: g.title,
    subtitle: extractCleanMeaning(g),
    grammarIds: [g.id],
    isBoss: false,
    baseXp: 25,
    icon: STAGE_ICONS[idx % STAGE_ICONS.length],
  }));

  stages.push({
    id: `stage-boss-${track}-${slugifyStageLevel(track, normalizedLevel)}`,
    track,
    level: normalizedLevel,
    order: levelGrammar.length + 1,
    title: `${normalizedLevel} Boss Checkpoint`,
    subtitle: `Master all ${levelGrammar.length} patterns to unlock the next milestone`,
    grammarIds: levelGrammar.map((g) => g.id),
    isBoss: true,
    baseXp: 50,
    icon: 'emoji_events',
  });

  return stages;
}

export function buildAllStagesForTrack(
  track: TrackKey,
  grammarPoints: readonly GrammarPointItem[]
): LevelStageGroup[] {
  const levels = getTrackLevels(track);
  return levels.map((level) => ({
    track,
    level,
    stages: buildStagesForLevel(track, level, grammarPoints),
  }));
}

export function findStageById(
  stageId: string,
  grammarPoints: readonly GrammarPointItem[]
): LessonStage | null {
  const tracks: TrackKey[] = ['jlpt', 'toeic', 'hsk', 'topik'];
  for (const track of tracks) {
    const groups = buildAllStagesForTrack(track, grammarPoints);
    for (const group of groups) {
      const found = group.stages.find((s) => s.id === stageId);
      if (found) return found;
    }
  }
  return null;
}

export function isStageUnlocked(
  stage: LessonStage,
  levelStages: readonly LessonStage[],
  completedStages: Record<string, StageCompletionRecord>,
  currentTrackLevel: string
): boolean {
  if (!isLevelUnlocked(stage.track, stage.level, currentTrackLevel)) {
    return false;
  }
  if (stage.order <= 1) {
    return true;
  }
  if ((completedStages[stage.id]?.stars ?? 0) >= 1) {
    return true;
  }

  const ordered = [...levelStages].sort((a, b) => a.order - b.order);
  const directPrev = ordered.find((s) => s.order === stage.order - 1);
  const fallbackPrev = ordered.filter((s) => s.order < stage.order).pop();
  const prevStage = directPrev ?? fallbackPrev;

  if (!prevStage) {
    return true;
  }
  return (completedStages[prevStage.id]?.stars ?? 0) >= 1;
}

export function findNextPlayableStage(
  levelStages: readonly LessonStage[],
  completedStages: Record<string, StageCompletionRecord>,
  currentTrackLevel: string
): LessonStage | null {
  const ordered = [...levelStages].sort((a, b) => a.order - b.order);
  for (const stage of ordered) {
    const unlocked = isStageUnlocked(stage, ordered, completedStages, currentTrackLevel);
    const completed = (completedStages[stage.id]?.stars ?? 0) >= 1;
    if (unlocked && !completed) {
      return stage;
    }
  }
  return ordered.find((s) => isStageUnlocked(s, ordered, completedStages, currentTrackLevel)) ?? null;
}

function collectFourOptions(
  correct: string,
  candidates: readonly string[],
  fallbacks: readonly string[],
  seed: string
): string[] {
  const unique: string[] = [correct];
  const seen = new Set<string>([correct.trim().toLowerCase()]);

  const tryAdd = (pool: readonly string[]) => {
    for (const raw of pool) {
      const cleaned = raw.trim();
      if (!cleaned) continue;
      const key = cleaned.toLowerCase();
      if (seen.has(key)) continue;
      seen.add(key);
      unique.push(cleaned);
      if (unique.length >= 4) break;
    }
  };

  tryAdd(deterministicShuffle(candidates, `${seed}-cand`));
  if (unique.length < 4) {
    tryAdd(fallbacks);
  }
  return deterministicShuffle(unique, `${seed}-opts`);
}

function findSynthesizedBlank(
  grammar: GrammarPointItem,
  preferSecondExample: boolean
): {
  before: string;
  blank: string;
  after: string;
  fullSentence: string;
  acceptedAnswers: string[];
} {
  const examples = grammar.examples.map((e) => e.trim()).filter(Boolean);
  const orderedExamples =
    preferSecondExample && examples.length > 1
      ? [examples[1], examples[0], ...examples.slice(2)]
      : examples;

  const core = extractCorePattern(grammar.title);

  for (const ex of orderedExamples) {
    // Special smooth handling for Japanese embedded question かどうかわからない
    if (core === 'かわからない' && ex.includes('かどうかわからない')) {
      const idx = ex.indexOf('かどうかわからない');
      return {
        before: ex.slice(0, idx),
        blank: 'かどうかわからない',
        after: ex.slice(idx + 'かどうかわからない'.length),
        fullSentence: ex,
        acceptedAnswers: ['かどうかわからない', 'かわからない'],
      };
    }

    const idx = ex.indexOf(core);
    if (idx >= 0 && core.length > 0) {
      return {
        before: ex.slice(0, idx),
        blank: core,
        after: ex.slice(idx + core.length),
        fullSentence: ex,
        acceptedAnswers: [core],
      };
    }

    const lowerIdx = ex.toLowerCase().indexOf(core.toLowerCase());
    if (lowerIdx >= 0 && core.length > 0) {
      const exactMatch = ex.slice(lowerIdx, lowerIdx + core.length);
      return {
        before: ex.slice(0, lowerIdx),
        blank: exactMatch,
        after: ex.slice(lowerIdx + core.length),
        fullSentence: ex,
        acceptedAnswers: [exactMatch, core],
      };
    }
  }

  const fallbackSentence = orderedExamples[0] || grammar.title;
  return {
    before: '',
    blank: core,
    after: '',
    fullSentence: fallbackSentence,
    acceptedAnswers: [core, grammar.title],
  };
}

function normalizeSubtitleCheck(raw: string): string {
  return raw
    .normalize('NFKC')
    .replace(/[’‘]/g, "'")
    .trim()
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .replace(/[.?!。？！]+$/, '')
    .trim();
}

function escapeRegex(raw: string): string {
  return raw.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

export function safeSrsSubtitle(
  en: string | undefined,
  fullSentence: string,
  speech: string | undefined,
  track: TrackKey,
  blank: string | undefined,
  fallback: string
): string {
  const trimmed = (en || '').trim();
  if (!trimmed) return fallback;
  const normEn = normalizeSubtitleCheck(trimmed);
  if (!normEn) return fallback;
  if (
    normEn === normalizeSubtitleCheck(fullSentence) ||
    (speech && normEn === normalizeSubtitleCheck(speech))
  ) {
    return fallback;
  }
  if (track === 'toeic' && blank && blank.trim()) {
    for (const part of blank.split('/')) {
      const normPart = normalizeSubtitleCheck(part);
      if (!normPart) continue;
      const pattern = new RegExp(`(?:^|[^a-z0-9])${escapeRegex(normPart)}(?=$|[^a-z0-9])`, 'i');
      if (pattern.test(normEn)) {
        return fallback;
      }
    }
  }
  return trimmed;
}

function selectSentenceForWordBank(
  grammar: GrammarPointItem,
  matchingSrs: readonly SrsPromptItem[],
  matchingFlashcards: readonly FlashcardItem[],
  langCode: string
): { sentence: string; translationCue: string } {
  const candidates: Array<{ sentence: string; cue: string }> = [];
  const seen = new Set<string>();

  const pushCandidate = (sentence: string | undefined, cue: string) => {
    if (!sentence) return;
    const trimmed = isSpaceDelimitedLang(langCode)
      ? sentence.trim().replace(/\s+/g, ' ')
      : sentence.trim();
    if (!trimmed || seen.has(trimmed)) return;
    seen.add(trimmed);
    candidates.push({ sentence: trimmed, cue });
  };

  const defaultCue = `${grammar.title} — ${extractCleanMeaning(grammar)}`;

  for (const srs of matchingSrs) {
    const full = `${srs.before}${srs.blank}${srs.after}`;
    const target = srs.speech || full;
    pushCandidate(target, safeSrsSubtitle(srs.en, full, srs.speech, grammar.track, undefined, defaultCue));
  }
  for (const fc of matchingFlashcards) {
    pushCandidate(fc.jp, safeSrsSubtitle(fc.en, fc.jp, fc.jp, grammar.track, undefined, defaultCue));
  }
  for (const ex of grammar.examples) {
    const matchedSrs = matchingSrs.find((s) => s.speech.trim() === ex.trim());
    const matchedFc = matchingFlashcards.find((f) => f.jp.trim() === ex.trim());
    const rawCue = matchedSrs?.en || matchedFc?.en;
    pushCandidate(ex, safeSrsSubtitle(rawCue, ex, matchedSrs?.speech, grammar.track, undefined, defaultCue));
  }

  if (candidates.length === 0) {
    return { sentence: grammar.title, translationCue: defaultCue };
  }

  if (isSpaceDelimitedLang(langCode)) {
    const ideal = candidates.find((c) => {
      const count = c.sentence.split(' ').length;
      return count >= 4 && count <= 10;
    });
    if (ideal) return { sentence: ideal.sentence, translationCue: ideal.cue };

    const atLeastFour = candidates.find((c) => c.sentence.split(' ').length >= 4);
    if (atLeastFour) return { sentence: atLeastFour.sentence, translationCue: atLeastFour.cue };

    return { sentence: candidates[0].sentence, translationCue: candidates[0].cue };
  }

  const idealCjk = candidates.find((c) => {
    const len = Array.from(c.sentence).length;
    return len >= 8 && len <= 24;
  });
  if (idealCjk) return { sentence: idealCjk.sentence, translationCue: idealCjk.cue };

  const decentCjk = candidates.find((c) => Array.from(c.sentence).length >= 6);
  if (decentCjk) return { sentence: decentCjk.sentence, translationCue: decentCjk.cue };

  return { sentence: candidates[0].sentence, translationCue: candidates[0].cue };
}

function buildMeaningChoiceExercise(
  id: string,
  grammar: GrammarPointItem,
  trackGrammar: readonly GrammarPointItem[],
  langCode: string
): StageExercise {
  const correct = extractCleanMeaning(grammar);
  const sameLevelDistractors = trackGrammar
    .filter((g) => g.id !== grammar.id && g.level === grammar.level)
    .map(extractCleanMeaning);
  const otherLevelDistractors = trackGrammar
    .filter((g) => g.id !== grammar.id && g.level !== grammar.level)
    .map(extractCleanMeaning);

  const options = collectFourOptions(
    correct,
    [...sameLevelDistractors, ...otherLevelDistractors],
    FALLBACK_MEANINGS_BY_TRACK[grammar.track],
    id
  );

  return {
    id,
    kind: 'meaning-choice',
    grammarId: grammar.id,
    prompt: `What does "${grammar.title}" mean?`,
    subtitle: grammar.construction || grammar.pos,
    targetSpeech: grammar.examples[0] || grammar.title,
    langCode,
    options,
    correctAnswer: correct,
    explanation: buildGrammarExplanation(grammar),
    hint: grammar.pos || grammar.construction,
  };
}

function quizMatchesGrammar(quiz: QuizQuestion, grammar: GrammarPointItem): boolean {
  const ans = quiz.options[quiz.answer]?.trim();
  if (!ans) return false;
  const core = extractCorePattern(grammar.title).trim();
  return core.length > 0 && (ans.includes(core) || core.includes(ans));
}

function buildFillBlankExercise(
  id: string,
  grammar: GrammarPointItem,
  trackGrammar: readonly GrammarPointItem[],
  trackSrs: readonly SrsPromptItem[],
  trackQuizzes: readonly QuizQuestion[],
  langCode: string
): StageExercise {
  const matchedSrs = trackSrs.find((s) => s.grammarId === grammar.id);
  const blankDistractors: string[] = [];
  for (const s of trackSrs) {
    if (s.grammarId !== grammar.id && s.blank.trim()) {
      blankDistractors.push(s.blank.trim());
    }
  }
  for (const g of trackGrammar) {
    if (g.id !== grammar.id) {
      blankDistractors.push(extractCorePattern(g.title));
    }
  }

  if (matchedSrs) {
    const options = collectFourOptions(
      matchedSrs.blank,
      blankDistractors,
      FALLBACK_DISTRACTORS_BY_TRACK[grammar.track],
      id
    );
    const fullSentence = `${matchedSrs.before}${matchedSrs.blank}${matchedSrs.after}`;
    const targetSpeech = matchedSrs.speech || fullSentence;
    return {
      id,
      kind: 'fill-blank',
      grammarId: grammar.id,
      prompt: 'Choose the best pattern to complete the sentence',
      subtitle: safeSrsSubtitle(
        matchedSrs.en,
        fullSentence,
        matchedSrs.speech,
        grammar.track,
        matchedSrs.blank,
        extractCleanMeaning(grammar)
      ),
      sentenceBefore: matchedSrs.before,
      sentenceAfter: matchedSrs.after,
      targetSpeech,
      langCode,
      options,
      correctAnswer: matchedSrs.blank,
      explanation: buildGrammarExplanation(grammar),
      hint: matchedSrs.hint || grammar.construction,
    };
  }

  // Try matching a curated same-level quiz question whose answer matches this grammar's core pattern
  const grammarLevel = normalizeTrackLevel(grammar.track, grammar.level);
  const matchedQuiz = trackQuizzes.find(
    (q) =>
      q.level &&
      normalizeTrackLevel(grammar.track, q.level) === grammarLevel &&
      quizMatchesGrammar(q, grammar)
  );

  if (matchedQuiz && matchedQuiz.options[matchedQuiz.answer]) {
    const parts = matchedQuiz.prompt.split(/（[\s　]+）|_{3,}/);
    const sentenceBefore = parts.length >= 2 ? parts[0] : '';
    const sentenceAfter = parts.length >= 2 ? parts.slice(1).join('') : '';
    if (parts.length >= 2 && (sentenceBefore.trim().length > 0 || sentenceAfter.trim().length > 0)) {
      const correctAnswer = matchedQuiz.options[matchedQuiz.answer];
      const options = collectFourOptions(
        correctAnswer,
        matchedQuiz.options,
        FALLBACK_DISTRACTORS_BY_TRACK[grammar.track],
        id
      );
      return {
        id,
        kind: 'fill-blank',
        grammarId: grammar.id,
        prompt: 'Choose the best pattern to complete the sentence',
        subtitle: matchedQuiz.en,
        sentenceBefore,
        sentenceAfter,
        targetSpeech: `${sentenceBefore}${correctAnswer}${sentenceAfter}`,
        langCode,
        options,
        correctAnswer,
        explanation: buildGrammarExplanation(grammar),
        hint: grammar.construction || grammar.pos,
      };
    }
  }

  const synth = findSynthesizedBlank(grammar, false);
  const options = collectFourOptions(
    synth.blank,
    blankDistractors,
    FALLBACK_DISTRACTORS_BY_TRACK[grammar.track],
    id
  );

  return {
    id,
    kind: 'fill-blank',
    grammarId: grammar.id,
    prompt: 'Choose the best pattern to complete the sentence',
    subtitle: extractCleanMeaning(grammar),
    sentenceBefore: synth.before,
    sentenceAfter: synth.after,
    targetSpeech: synth.fullSentence,
    langCode,
    options,
    correctAnswer: synth.blank,
    explanation: buildGrammarExplanation(grammar),
    hint: grammar.construction || grammar.pos,
  };
}

function buildListenMatchExercise(
  id: string,
  grammar: GrammarPointItem,
  trackGrammar: readonly GrammarPointItem[],
  trackSrs: readonly SrsPromptItem[],
  trackFlashcards: readonly FlashcardItem[],
  langCode: string
): StageExercise {
  const matchedSrs = trackSrs.find((s) => s.grammarId === grammar.id);
  const matchedFc = trackFlashcards.find((f) => f.pattern === grammar.title);

  const speech =
    matchedSrs?.speech?.trim() ||
    matchedFc?.jp?.trim() ||
    grammar.examples[0]?.trim() ||
    grammar.title;

  const translation = matchedSrs?.en?.trim() || matchedFc?.en?.trim() || '';
  const useMeaningMode =
    grammar.track !== 'toeic' &&
    translation.length > 0 &&
    translation.toLowerCase() !== speech.toLowerCase();

  if (useMeaningMode) {
    const meaningPool: string[] = [];
    for (const s of trackSrs) {
      if (s.grammarId !== grammar.id && s.en.trim()) {
        meaningPool.push(s.en.trim());
      }
    }
    for (const f of trackFlashcards) {
      if (f.pattern !== grammar.title && f.en.trim()) {
        meaningPool.push(f.en.trim());
      }
    }
    const options = collectFourOptions(
      translation,
      meaningPool,
      FALLBACK_MEANINGS_BY_TRACK[grammar.track],
      id
    );

    return {
      id,
      kind: 'listen-match',
      grammarId: grammar.id,
      prompt: 'Listen carefully and choose the matching meaning',
      subtitle: 'Tap the speaker to replay normal or slow speed',
      targetSpeech: speech,
      langCode,
      options,
      correctAnswer: translation,
      explanation: `${speech} — ${translation}. ${buildGrammarExplanation(grammar)}`,
      hint: `Focus on the pattern "${grammar.title}".`,
    };
  }

  const sentencePool: string[] = [];
  for (const s of trackSrs) {
    if (s.grammarId !== grammar.id && s.speech.trim()) {
      sentencePool.push(s.speech.trim());
    }
  }
  for (const g of trackGrammar) {
    if (g.id !== grammar.id && g.examples[0]?.trim()) {
      sentencePool.push(g.examples[0].trim());
    }
  }

  const options = collectFourOptions(
    speech,
    sentencePool,
    trackGrammar.map((g) => g.examples[0] || g.title),
    id
  );

  return {
    id,
    kind: 'listen-match',
    grammarId: grammar.id,
    prompt: 'Listen carefully and choose the sentence you hear',
    subtitle: 'Tap the speaker to replay normal or slow speed',
    targetSpeech: speech,
    langCode,
    options,
    correctAnswer: speech,
    explanation: buildGrammarExplanation(grammar),
    hint: `Listen for "${grammar.title}".`,
  };
}

function buildSentenceBuildExercise(
  id: string,
  grammar: GrammarPointItem,
  trackSrs: readonly SrsPromptItem[],
  trackFlashcards: readonly FlashcardItem[],
  langCode: string
): StageExercise {
  const matchingSrs = trackSrs.filter((s) => s.grammarId === grammar.id);
  const matchingFc = trackFlashcards.filter((f) => f.pattern === grammar.title);
  const { sentence, translationCue } = selectSentenceForWordBank(
    grammar,
    matchingSrs,
    matchingFc,
    langCode
  );

  const orderedTokens = tokenizeSentenceForWordBank(sentence, langCode);
  const wordBank = deterministicShuffleNonIdentity(orderedTokens, id);

  return {
    id,
    kind: 'sentence-build',
    grammarId: grammar.id,
    prompt: 'Build the sentence in the right order',
    subtitle: translationCue,
    targetSpeech: sentence,
    langCode,
    wordBank,
    correctAnswer: sentence,
    explanation: buildGrammarExplanation(grammar),
    hint: grammar.construction || grammar.pos,
  };
}

function buildTypeAnswerExercise(
  id: string,
  grammar: GrammarPointItem,
  trackSrs: readonly SrsPromptItem[],
  langCode: string
): StageExercise {
  const matchedSrs = trackSrs.find((s) => s.grammarId === grammar.id);

  if (matchedSrs) {
    const accepted = new Set<string>([matchedSrs.blank.trim()]);
    for (const part of matchedSrs.blank.split('/')) {
      const t = part.trim();
      if (t) accepted.add(t);
    }

    const fullSentence = `${matchedSrs.before}${matchedSrs.blank}${matchedSrs.after}`;
    const targetSpeech = matchedSrs.speech || fullSentence;
    return {
      id,
      kind: 'type-answer',
      grammarId: grammar.id,
      prompt: 'Type the missing grammar pattern',
      subtitle: safeSrsSubtitle(
        matchedSrs.en,
        fullSentence,
        matchedSrs.speech,
        grammar.track,
        matchedSrs.blank,
        extractCleanMeaning(grammar)
      ),
      sentenceBefore: matchedSrs.before,
      sentenceAfter: matchedSrs.after,
      targetSpeech,
      langCode,
      correctAnswer: matchedSrs.blank.trim(),
      acceptedAnswers: Array.from(accepted),
      explanation: buildGrammarExplanation(grammar),
      hint: matchedSrs.hint || grammar.construction,
    };
  }

  const synth = findSynthesizedBlank(grammar, true);
  return {
    id,
    kind: 'type-answer',
    grammarId: grammar.id,
    prompt: 'Type the missing grammar pattern',
    subtitle: extractCleanMeaning(grammar),
    sentenceBefore: synth.before,
    sentenceAfter: synth.after,
    targetSpeech: synth.fullSentence,
    langCode,
    correctAnswer: synth.blank,
    acceptedAnswers: Array.from(new Set(synth.acceptedAnswers)),
    explanation: buildGrammarExplanation(grammar),
    hint: grammar.construction || grammar.pos,
  };
}

function buildQuizFillBlankExercise(
  id: string,
  quiz: QuizQuestion,
  fallbackGrammar: GrammarPointItem,
  langCode: string
): StageExercise | null {
  const correctAnswer = quiz.options[quiz.answer]?.trim();
  if (!correctAnswer) return null;

  const parts = quiz.prompt.split(/（[\s　]+）|_{3,}/);
  if (parts.length < 2) return null;
  const sentenceBefore = parts[0];
  const sentenceAfter = parts.slice(1).join('');
  if (sentenceBefore.trim().length === 0 && sentenceAfter.trim().length === 0) return null;

  const options = collectFourOptions(
    correctAnswer,
    quiz.options,
    FALLBACK_DISTRACTORS_BY_TRACK[fallbackGrammar.track],
    id
  );

  return {
    id,
    kind: 'fill-blank',
    grammarId: fallbackGrammar.id,
    prompt: 'Boss Checkpoint: Complete the sentence',
    subtitle: quiz.en,
    sentenceBefore,
    sentenceAfter,
    targetSpeech: `${sentenceBefore}${correctAnswer}${sentenceAfter}`,
    langCode,
    options,
    correctAnswer,
    explanation: `${quiz.cat}: "${correctAnswer}" completes "${quiz.en}".`,
    hint: quiz.cat,
  };
}

export function buildExercisesForStage(
  stage: LessonStage,
  curriculum: StageCurriculumInput
): StageExercise[] {
  const track = stage.track;
  const langCode =
    curriculum.trackMeta?.[track]?.langCode || TRACK_LANG_CODES[track] || 'ja-JP';

  const trackGrammar = curriculum.grammarPoints.filter((g) => g.track === track);
  const trackSrs = curriculum.srsItemsByTrack[track] ?? [];
  const trackFlashcards = curriculum.flashcardsByTrack[track] ?? [];
  const trackQuizBucket = curriculum.quizzesByTrack[track];
  const trackQuizzes: QuizQuestion[] = [
    ...(trackQuizBucket?.daily ?? []),
    ...(trackQuizBucket?.mini ?? []),
  ];

  const stageGrammar = stage.grammarIds
    .map((gid) => trackGrammar.find((g) => g.id === gid))
    .filter((g): g is GrammarPointItem => Boolean(g));

  const fallbackGrammar =
    stageGrammar.length > 0
      ? stageGrammar
      : trackGrammar.filter(
          (g) => normalizeTrackLevel(track, g.level) === normalizeTrackLevel(track, stage.level)
        );

  if (fallbackGrammar.length === 0) return [];

  if (!stage.isBoss) {
    const target = fallbackGrammar[0];
    return [
      buildMeaningChoiceExercise(`${stage.id}-ex-1`, target, trackGrammar, langCode),
      buildFillBlankExercise(
        `${stage.id}-ex-2`,
        target,
        trackGrammar,
        trackSrs,
        trackQuizzes,
        langCode
      ),
      buildListenMatchExercise(
        `${stage.id}-ex-3`,
        target,
        trackGrammar,
        trackSrs,
        trackFlashcards,
        langCode
      ),
      buildSentenceBuildExercise(
        `${stage.id}-ex-4`,
        target,
        trackSrs,
        trackFlashcards,
        langCode
      ),
      buildTypeAnswerExercise(`${stage.id}-ex-5`, target, trackSrs, langCode),
    ];
  }

  // Boss Checkpoint: 6 mixed exercises covering all grammar points in the level
  const pickGrammar = (idx: number) => fallbackGrammar[idx % fallbackGrammar.length];
  const levelQuizzes = trackQuizzes.filter(
    (q) => q.level && normalizeTrackLevel(track, q.level) === normalizeTrackLevel(track, stage.level)
  );

  const exercises: StageExercise[] = [
    buildMeaningChoiceExercise(`${stage.id}-ex-1`, pickGrammar(0), trackGrammar, langCode),
    buildFillBlankExercise(
      `${stage.id}-ex-2`,
      pickGrammar(1),
      trackGrammar,
      trackSrs,
      trackQuizzes,
      langCode
    ),
    buildListenMatchExercise(
      `${stage.id}-ex-3`,
      pickGrammar(2),
      trackGrammar,
      trackSrs,
      trackFlashcards,
      langCode
    ),
    buildSentenceBuildExercise(
      `${stage.id}-ex-4`,
      pickGrammar(3),
      trackSrs,
      trackFlashcards,
      langCode
    ),
  ];

  const ex5Id = `${stage.id}-ex-5`;
  const ex5Target = pickGrammar(4);
  let bossQuiz: StageExercise | null = null;
  for (const q of levelQuizzes) {
    if (!quizMatchesGrammar(q, ex5Target)) continue;
    const candidate = buildQuizFillBlankExercise(ex5Id, q, ex5Target, langCode);
    if (candidate) {
      bossQuiz = candidate;
      break;
    }
  }
  if (!bossQuiz) {
    for (const q of levelQuizzes) {
      const matchedGrammar = fallbackGrammar.find((g) => quizMatchesGrammar(q, g));
      if (!matchedGrammar) continue;
      const candidate = buildQuizFillBlankExercise(ex5Id, q, matchedGrammar, langCode);
      if (candidate) {
        bossQuiz = candidate;
        break;
      }
    }
  }

  exercises.push(
    bossQuiz ?? buildMeaningChoiceExercise(ex5Id, ex5Target, trackGrammar, langCode)
  );

  exercises.push(
    buildTypeAnswerExercise(
      `${stage.id}-ex-6`,
      pickGrammar(fallbackGrammar.length - 1),
      trackSrs,
      langCode
    )
  );

  return exercises;
}

function normalizeAnswerForCompare(raw: string, stripGrammarMarkers: boolean): string {
  let text = raw.trim();
  if (stripGrammarMarkers) {
    text = text
      .replace(/^[～〜~…・\-]+/, '')
      .replace(/[～〜~…・\-。.?？!！]+$/, '')
      .trim();
  }
  return text.normalize('NFKC').trim().toLowerCase().replace(/\s+/g, ' ');
}

export function checkStageExerciseAnswer(
  exercise: StageExercise,
  userAnswer: string
): boolean {
  const trimmed = userAnswer.trim();
  if (!trimmed) return false;

  if (exercise.kind === 'type-answer') {
    const normUser = normalizeAnswerForCompare(trimmed, true);
    if (!normUser) return false;
    const accepted = [
      exercise.correctAnswer,
      ...(exercise.acceptedAnswers ?? []),
    ];
    return accepted.some((ans) => normalizeAnswerForCompare(ans, true) === normUser);
  }

  return (
    normalizeAnswerForCompare(trimmed, false) ===
    normalizeAnswerForCompare(exercise.correctAnswer, false)
  );
}

export function calculateStageReward(input: StageRewardInput): StageRewardResult {
  const safeTotal = Math.max(1, Math.round(input.totalCount));
  const safeCorrect = Math.max(0, Math.min(safeTotal, Math.round(input.correctCount)));
  const accuracyPct = Math.round((safeCorrect / safeTotal) * 100);
  const heartsLeft = Math.max(0, Math.round(input.heartsLeft));
  const passed = accuracyPct >= STAGE_PASS_ACCURACY_PCT && heartsLeft > 0;

  if (!passed) {
    return {
      passed: false,
      accuracyPct,
      stars: 0,
      baseXp: 0,
      comboBonus: 0,
      accuracyBonus: 0,
      firstClearBonus: 0,
      totalXp: 0,
    };
  }

  const stars: 1 | 2 | 3 = accuracyPct >= 95 ? 3 : accuracyPct >= 80 ? 2 : 1;
  const baseXp = Math.max(0, Math.round(input.baseXp));
  const comboSteps = Math.max(0, Math.min(10, Math.round(input.maxCombo) - 1));
  const comboBonus = comboSteps * 3;
  const accuracyBonus = accuracyPct === 100 ? 15 : accuracyPct >= 80 ? 8 : 0;
  const firstClearBonus = input.isFirstClear ? (input.isBoss ? 30 : 15) : 0;
  const totalXp = baseXp + comboBonus + accuracyBonus + firstClearBonus;

  return {
    passed: true,
    accuracyPct,
    stars,
    baseXp,
    comboBonus,
    accuracyBonus,
    firstClearBonus,
    totalXp,
  };
}

export function getLocalDateIso(date: Date = new Date()): string {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function parseDateIsoToUtcMs(iso: string): number | null {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso.trim());
  if (!match) return null;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  return Date.UTC(year, month - 1, day);
}

export function diffCalendarDays(fromIso: string, toIso: string): number {
  const fromMs = parseDateIsoToUtcMs(fromIso);
  const toMs = parseDateIsoToUtcMs(toIso);
  if (fromMs === null || toMs === null) return 0;
  return Math.round((toMs - fromMs) / 86_400_000);
}

export function reconcileStreakOnLaunch(
  state: StreakStateInput,
  todayIso: string = getLocalDateIso(),
  vacationMode: boolean = false
): StreakSnapshot {
  const dailyXpGoal = Math.max(10, Math.round(state.dailyXpGoal || DEFAULT_DAILY_XP_GOAL));
  const streakFreezes = Math.max(0, Math.round(state.streakFreezes));
  const baseStreak = Math.max(0, Math.round(state.streakDays));
  const longestStreak = Math.max(baseStreak, Math.max(0, Math.round(state.longestStreak)));
  const lastStreakDate = state.lastStreakDate ? state.lastStreakDate.trim().slice(0, 10) : null;

  if (!lastStreakDate) {
    return {
      streakDays: baseStreak,
      longestStreak,
      xpToday: Math.max(0, Math.round(state.xpToday)),
      dailyXpGoal,
      lastStreakDate: null,
      streakFreezes,
      completedToday: false,
      streakExtendedToday: false,
      freezeUsed: false,
    };
  }

  const gap = diffCalendarDays(lastStreakDate, todayIso);

  // Same calendar day (or clock shifted backward)
  if (gap <= 0) {
    return {
      streakDays: baseStreak,
      longestStreak,
      xpToday: Math.max(0, Math.round(state.xpToday)),
      dailyXpGoal,
      lastStreakDate,
      streakFreezes,
      completedToday: baseStreak > 0,
      streakExtendedToday: false,
      freezeUsed: false,
    };
  }

  // New day -> daily XP counter resets to 0
  if (gap === 1) {
    return {
      streakDays: baseStreak,
      longestStreak,
      xpToday: 0,
      dailyXpGoal,
      lastStreakDate,
      streakFreezes,
      completedToday: false,
      streakExtendedToday: false,
      freezeUsed: false,
    };
  }

  // Missed exactly 1 full calendar day (gap === 2): protected if freeze available or vacationMode
  if (gap === 2) {
    const protectedStreak = vacationMode || streakFreezes > 0 ? baseStreak : 0;
    return {
      streakDays: protectedStreak,
      longestStreak,
      xpToday: 0,
      dailyXpGoal,
      lastStreakDate,
      streakFreezes,
      completedToday: false,
      streakExtendedToday: false,
      freezeUsed: false,
    };
  }

  // Missed > 1 calendar day (gap > 2): only vacationMode preserves streak
  return {
    streakDays: vacationMode ? baseStreak : 0,
    longestStreak,
    xpToday: 0,
    dailyXpGoal,
    lastStreakDate,
    streakFreezes,
    completedToday: false,
    streakExtendedToday: false,
    freezeUsed: false,
  };
}

export function applyDailyActivity(
  state: StreakStateInput,
  gainedXp: number,
  todayIso: string = getLocalDateIso(),
  vacationMode: boolean = false,
  countsAsActivity: boolean = false
): StreakUpdateResult {
  const safeGainedXp = Math.max(0, Math.round(Number.isFinite(gainedXp) ? gainedXp : 0));
  const dailyXpGoal = Math.max(10, Math.round(state.dailyXpGoal || DEFAULT_DAILY_XP_GOAL));
  const baseStreak = Math.max(0, Math.round(state.streakDays));
  const baseLongest = Math.max(baseStreak, Math.max(0, Math.round(state.longestStreak)));
  let streakFreezes = Math.max(0, Math.round(state.streakFreezes));
  const lastStreakDate = state.lastStreakDate ? state.lastStreakDate.trim().slice(0, 10) : null;

  if (safeGainedXp <= 0 && !countsAsActivity) {
    const reconciled = reconcileStreakOnLaunch(state, todayIso, vacationMode);
    return {
      nextState: reconciled,
      streakExtendedToday: false,
      freezeUsed: false,
      dailyGoalJustReached: false,
    };
  }

  const isSameDay = lastStreakDate !== null && diffCalendarDays(lastStreakDate, todayIso) <= 0;
  const prevXpToday =
    lastStreakDate === null || isSameDay ? Math.max(0, Math.round(state.xpToday)) : 0;
  const nextXpToday = prevXpToday + safeGainedXp;
  const dailyGoalJustReached = prevXpToday < dailyXpGoal && nextXpToday >= dailyXpGoal;

  let nextStreakDays = baseStreak;
  let streakExtendedToday = false;
  let freezeUsed = false;

  if (!lastStreakDate) {
    if (baseStreak > 0) {
      // Legacy profile migrating without a stored streak date: preserve existing streak
      nextStreakDays = baseStreak;
      streakExtendedToday = false;
    } else {
      nextStreakDays = 1;
      streakExtendedToday = true;
    }
  } else if (baseStreak === 0) {
    nextStreakDays = 1;
    streakExtendedToday = true;
  } else {
    const gap = diffCalendarDays(lastStreakDate, todayIso);
    if (gap <= 0) {
      // Already active today — do not double-increment streak
      nextStreakDays = baseStreak;
      streakExtendedToday = false;
    } else if (gap === 1) {
      // Consecutive next calendar day
      nextStreakDays = baseStreak + 1;
      streakExtendedToday = true;
    } else if (gap === 2) {
      // Missed 1 full day: recover via vacationMode or consume 1 Streak Freeze
      if (vacationMode) {
        nextStreakDays = baseStreak + 1;
        streakExtendedToday = true;
      } else if (streakFreezes > 0) {
        streakFreezes -= 1;
        nextStreakDays = baseStreak + 1;
        streakExtendedToday = true;
        freezeUsed = true;
      } else {
        nextStreakDays = 1;
        streakExtendedToday = true;
      }
    } else {
      // Missed > 1 full day
      if (vacationMode) {
        nextStreakDays = baseStreak + 1;
        streakExtendedToday = true;
      } else {
        nextStreakDays = 1;
        streakExtendedToday = true;
      }
    }
  }

  const nextLongestStreak = Math.max(baseLongest, nextStreakDays);
  const nextLastStreakDate =
    lastStreakDate && diffCalendarDays(lastStreakDate, todayIso) < 0 ? lastStreakDate : todayIso;

  const nextState: StreakSnapshot = {
    streakDays: nextStreakDays,
    longestStreak: nextLongestStreak,
    xpToday: nextXpToday,
    dailyXpGoal,
    lastStreakDate: nextLastStreakDate,
    streakFreezes,
    completedToday: true,
    streakExtendedToday,
    freezeUsed,
  };

  return {
    nextState,
    streakExtendedToday,
    freezeUsed,
    dailyGoalJustReached,
  };
}

export function calculateXpLevelInfo(totalXp: number): XPLevelInfo {
  const safeXp = Math.max(0, Math.floor(Number.isFinite(totalXp) ? totalXp : 0));
  const level = Math.floor(safeXp / XP_PER_LEVEL) + 1;
  const xpIntoLevel = safeXp % XP_PER_LEVEL;
  const titleIndex = Math.min(SAKURA_LEVEL_TITLES.length - 1, level - 1);

  return {
    level,
    title: SAKURA_LEVEL_TITLES[titleIndex],
    xpIntoLevel,
    xpForNextLevel: XP_PER_LEVEL,
    progressPct: Math.round((xpIntoLevel / XP_PER_LEVEL) * 100),
  };
}
