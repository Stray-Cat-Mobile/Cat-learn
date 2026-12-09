export type TrackKey = 'jlpt' | 'toeic' | 'hsk' | 'topik';

export type RouteId =
  | 'review'
  | 'stats'
  | 'profile'
  | 'settings'
  | 'srs-session'
  | 'flashcards'
  | 'tests'
  | 'daily-news'
  | 'kanji-vocab'
  | 'listening'
  | 'ai-studio'
  | 'grammar-list'
  | 'grammar-point'
  | 'saved'
  | 'notifications';

export type VoicePreset = 'keiko' | 'kenji' | 'haruka';

export interface GrammarPointItem {
  id: string;
  track: TrackKey;
  title: string;
  badge: string;
  level: string;
  pos: string;
  srsStage: string;
  srsStageNum: number;
  score: number;
  status: 'pending' | 'mastered';
  nuance: string;
  formality: string;
  usage: string;
  construction: string;
  examples: string[];
  meaningShort: string;
  reviewsCount: number;
  retention: string;
}

export interface FlashcardItem {
  id: string;
  track: TrackKey;
  lang: string;
  stage: string;
  pattern: string;
  pos: string;
  meaning: string;
  nuance: string;
  jp: string;
  en: string;
  isCustom?: boolean;
}

export interface SrsPromptItem {
  id: string;
  grammarId: string;
  stage: string;
  before: string;
  blank: string;
  after: string;
  en: string;
  hint: string;
  speech: string;
}

export interface QuizQuestion {
  cat: string;
  prompt: string;
  en: string;
  options: string[];
  answer: number;
}

export interface QuizSet {
  key: string;
  title: string;
  questions: QuizQuestion[];
}

export interface NewsSegment {
  text: string;
  ruby?: string;
  dictWord?: {
    word: string;
    reading: string;
    meaning: string;
  };
  grammarId?: string;
}

export interface NewsArticle {
  id: string;
  track: TrackKey;
  lang: string;
  badge: string;
  date: string;
  readTime: string;
  titleSegments: NewsSegment[];
  paragraphs: NewsSegment[][];
  translation: string;
  speech: string;
  grammarIds: string[];
  isCustom?: boolean;
}

export interface CharPracticeItem {
  ch: string;
  meaning: string;
  readings: string;
  speak: string;
}

export interface VocabItem {
  word: string;
  sub: string;
  speak: string;
  raw: string;
  reading: string;
  meaning: string;
}

export interface ListeningExercise {
  badge: string;
  topic: string;
  native: string;
  trans: string;
  speech: string;
  q: string;
  opts: Array<{ text: string; ok: boolean }>;
  shadow: string;
}

export interface NotificationItem {
  id: string;
  section: 'today' | 'earlier';
  icon: string;
  iconBgClass: string;
  title: string;
  body: string;
  time: string;
  unread: boolean;
}

export interface ChatMessage {
  id: string;
  sender: string;
  text: string;
  isUser: boolean;
}
