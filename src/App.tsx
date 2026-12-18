import { AnimatePresence, motion } from 'motion/react';
import { AppShell } from './components/AppShell';
import { AppProvider, useApp } from './context/AppContext';
import type { RouteId } from './types';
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
    <AppProvider>
      <BunproRouter />
    </AppProvider>
  );
}
