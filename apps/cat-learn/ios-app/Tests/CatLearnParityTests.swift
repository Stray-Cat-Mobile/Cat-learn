// Port of src/utils/srsEngine.test.ts + Store / TracksData / AI / Theme parity tests
// Evidence: apps/Cat-learn/src/utils/srsEngine.test.ts, apps/Cat-learn/src/data/tracksData.ts

import XCTest
@testable import CatLearn

final class CatLearnParityTests: XCTestCase {
    // MARK: - SRSEngine Tests (src/utils/srsEngine.test.ts)

    func testFormatIntervalHours() {
        XCTAssertEqual(SRSEngine.formatIntervalHours(1.0 / 6.0), "10m")
        XCTAssertEqual(SRSEngine.formatIntervalHours(12), "12h")
        XCTAssertEqual(SRSEngine.formatIntervalHours(48), "2d")
        XCTAssertEqual(SRSEngine.formatIntervalHours(36), "1.5d")
    }

    func testIntervalLabelsScaleWithMultiplier() {
        let standard = SRSEngine.getIntervalLabels(stageNum: 4, multiplier: .standard)
        let faster = SRSEngine.getIntervalLabels(stageNum: 4, multiplier: .rapid)
        let slower = SRSEngine.getIntervalLabels(stageNum: 4, multiplier: .slow)

        XCTAssertEqual(standard[.again], "10m")
        XCTAssertEqual(standard[.hard], "12h")
        XCTAssertEqual(standard[.good], "2d")
        XCTAssertEqual(standard[.easy], "5d")

        XCTAssertEqual(faster[.hard], "18h")
        XCTAssertEqual(faster[.good], "3d")
        XCTAssertEqual(faster[.easy], "7.5d")

        XCTAssertEqual(slower[.hard], "9h")
        XCTAssertEqual(slower[.good], "1.5d")
    }

    func testApplySRSReviewTransitions() {
        let promoted = SRSEngine.applySRSReview(
            srsStageNum: 5,
            score: 80,
            reviewsCount: 10,
            rating: .good,
            multiplier: .standard,
            nowIso: "2026-12-09T00:00:00.000Z"
        )
        XCTAssertEqual(promoted.srsStageNum, 6)
        XCTAssertEqual(promoted.status, .mastered)
        XCTAssertEqual(promoted.srsStage, "Master")
        XCTAssertEqual(promoted.score, 90)
        XCTAssertEqual(promoted.reviewsCount, 11)

        let missed = SRSEngine.applySRSReview(
            srsStageNum: 4,
            score: 75,
            reviewsCount: 10,
            rating: .again,
            multiplier: .standard,
            nowIso: "2026-12-09T00:00:00.000Z"
        )
        XCTAssertEqual(missed.srsStageNum, 3)
        XCTAssertEqual(missed.status, .pending)
        XCTAssertEqual(missed.score, 60)
        XCTAssertEqual(missed.nextDueLabel, "10m")
    }

    func testRetentionBreakdown() {
        let mockItems = [
            GrammarPointItem(
                id: "1", track: .jlpt, title: "A", badge: "N3", level: "N3", pos: "Verb",
                srsStage: "Master", srsStageNum: 7, score: 100, status: .mastered,
                nuance: "", formality: "", usage: "", construction: "", examples: [],
                meaningShort: "", reviewsCount: 20, retention: "100%"
            ),
            GrammarPointItem(
                id: "2", track: .jlpt, title: "B", badge: "N3", level: "N3", pos: "Verb",
                srsStage: "SRS Stage 3", srsStageNum: 3, score: 60, status: .pending,
                nuance: "", formality: "", usage: "", construction: "", examples: [],
                meaningShort: "", reviewsCount: 10, retention: "60%"
            ),
        ]
        let stats = SRSEngine.calculateRetentionBreakdown(mockItems)
        XCTAssertEqual(stats.masteredCount, 1)
        XCTAssertEqual(stats.pendingCount, 1)
        XCTAssertEqual(stats.masteredPct, 50)
        XCTAssertEqual(stats.learningPct, 50)
        XCTAssertEqual(stats.retentionPct, 80.0, accuracy: 0.01)
        XCTAssertEqual(stats.totalReviews, 30)
    }

