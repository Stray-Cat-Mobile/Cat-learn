# Cat Learn (`Stray-Cat-Software/Cat-learn`) — Static App Inventory

- **Source Origin**: Local web/PWA repository (`https://github.com/Stray-Cat-Software/Cat-learn.git`, commit `2c5de5a`)
- **Original App Name**: `Bunpro` / `Cat Learn` (`metadata.json` / `index.html`)
- **Decryption / Source Status**: **PASS — SOURCE AVAILABLE (NO FAIRPLAY DRM, `cryptid == 0` equivalent)**
- **Target Device / OS**: **iPhone XS Max** (`iPhone11,6`/`iPhone11,4`, `arm64`, `414×896 pt @3x`, Notch `44 pt` top / `34 pt` bottom) running **iOS 16.1.1** (`IPHONEOS_DEPLOYMENT_TARGET: "16.0"`, `SWIFT_VERSION: "5.0"`)
- **Signing & CI Mode**: Unsigned / inside-out ad-hoc `.ipa` via `.github/workflows/ios-build-ipa.yml` for **TrollStore 2 / Sideloadly / AltStore / SideStore**

## Original Runtime & Source Stack

- **Frontend Stack**: React `19.0.1`, Vite `8.3.0`, Tailwind CSS `4.3.3`, Motion `12.23.24`, Lucide React `0.546.0`, `vite-plugin-pwa` `2.0.0`, TypeScript
- **Backend / AI Proxy**: Express `4.21.2` (`server.ts`) exposing `POST /api/ai/chat` and `POST /api/ai/generate` via `@google/genai` `3.8.0` (`gemini-4-hydrogen`)
- **Web APIs Used**:
  - `localStorage` (`bunpro_*` keys)
  - `window.speechSynthesis` / `SpeechSynthesisUtterance` (3 voice personas: `keiko`, `kenji`, `haruka`; languages `ja-JP`, `en-US`, `zh-CN`, `ko-KR`)
  - `SpeechRecognition` / `webkitSpeechRecognition` (`ListeningView.tsx` shadowing)
  - `navigator.vibrate` (`haptics.ts`)
  - `navigator.onLine` + `online`/`offline` events (`useOnlineStatus.ts`)
  - HTML5 `<canvas>` (`KanjiVocabView.tsx` stroke pad)
  - Web `<svg>` (`StatsView.tsx` donut chart, `public/icon.svg`)

## Complete Inventory of Views, Components, Logic & Content

- **Views (`src/views/`, 15 screens)**:
  1. `ReviewView.tsx` (`review`)
  2. `StatsView.tsx` (`stats`)
  3. `ProfileView.tsx` (`profile`)
  4. `SettingsView.tsx` (`settings`)
  5. `SrsSessionView.tsx` (`srs-session`)
  6. `FlashcardsView.tsx` (`flashcards`)
  7. `TestsView.tsx` (`tests`)
  8. `DailyNewsView.tsx` (`daily-news`)
  9. `KanjiVocabView.tsx` (`kanji-vocab`)
  10. `ListeningView.tsx` (`listening`)
  11. `AiTutorView.tsx` (`ai-studio`)
  12. `GrammarDeckView.tsx` (`grammar-list`)
  13. `GrammarPointView.tsx` (`grammar-point`)
  14. `SavedGrammarView.tsx` (`saved`)
  15. `NotificationsView.tsx` (`notifications`)
- **Shared Components (`src/components/`, 6 modules)**:
  - `AppShell.tsx`, `AppBar.tsx` (`MainAppBar`, `SubPageHeader`), `TrackSwitcher.tsx`, `IosSheet.tsx`, `OfflineIndicator.tsx`, `PWAInstallButton.tsx`
- **Engine & Utilities (`src/utils/`, 4 modules)**:
  - `srsEngine.ts` (interval labels, `applySrsReview`, `mergeGrammarWithProgress`, `calculateRetentionBreakdown`, `evaluatePronunciationMatch`, `calculateLearnerLevel`)
  - `srsEngine.test.ts` (6 unit test suites)
  - `speech.ts` (`speakUtterance`)
  - `haptics.ts` (`triggerHaptic`)
- **Dataset (`src/data/tracksData.ts` + `ListeningView.tsx` + `AppContext.tsx`)**:
  - **4 Language Tracks**: `jlpt` (JLPT N3 · 日本語, Sakura Rose), `toeic` (TOEIC 750 · English, Warm Amber), `hsk` (HSK 4 · 中文, Vermilion Coral), `topik` (TOPIK II · 한국어, Sunset Plum)
  - **16 Grammar Points**: 7 JLPT, 3 TOEIC, 3 HSK, 3 TOPIK
  - **14 Built-in Flashcards**: 5 JLPT, 3 TOEIC, 3 HSK, 3 TOPIK
  - **9 SRS Typing Prompts**: 3 JLPT, 2 TOEIC, 2 HSK, 2 TOPIK
  - **14 Exam Quiz Questions**: JLPT (3 daily + 2 mini), TOEIC (2 daily + 1 mini), HSK (2 daily + 1 mini), TOPIK (2 daily + 1 mini)
  - **6 Graded News Articles**: 3 JLPT (with ruby furigana + clickable dictionary/grammar links), 1 TOEIC, 1 HSK, 1 TOPIK
  - **16 Writing Characters & 12 Vocabulary Items**: 4 characters + 3 vocabulary words per track
  - **8 Listening & Shadowing Exercises**: 2 episodes per track
  - **4 Initial Notifications** & **3 Initial Study History Entries**
- **Static Public Assets (`public/`)**:
  - `apple-touch-icon.png` (180×180, 2.2 KB)
  - `pwa-192x192.png` (192×192, 2.4 KB)
  - `pwa-512x512.png` (512×512, 8.9 KB)
  - `pwa-maskable-512x512.png` (512×512, 8.5 KB) -> composited onto `#D70070` into opaque 1024×1024 `AppIcon-1024.png`
  - `icon.svg` (512×512 vector badge)
  - Remote image URLs in `tracksData.ts`: `HERO_NEWS_IMAGE`, `KENJI_AVATAR_IMAGE` (loaded asynchronously via `AsyncImage` with native SwiftUI fallbacks)
