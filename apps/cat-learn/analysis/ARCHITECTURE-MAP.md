# Cat Learn (`cat-learn`) — iOS 16.1.1 (iPhone XS Max) Architecture Map

## 1. Entry Point, Platform Profile & Permissions

- **Entry Point**: `Sources/App/CatLearnApp.swift` (`@main struct CatLearnApp: App`), hosting `AppShellView` with `@StateObject var store = AppStore()` and `@StateObject var networkMonitor = NetworkMonitor()`.
- **Target Device**: iPhone XS Max (`iPhone11,6`/`iPhone11,4`, Apple A12 Bionic `arm64`, `414×896 pt @3x`, `44 pt` top notch safe area, `34 pt` bottom home indicator, 60 Hz OLED, 4 GB RAM).
- **OS Ceiling**: `IPHONEOS_DEPLOYMENT_TARGET: "16.0"`, `SWIFT_VERSION: "5.0"`, `MinimumOSVersion: "16.0"`. Strictly avoids all iOS 16.4+/17+/18+ APIs (`@Observable`, `SwiftData`, `ContentUnavailableView`, 2-param `.onChange`, `.sensoryFeedback`, `.symbolEffect`, `.presentationCornerRadius`, `.presentationBackground`).
- **`Info.plist` Permissions & Keys**:
  - `NSMicrophoneUsageDescription`: Required for `ListeningView` microphone recording (`AVAudioEngine`)
  - `NSSpeechRecognitionUsageDescription`: Required for `ListeningView` shadowing evaluation (`SFSpeechRecognizer`)
  - `NSAppTransportSecurity` (`NSAllowsLocalNetworking: true`): Allows connecting to a local Express AI server (`server.ts` on port `3000`) when configured in AI Tutor settings, alongside HTTPS Gemini REST calls.
  - `UISupportedInterfaceOrientations`: Portrait + Landscape Left/Right.
- **Entitlements**: Empty `<dict/>` (`Sources/Resources/Entitlements.plist`) for clean TrollStore 2 / Sideloadly / AltStore compatibility.

## 2. Navigation Graph & Screen Inventory (15 Routes)

- **Primary Bottom Tab Bar Routes** (`BOTTOM_NAV_ROUTES`: `review`, `stats`, `profile`, `settings`, plus `grammar-point` keeping tab bar visible per `src/App.tsx:21-27`):
  - Tab 1 (`review` / `grammar-point`) → `ReviewView` / `GrammarPointView`
  - Tab 2 (`stats`) → `StatsView`
  - Tab 3 (`profile`) → `ProfileView`
  - Tab 4 (`settings`) → `SettingsView`
- **Pushed / Focused Sub-Screens** (supporting back button & iOS left-edge swipe-back gesture `x <= 28pt`, `dx >= 70pt`, `|dy| < 60pt` per `AppShell.tsx:47-72`):
  - `srs-session` → `SRSSessionView`
  - `flashcards` → `FlashcardsView`
  - `tests` → `TestsView`
  - `daily-news` → `DailyNewsView`
  - `kanji-vocab` → `KanjiVocabView`
  - `listening` → `ListeningView`
  - `ai-studio` → `AITutorView`
  - `grammar-list` → `GrammarDeckView`
  - `saved` → `SavedGrammarView`
  - `notifications` → `NotificationsView`

## 3. Design Tokens & 8-Theme Matrix (`src/index.css` → `DesignSystem/Theme.swift`)

| Track | Light Primary | Light Bg | Light Surface | Light Surface-2 | Dark Primary | Dark Bg | Dark Surface | Dark Surface-2 |
|---|---|---|---|---|---|---|---|---|
| `jlpt` (Sakura Rose) | `#D70070` | `#FFF3F6` | `#FFFDFE` | `#FFE7ED` | `#F0529C` | `#1B1015` | `#26171E` | `#331E28` |
| `toeic` (Warm Amber) | `#B84A00` | `#FFF8F1` | `#FFFCF8` | `#FFEFDF` | `#F08A38` | `#1A130D` | `#251B13` | `#32241A` |
| `hsk` (Vermilion Coral) | `#C8281E` | `#FFF4F2` | `#FFFDFC` | `#FFEAE6` | `#EE5D52` | `#1B1110` | `#261817` | `#34201E` |
| `topik` (Sunset Plum) | `#9D286B` | `#FDF3FA` | `#FFFCFE` | `#F7E6F2` | `#D96CB0` | `#191018` | `#241723` | `#311F2F` |