    func testPronunciationMatch() {
        XCTAssertEqual(
            SRSEngine.evaluatePronunciationMatch(
                expected: "今夜は寝るわけにはいかない。",
                heard: "今夜は寝るわけにはいかない"
            ),
            99
        )
        let partial = SRSEngine.evaluatePronunciationMatch(
            expected: "All staff are supposed to join the briefing.",
            heard: "All staff are supposed to join"
        )
        XCTAssertTrue(partial >= 70 && partial < 99)
        XCTAssertEqual(SRSEngine.evaluatePronunciationMatch(expected: "abc", heard: ""), 0)
    }

    func testLearnerLevelCalculation() {
        let lvl = SRSEngine.calculateLearnerLevel(xp: 240)
        XCTAssertEqual(lvl.level, 2)
        XCTAssertEqual(lvl.xpIntoLevel, 40)
        XCTAssertEqual(lvl.progressPct, 20)
    }

    // MARK: - TracksData Completeness Parity

    func testAllFourTracksDatasetCompleteness() {
        XCTAssertEqual(TracksData.grammarPoints.count, 16)
        XCTAssertEqual(TracksData.defaultSavedIds.count, 4)
        XCTAssertEqual(TracksData.initialNotifications.count, 4)
        XCTAssertEqual(TracksData.initialStudyHistory.count, 3)

        for track in TrackKey.allCases {
            XCTAssertNotNil(TracksData.trackMeta[track])
            XCTAssertFalse((TracksData.flashcardsByTrack[track] ?? []).isEmpty)
            XCTAssertFalse((TracksData.srsItemsByTrack[track] ?? []).isEmpty)
            XCTAssertFalse((TracksData.quizzesByTrack[track]?.daily ?? []).isEmpty)
            XCTAssertFalse((TracksData.quizzesByTrack[track]?.mini ?? []).isEmpty)
            XCTAssertFalse((TracksData.newsByTrack[track] ?? []).isEmpty)
            XCTAssertEqual(TracksData.kanjiVocabByTrack[track]?.chars.count, 4)
            XCTAssertEqual(TracksData.kanjiVocabByTrack[track]?.vocab.count, 3)
            XCTAssertEqual(TracksData.listeningByTrack[track]?.count, 2)
        }
    }

    // MARK: - AppStore State & Persistence Parity

    func testAppStoreNavigationAndMutationsPersistAndReset() {
        let suiteName = "catlearn.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = AppStore(defaults: defaults)
        XCTAssertEqual(store.route, .review)
        XCTAssertFalse(store.canGoBack)

        store.navigate(to: .srsSession)
        XCTAssertEqual(store.route, .srsSession)
        XCTAssertTrue(store.canGoBack)
        XCTAssertEqual(store.backLabel, "Review")

        store.goBack()
        XCTAssertEqual(store.route, .review)

        store.setActiveTrack(.toeic)
        XCTAssertEqual(store.activeTrack, .toeic)
        XCTAssertEqual(store.selectedGrammar.track, .toeic)

        store.addCustomFlashcard(
            track: .toeic,
            lang: "en-US",
            stage: "TOEIC 750 · Custom",
            pattern: "Tentative",
            pos: "Adj",
            meaning: "Provisional",
            nuance: "Test",
            jp: "A tentative schedule.",
            en: "A provisional schedule."
        )
        XCTAssertEqual(store.customFlashcards.count, 1)

        let updated = store.recordSRSReview(grammarId: "jlpt-zaru", rating: .good)
        XCTAssertEqual(updated?.srsStageNum, 5)
        XCTAssertTrue(store.exportProgressJSON().contains("\"learnerName\""))

        store.geminiAPIKey = "AIza-test-key"
        store.geminiModel = "gemini-2.5-pro"
        store.elevenLabsAPIKey = "sk-test-11labs"
        store.elevenLabsVoiceId = "custom-voice-1"
        store.elevenLabsModel = "eleven_flash_v2_5"

        store.resetAllProgress()
        XCTAssertTrue(store.isFreshStart)
        XCTAssertEqual(store.customFlashcards.count, 0)
        XCTAssertEqual(store.xpEarned, 0)
        XCTAssertEqual(store.reviewsCompletedToday, 0)
        XCTAssertEqual(store.streakDays, 0)
        XCTAssertTrue(store.studyHistory.isEmpty)
        XCTAssertTrue(store.savedGrammarIds.isEmpty)
        XCTAssertTrue(store.notifications.isEmpty)
        XCTAssertEqual(store.weeklyCheckins, Array(repeating: false, count: 7))
        XCTAssertEqual(store.activeTrack, .jlpt)
        XCTAssertTrue(store.grammarPoints.allSatisfy { $0.srsStageNum == 1 && $0.score == 0 && $0.status == .pending })

        // API keys remain intact across study progress reset
        XCTAssertEqual(store.geminiAPIKey, "AIza-test-key")
        XCTAssertEqual(store.elevenLabsAPIKey, "sk-test-11labs")

        // Persists across AppStore re-instantiation
        let reloaded = AppStore(defaults: defaults)
        XCTAssertTrue(reloaded.isFreshStart)
        XCTAssertEqual(reloaded.xpEarned, 0)
        XCTAssertEqual(reloaded.reviewsCompletedToday, 0)
        XCTAssertEqual(reloaded.streakDays, 0)
        XCTAssertTrue(reloaded.studyHistory.isEmpty)
        XCTAssertTrue(reloaded.savedGrammarIds.isEmpty)
        XCTAssertTrue(reloaded.notifications.isEmpty)
        XCTAssertTrue(reloaded.grammarPoints.allSatisfy { $0.srsStageNum == 1 && $0.score == 0 })
    }

