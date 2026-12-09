import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import {
  DEFAULT_SAVED_IDS,
  GRAMMAR_POINTS,
  INITIAL_NOTIFICATIONS,
} from '../data/tracksData';
import type {
  ChatMessage,
  FlashcardItem,
  GrammarPointItem,
  NewsArticle,
  NotificationItem,
  QuizQuestion,
  RouteId,
  TrackKey,
  VoicePreset,
} from '../types';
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
export type TranslationLang = 'English' | 'Vietnamese' | 'Japanese';
export type NavDirection = 'push' | 'pop' | 'tab';
export type FlashcardSourceMode = 'deck' | 'saved' | 'custom';

const PRIMARY_TAB_ROUTES: RouteId[] = ['review', 'stats', 'profile', 'settings'];

const ROUTE_TITLES: Record<RouteId, string> = {
  review: 'Review',
  stats: 'Stats',
  profile: 'Profile',
  settings: 'Settings',
  'srs-session': 'SRS Session',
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
  darkMode: boolean;
  setDarkMode: (dark: boolean) => void;
  selectedGrammarId: string;
  setSelectedGrammarId: (id: string) => void;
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
  customQuizzes: Partial<Record<TrackKey, QuizQuestion[]>>;
  addCustomQuiz: (track: TrackKey, questions: QuizQuestion[]) => void;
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
  resetAllProgress: () => void;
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

function readStringStorage(key: string, fallback: string): string {
  try {
    return localStorage.getItem(key) || fallback;
  } catch {
    return fallback;
  }
}

export function AppProvider({ children }: { children: React.ReactNode }) {
  const [routeStack, setRouteStack] = useState<RouteId[]>(['review']);
  const [navDirection, setNavDirection] = useState<NavDirection>('tab');

  const route = routeStack[routeStack.length - 1] || 'review';
  const previousRoute =
    routeStack.length > 1 ? routeStack[routeStack.length - 2] : 'review';
  const canGoBack = routeStack.length > 1 && !PRIMARY_TAB_ROUTES.includes(route);
  const backLabel = ROUTE_TITLES[previousRoute] || 'Back';

  const [activeTrack, setActiveTrackState] = useState<TrackKey>(() => {
    const saved = readStringStorage('bunpro_active_track', 'jlpt');
    return saved === 'toeic' || saved === 'hsk' || saved === 'topik' ? saved : 'jlpt';
  });
  const [darkMode, setDarkModeState] = useState<boolean>(() => {
    return readStringStorage('bunpro_dark_mode', 'false') === 'true';
  });
  const [selectedGrammarId, setSelectedGrammarId] = useState<string>('jlpt-wake');
  const [grammarProgress, setGrammarProgress] = useState<Record<string, GrammarProgressEntry>>(() =>
    readStorage<Record<string, GrammarProgressEntry>>('bunpro_grammar_progress_v1', {})
  );
  const [savedGrammarIds, setSavedGrammarIds] = useState<string[]>(() =>
    readStorage<string[]>('bunpro_saved_grammar_ids', DEFAULT_SAVED_IDS)
  );
  const [customFlashcards, setCustomFlashcards] = useState<FlashcardItem[]>(() =>
    readStorage<FlashcardItem[]>('bunpro_custom_flashcards_v2', [])
  );
  const [flashcardSourceMode, setFlashcardSourceMode] = useState<FlashcardSourceMode>('deck');
  const [customNews, setCustomNews] = useState<NewsArticle[]>(() =>
    readStorage<NewsArticle[]>('bunpro_custom_news_v2', [])
  );
  const [customQuizzes, setCustomQuizzes] = useState<Partial<Record<TrackKey, QuizQuestion[]>>>(() =>
    readStorage<Partial<Record<TrackKey, QuizQuestion[]>>>('bunpro_custom_quizzes_v2', {})
  );
  const [practicedChars, setPracticedChars] = useState<string[]>(() =>
    readStorage<string[]>('bunpro_practiced_chars_v1', [])
  );
  const [voicePreset, setVoicePresetState] = useState<VoicePreset>(() => {
    const v = readStringStorage('bunpro_voice_preset', 'keiko');
    return v === 'kenji' || v === 'haruka' ? v : 'keiko';
  });
  const [srsMultiplier, setSrsMultiplierState] = useState<SrsMultiplier>(() => {
    const m = readStringStorage('bunpro_srs_multiplier', '1.0x');
    return m === '0.75x' || m === '1.25x' || m === '1.5x' ? m : '1.0x';
  });
  const [vacationMode, setVacationModeState] = useState<boolean>(() => {
    return readStringStorage('bunpro_vacation_mode', 'false') === 'true';
  });
  const [hapticsEnabled, setHapticsEnabledState] = useState<boolean>(() => {
    return readStringStorage('bunpro_haptics_enabled', 'true') !== 'false';
  });
  const [translationLang, setTranslationLangState] = useState<TranslationLang>(() => {
    const l = readStringStorage('bunpro_translation_lang', 'English');
    return l === 'Vietnamese' || l === 'Japanese' ? l : 'English';
  });
  const [furiganaOn, setFuriganaOnState] = useState<boolean>(() => {
    return readStringStorage('bunpro_furigana_on', 'true') !== 'false';
  });
  const [learnerName, setLearnerNameState] = useState<string>(() =>
    readStringStorage('bunpro_learner_name', 'Kenji')
  );
  const [dailyGoalMinutes, setDailyGoalMinutesState] = useState<number>(() =>
    readStorage<number>('bunpro_daily_goal_mins', 20)
  );
  const [weeklyCheckins, setWeeklyCheckins] = useState<boolean[]>(() =>
    readStorage<boolean[]>('bunpro_weekly_checkins', [true, true, true, false, false, false, false])
  );
  const [studyHistory, setStudyHistory] = useState<StudyHistoryEntry[]>(() =>
    readStorage<StudyHistoryEntry[]>('bunpro_study_history_v1', INITIAL_STUDY_HISTORY)
  );
  const [notifications, setNotifications] = useState<NotificationItem[]>(() =>
    readStorage<NotificationItem[]>('bunpro_notifications_v2', INITIAL_NOTIFICATIONS)
  );
  const [xpEarned, setXpEarned] = useState<number>(() =>
    readStorage<number>('bunpro_xp_earned', 240)
  );
  const [reviewsCompletedToday, setReviewsCompletedToday] = useState<number>(() =>
    readStorage<number>('bunpro_reviews_today', 18)
  );
  const [chatMessages, setChatMessages] = useState<ChatMessage[]>([
    {
      id: 'welcome',
      sender: 'Bunpro AI',
      text: 'Ask me anything about grammar, nuance, or example sentences. Tap a prompt chip above or type your own question below.',
      isUser: false,
    },
  ]);
  const [toastMessage, setToastMessage] = useState<string | null>(null);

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
    () => GRAMMAR_POINTS.map((g) => mergeGrammarWithProgress(g, grammarProgress[g.id])),
    [grammarProgress]
  );

  const setActiveTrack = useCallback(
    (track: TrackKey) => {
      haptic('light');
      setActiveTrackState(track);
      writeStorage('bunpro_active_track', track);
      const firstForTrack = GRAMMAR_POINTS.find((g) => g.track === track);
      if (firstForTrack) {
        setSelectedGrammarId(firstForTrack.id);
      }
    },
    [haptic]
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
      setWeeklyCheckins((prev) => {
        if (prev[3]) return prev;
        const next = [...prev];
        next[3] = true;
        writeStorage('bunpro_weekly_checkins', next);
        return next;
      });
    },
    []
  );

  const recordSrsReview = useCallback(
    (grammarId: string, rating: SrsRating): GrammarProgressEntry | null => {
      const base = GRAMMAR_POINTS.find((g) => g.id === grammarId);
      if (!base) return null;
      const merged = mergeGrammarWithProgress(base, grammarProgress[grammarId]);
      const updated = applySrsReview(merged, rating, srsMultiplier);

      setGrammarProgress((prev) => {
        const next = { ...prev, [grammarId]: updated };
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
    [grammarProgress, srsMultiplier, addStudyHistory]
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

  const addCustomQuiz = useCallback((track: TrackKey, questions: QuizQuestion[]) => {
    setCustomQuizzes((prev) => {
      const existing = prev[track] || [];
      const next = { ...prev, [track]: [...questions, ...existing].slice(0, 12) };
      writeStorage('bunpro_custom_quizzes_v2', next);
      return next;
    });
  }, []);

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

  const toggleTodayCheckin = useCallback(() => {
    haptic('success');
    setWeeklyCheckins((prev) => {
      const next = [...prev];
      next[3] = !next[3];
      writeStorage('bunpro_weekly_checkins', next);
      return next;
    });
  }, [haptic]);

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

  const addXp = useCallback((amount: number) => {
    setXpEarned((prev) => {
      const next = prev + amount;
      writeStorage('bunpro_xp_earned', next);
      return next;
    });
  }, []);

  const incrementReviewsCompleted = useCallback(() => {
    setReviewsCompletedToday((prev) => {
      const next = prev + 1;
      writeStorage('bunpro_reviews_today', next);
      return next;
    });
  }, []);

  const exportProgressJson = useCallback(() => {
    return JSON.stringify(
      {
        exportedAt: new Date().toISOString(),
        learnerName,
        activeTrack,
        xpEarned,
        reviewsCompletedToday,
        srsMultiplier,
        dailyGoalMinutes,
        savedGrammarIds,
        grammarProgress,
        customFlashcards,
        practicedChars,
        studyHistory,
      },
      null,
      2
    );
  }, [
    learnerName,
    activeTrack,
    xpEarned,
    reviewsCompletedToday,
    srsMultiplier,
    dailyGoalMinutes,
    savedGrammarIds,
    grammarProgress,
    customFlashcards,
    practicedChars,
    studyHistory,
  ]);

  const resetAllProgress = useCallback(() => {
    haptic('warning');
    const keys = [
      'bunpro_grammar_progress_v1',
      'bunpro_saved_grammar_ids',
      'bunpro_custom_flashcards_v2',
      'bunpro_custom_news_v2',
      'bunpro_custom_quizzes_v2',
      'bunpro_practiced_chars_v1',
      'bunpro_weekly_checkins',
      'bunpro_study_history_v1',
      'bunpro_notifications_v2',
      'bunpro_xp_earned',
      'bunpro_reviews_today',
    ];
    try {
      keys.forEach((k) => localStorage.removeItem(k));
    } catch {
      // ignore
    }
    setGrammarProgress({});
    setSavedGrammarIds(DEFAULT_SAVED_IDS);
    setCustomFlashcards([]);
    setCustomNews([]);
    setCustomQuizzes({});
    setPracticedChars([]);
    setWeeklyCheckins([true, true, true, false, false, false, false]);
    setStudyHistory(INITIAL_STUDY_HISTORY);
    setNotifications(INITIAL_NOTIFICATIONS);
    setXpEarned(240);
    setReviewsCompletedToday(18);
  }, [haptic]);

  const selectedGrammar =
    grammarPoints.find((g) => g.id === selectedGrammarId) ||
    grammarPoints.find((g) => g.track === activeTrack) ||
    grammarPoints[0];

  const unreadCount = notifications.filter((n) => n.unread).length;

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
        darkMode,
        setDarkMode,
        selectedGrammarId,
        setSelectedGrammarId,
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
        customQuizzes,
        addCustomQuiz,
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
        resetAllProgress,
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