Shared accents: `secondary: #7DC852`, `tertiary: #A77BE8`, `success: #217B44`, `warning: #AB6C00`, `danger: #BE423F`.

## 4. Core Models, SRS Engine & Persistence (`UserDefaults`)

- **SRS Engine (`src/utils/srsEngine.ts` → `Core/Engine/SRSEngine.swift`)**:
  - `MULTIPLIER_VALUE`: `0.75x`, `1.0x`, `1.25x`, `1.5x`
  - `BASE_INTERVAL_HOURS`: `Again = 1/6h (10m)`, `Hard = 12h`, `Good = 48h`, `Easy = 120h`
  - `stageFactor = max(1, 1 + (max(1, stageNum) - 4) * 0.25)`
  - Stage transitions: `Again` (`stage-1` min 1, `score-15` min 25), `Hard` (`min(10, stage)`, `score+4`), `Good` (`min(10, stage+1)`, `score+10`), `Easy` (`min(10, stage+2)`, `score+16`); Mastered threshold `nextStageNum >= 6`.
  - `evaluatePronunciationMatch`: strips whitespace & JP/CN/KR/EN punctuation, computes Dice character multiset coefficient (`(2 * shared) / (lenA + lenB)` clamped `[35, 99]`, `99` on exact match, `0` on empty).
  - `calculateLearnerLevel`: `200 XP` per level (`level = floor(xp / 200) + 1`).
- **Persistence Keys (`AppContext.tsx` → `AppStore.swift`)**:
  - `bunpro_active_track`, `bunpro_dark_mode`, `bunpro_grammar_progress_v1`, `bunpro_saved_grammar_ids`, `bunpro_custom_flashcards_v2`, `bunpro_custom_news_v2`, `bunpro_custom_quizzes_v2`, `bunpro_practiced_chars_v1`, `bunpro_voice_preset`, `bunpro_srs_multiplier`, `bunpro_vacation_mode`, `bunpro_haptics_enabled`, `bunpro_translation_lang`, `bunpro_furigana_on`, `bunpro_learner_name`, `bunpro_daily_goal_mins`, `bunpro_weekly_checkins`, `bunpro_study_history_v1`, `bunpro_notifications_v2`, `bunpro_xp_earned`, `bunpro_reviews_today`, plus `bunpro_ai_gemini_key`, `bunpro_ai_gemini_model`, `bunpro_ai_server_url`.

## 5. Native iOS Framework Mapping & Dependencies

- **Zero External Pods / SPM Required**: All features use iOS 16 system frameworks (`SwiftUI`, `UIKit`, `Combine`, `AVFoundation`, `Speech`, `Network`, `Foundation`).
- **Web-to-iOS Mapping**:
  - `window.speechSynthesis` → `AVSpeechSynthesizer` (`SpeechService.swift`)
  - `SpeechRecognition` → `SFSpeechRecognizer` + `AVAudioEngine` (`SpeechService.swift`)
  - `navigator.vibrate` → `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` / `UISelectionFeedbackGenerator` (`HapticsService.swift`)
  - `navigator.onLine` → `NWPathMonitor` (`NetworkMonitor.swift`)
  - HTML `<canvas>` → SwiftUI `Canvas` + `DragGesture` (`KanjiVocabView.swift`)
  - `<ruby>`/`<rt>` → Custom iOS 16 `Layout` (`FlowLayout`) rendering stacked ruby reading above tappable base text (`DailyNewsView.swift`)
  - Express `/api/ai/*` + `@google/genai` → `AITutorService` supporting direct Gemini REST API (`gemini-2.5-flash` or custom model), optional local/remote Express URL, AND built-in deterministic `OfflineAITutorEngine` fallback so all AI Tutor & Generator flows work offline out of the box.

## 6. Size & Resource Parity Plan

- Original repository is a web/PWA codebase (`public/` icon PNGs totaling ~22 KB + TypeScript source/data), not a binary `.ipa` (`originalBundleIdentifier: web:Stray-Cat-Software/Cat-learn`), so `verify-ios-parity.py` compares source/evidence/API parity without needing an `.ipa` baseline.
- `Assets.xcassets` includes the full opaque 1024×1024 `AppIcon` derived from `public/pwa-maskable-512x512.png`, `AccentColor`, and `LaunchBackground` colorsets, keeping bundle footprint lean (~2–4 MiB final `.ipa`) with zero placeholder assets.
