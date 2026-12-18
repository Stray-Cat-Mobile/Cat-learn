import { Component, type ReactNode } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import { AppShell } from './components/AppShell';
import { AppProvider, useApp } from './context/AppContext';
import type { RouteId } from './types';
import { API_AUTH_TOKEN_STORAGE_KEY, BACKEND_URL_STORAGE_KEY } from './utils/apiBase';
import { AiTutorView } from './views/AiTutorView';
import { DailyNewsView } from './views/DailyNewsView';
import { FlashcardsView } from './views/FlashcardsView';
import { GrammarDeckView } from './views/GrammarDeckView';
import { GrammarPointView } from './views/GrammarPointView';
import { KanjiVocabView } from './views/KanjiVocabView';
import { ListeningView } from './views/ListeningView';
import { NotificationsView } from './views/NotificationsView';
import { ProfileView } from './views/ProfileView';
import { ReviewView } from './views/ReviewView';
import { RoadmapView } from './views/RoadmapView';
import { SavedGrammarView } from './views/SavedGrammarView';
import { SettingsView } from './views/SettingsView';
import { SrsSessionView } from './views/SrsSessionView';
import { StagePracticeView } from './views/StagePracticeView';
import { StatsView } from './views/StatsView';
import { TestsView } from './views/TestsView';

const PRESERVED_CACHE_KEYS = new Set<string>([
  BACKEND_URL_STORAGE_KEY,
  API_AUTH_TOKEN_STORAGE_KEY,
  'bunpro_ai_gemini_key',
  'bunpro_elevenlabs_api_key',
]);

class ErrorBoundary extends Component<{ children: ReactNode }, { error: Error | null }> {
  state: { error: Error | null } = { error: null };

  static getDerivedStateFromError(error: Error): { error: Error } {
    return { error };
  }

  private handleResetCache = () => {
    try {
      const keys: string[] = [];
      for (let i = 0; i < localStorage.length; i += 1) {
        const key = localStorage.key(i);
        if (key && key.startsWith('bunpro_') && !PRESERVED_CACHE_KEYS.has(key)) {
          keys.push(key);
        }
      }
      keys.forEach((key) => localStorage.removeItem(key));
    } catch {
      // ignore storage errors
    }
    window.location.reload();
  };

  render() {
    if (!this.state.error) return this.props.children;
    return (
      <div className="min-h-[100dvh] flex items-center justify-center p-6 bg-background text-ink">
        <div className="max-w-md w-full bg-surface border border-line rounded-3xl p-6 shadow-sm flex flex-col gap-4 text-center">
          <h1 className="font-headline text-headline-md text-ink">Something went wrong</h1>
          <p className="font-body text-body-md text-ink-2">
            The app hit an unexpected error while rendering. Your server URL and saved keys will be kept if you reset local cache.
          </p>
          <div className="flex items-center justify-center gap-3">
            <button
              type="button"
              onClick={() => window.location.reload()}
              className="py-2.5 px-4 rounded-full bg-primary text-on-primary font-label text-label-md cursor-pointer"
            >
              Reload
            </button>
            <button
              type="button"
              onClick={this.handleResetCache}
              className="py-2.5 px-4 rounded-full bg-surface-2 text-on-surface-2 border border-line font-label text-label-md cursor-pointer"
            >
              Reset local cache
            </button>
          </div>
        </div>
      </div>
    );
  }
}

const BOTTOM_NAV_ROUTES: RouteId[] = [
  'review',
  'roadmap',
  'stats',
  'profile',
  'settings',
  'grammar-point',
];

function BunproRouter() {
  const { route, navDirection } = useApp();
  const showBottomNav = BOTTOM_NAV_ROUTES.includes(route);

  const renderView = () => {
    switch (route) {
      case 'review':
        return <ReviewView />;
      case 'roadmap':
        return <RoadmapView />;
      case 'stats':
        return <StatsView />;
      case 'profile':
        return <ProfileView />;
      case 'settings':
        return <SettingsView />;
      case 'srs-session':
        return <SrsSessionView />;
      case 'stage-practice':
        return <StagePracticeView />;
      case 'flashcards':
        return <FlashcardsView />;
      case 'tests':
        return <TestsView />;
      case 'daily-news':
        return <DailyNewsView />;
      case 'kanji-vocab':
        return <KanjiVocabView />;
      case 'listening':
        return <ListeningView />;
      case 'ai-studio':
        return <AiTutorView />;
      case 'grammar-list':
        return <GrammarDeckView />;
      case 'grammar-point':
        return <GrammarPointView />;
      case 'saved':
        return <SavedGrammarView />;
      case 'notifications':
        return <NotificationsView />;
      default:
        return <ReviewView />;
    }
  };

  const initialX = navDirection === 'push' ? 28 : navDirection === 'pop' ? -24 : 0;

  return (
    <AppShell showBottomNav={showBottomNav}>
      <AnimatePresence mode="wait" initial={false}>
        <motion.div
          key={route}
          initial={{ opacity: 0, x: initialX }}
          animate={{ opacity: 1, x: 0 }}
          exit={{ opacity: 0, x: navDirection === 'pop' ? 18 : -14 }}
          transition={{ duration: 0.2, ease: [0.32, 0.72, 0, 1] }}
          className="flex-1 flex flex-col"
        >
          {renderView()}
        </motion.div>
      </AnimatePresence>
    </AppShell>
  );
}

export default function App() {
  return (
    <ErrorBoundary>
      <AppProvider>
        <BunproRouter />
      </AppProvider>
    </ErrorBoundary>
  );
}