    func testGeminiAndElevenLabsAPIConfigPersistence() {
        let suiteName = "catlearn.api.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = AppStore(defaults: defaults)
        store.geminiAPIKey = "AIzaTest123"
        store.geminiModel = "gemini-2.5-pro"
        store.elevenLabsAPIKey = "sk_11labs_456"
        store.elevenLabsVoiceId = "voice_abc"
        store.elevenLabsModel = "eleven_turbo_v2_5"

        let reloaded = AppStore(defaults: defaults)
        XCTAssertEqual(reloaded.geminiAPIKey, "AIzaTest123")
        XCTAssertEqual(reloaded.geminiModel, "gemini-2.5-pro")
        XCTAssertEqual(reloaded.elevenLabsAPIKey, "sk_11labs_456")
        XCTAssertEqual(reloaded.elevenLabsVoiceId, "voice_abc")
        XCTAssertEqual(reloaded.elevenLabsModel, "eleven_turbo_v2_5")
    }

    // MARK: - AI Highlight Segmentation & Offline Engine Parity

    func testOfflineAIEngineAndSegmentHighlights() {
        let segments = AITutorService.buildSegmentsWithHighlights(
            text: "最近のおかげで電車に乗ります。",
            highlights: [
                GeneratedNewsHighlight(word: "おかげで", reading: "okagede", meaning: "Thanks to"),
                GeneratedNewsHighlight(word: "電車", reading: "densha", meaning: "Train"),
            ]
        )
        XCTAssertTrue(segments.contains { $0.text == "おかげで" && $0.dictWord?.meaning == "Thanks to" })
        XCTAssertTrue(segments.contains { $0.text == "電車" && $0.dictWord?.reading == "densha" })

        let offlineCards = OfflineAITutorEngine.generateLesson(
            track: .jlpt, type: .flashcards, level: "JLPT N3", topic: "Travel", translationLang: .english
        )
        if case .flashcards(let cards) = offlineCards {
            XCTAssertEqual(cards.count, 3)
        } else {
            XCTFail("Expected generated flashcards")
        }

        let offlineReply = OfflineAITutorEngine.reply(
            track: .jlpt,
            question: "Compare おかげで vs せいで",
            translationLang: .vietnamese
        )
        XCTAssertTrue(offlineReply.contains("おかげで"))
        XCTAssertTrue(offlineReply.contains("せいで"))
    }

    // MARK: - Design System Palette Parity

    func testAllEightThemePalettesExist() {
        for track in TrackKey.allCases {
            let light = TrackPalette.palette(for: track, darkMode: false)
            let dark = TrackPalette.palette(for: track, darkMode: true)
            XCTAssertNotEqual(light.primaryHex, dark.primaryHex)
            XCTAssertNotEqual(light.backgroundHex, dark.backgroundHex)
        }
    }
}
