# Cat Learn (`Bunpro — Grammar SRS & Language Lab`) — iOS 16.1.1 / iPhone XS Max Native Rebuild

Native Swift / SwiftUI 1:1 reconstruction of **Cat Learn** (`JLPT`, `TOEIC`, `HSK`, `TOPIK` multi-track grammar SRS, flashcards, graded news reader, kanji/hanzi/hangul writing pad, listening & shadowing, and AI tutor) targeting **iPhone XS Max (`414×896 pt @3x`, `arm64`, Notch safe areas)** on **iOS 16.1.1**.

## Target Device & Build Configuration

- **Device**: iPhone XS Max (`iPhone11,6` / `iPhone11,4`, A12 Bionic `arm64`, `414×896 pt @3x`)
- **OS**: iOS 16.1.1 (`IPHONEOS_DEPLOYMENT_TARGET: "16.0"`, `SWIFT_VERSION: "5.0"`)
- **Project SSOT**: [`apps/cat-learn/ios-app/project.yml`](apps/cat-learn/ios-app/project.yml) (XcodeGen)
- **Bundle Identifier**: `com.rebuild.catlearn`

## Features Included Across All 4 Tracks (`JLPT / TOEIC / HSK / TOPIK`)

- **Dynamic 8-Theme System**: Light & Dark palettes per track (`Sakura Rose`, `Warm Amber`, `Vermilion Coral`, `Sunset Plum`)
- **Review Hub & Typed SRS Queue**: Dynamic interval calculations (`Again / Hard / Good / Easy` with `0.75x / 1.0x / 1.25x / 1.5x` multiplier), Vacation Mode, filter bottom sheet, and XP tracking
- **Swipeable Flashcards**: 3D tap-to-flip cards, drag gestures (`Again` / `Good`), Track Deck / Saved / Custom modes, and custom card creator
- **Daily & Mini Tests**: Daily challenge, Rapid Mini Test, Timed Mock Exam (`3:00` countdown), AI Generated Mini Test, and 3 section quizzes
- **Daily News Reader**: Inline Furigana toggle via custom `FlowLayout`, tappable highlighted vocabulary/grammar words with Smart Dictionary sheet, TTS voice selector (`Keiko / Kenji / Haruka`), and translation toggle
- **Writing & Vocabulary**: Interactive `260×260` SwiftUI drawing `Canvas` with ghost guide toggle, undo/clear, practiced checkmarks, and searchable track vocabulary
- **Listening & Shadowing**: Native `AVSpeechSynthesizer` playback with speed controls (`0.75x / 1.0x / 1.25x`) and `SFSpeechRecognizer` microphone shadowing with pronunciation match scoring
- **AI Tutor & Lesson Generator**: Supports optional Gemini REST API or custom Express server (`server.ts`) plus a full built-in offline study guide & generator
- **Stats, Profile, Settings, Saved & Notifications**: Animated SRS stage donut chart, editable learner profile & weekly roadmap, persisted study history, JSON backup export, and progress reset

## Local Parity Check & Automatic GitHub Actions `.ipa` CI

Run the local iOS 16.1.1 parity gate:

```bash
python3 tools/verify-ios-parity.py cat-learn
```

Every push to `main` (or manual dispatch of **Actions → `iOS 16.1.1 (iPhone XS Max) Build & Unsigned IPA CI`**) runs:

1. `python3 tools/verify-ios-parity.py cat-learn --ci`
2. `xcodegen generate` & Simulator XCTests (`CatLearnTests`)
3. Unsigned `iphoneos` `arm64` Release build (`-destination "generic/platform=iOS"`)
4. Inside-out ad-hoc codesign & post-build `arm64` / `IOS` / `MinimumOSVersion <= 16.1` verification
5. Direct `.ipa` publish to **GitHub Releases (`latest-cat-learn`)** (`cat-learn-ios16.1.1-arm64.ipa`) for **TrollStore 2**, **Sideloadly**, **AltStore**, or **SideStore**
