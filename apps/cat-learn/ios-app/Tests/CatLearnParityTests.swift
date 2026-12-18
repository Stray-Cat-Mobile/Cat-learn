// Port of src/utils/srsEngine.test.ts + Store / SQLiteDatabase / TracksData / AI / Theme parity tests
// Evidence: apps/Cat-learn/src/utils/srsEngine.test.ts, apps/Cat-learn/src/data/tracksData.ts, apps/Cat-learn/src/db/database.ts, apps/Cat-learn/src/context/AppContext.tsx

import XCTest
@testable import CatLearn

final class CatLearnParityTests: XCTestCase {
    // MARK: - Test Isolation Helpers

    private func makeTempDBEnvironment(prefix: String = "catlearn-test") -> (
        tempDir: URL,
        dbPath: String,
        suiteName: String,
        defaults: UserDefaults
    ) {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let dbPath = tempDir.appendingPathComponent("catlearn.db").path
        let suiteName = "catlearn.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (tempDir, dbPath, suiteName, defaults)
    }

    private func cleanupTempDBEnvironment(tempDir: URL, suiteName: String) {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        if let suiteDefaults = UserDefaults(suiteName: suiteName) {
            suiteDefaults.removePersistentDomain(forName: suiteName)
        }
        try? FileManager.default.removeItem(at: tempDir)
    }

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

    func testApplySRSReviewTransitionsAndISO8601Scheduling() {
        let nowIso = "2026-12-09T00:00:00.000Z"
        let baseDate = SRSEngine.parseISO8601(nowIso)!

        let promoted = SRSEngine.applySRSReview(
            srsStageNum: 5,
            score: 80,
            reviewsCount: 10,
            correctCount: 7,
            rating: .good,
            multiplier: .standard,
            nowIso: nowIso
        )
        XCTAssertEqual(promoted.srsStageNum, 6)
        XCTAssertEqual(promoted.status, .mastered)
        XCTAssertEqual(promoted.srsStage, "Master")
        XCTAssertEqual(promoted.score, 90)
        XCTAssertEqual(promoted.reviewsCount, 11)
        XCTAssertEqual(promoted.correctCount, 8)
        XCTAssertEqual(promoted.lastReviewedAt, nowIso)
        XCTAssertEqual(promoted.nextDueLabel, "2.5d")
        let promotedDue = SRSEngine.parseISO8601(promoted.dueAt)
        XCTAssertNotNil(promotedDue)
        XCTAssertEqual(
            promotedDue!.timeIntervalSince(baseDate),
            60.0 * 3600.0,
            accuracy: 1.0
        )

        let missed = SRSEngine.applySRSReview(
            srsStageNum: 4,
            score: 75,
            reviewsCount: 10,
            correctCount: 8,
            rating: .again,
            multiplier: .standard,
            nowIso: nowIso
        )
        XCTAssertEqual(missed.srsStageNum, 3)
        XCTAssertEqual(missed.status, .pending)
        XCTAssertEqual(missed.score, 60)
        XCTAssertEqual(missed.reviewsCount, 11)
        XCTAssertEqual(missed.correctCount, 8)
        XCTAssertEqual(missed.nextDueLabel, "10m")
        let missedDue = SRSEngine.parseISO8601(missed.dueAt)
        XCTAssertNotNil(missedDue)
        XCTAssertEqual(
            missedDue!.timeIntervalSince(baseDate),
            600.0,
            accuracy: 1.0
        )
    }

    func testSRSEngineCumulativeCorrectCountAndAccurateRetentionWithoutFloor() {
        let nowIso = "2026-12-09T00:00:00.000Z"
        var entry = SRSEngine.applySRSReview(
            srsStageNum: 1,
            score: 0,
            reviewsCount: 0,
            correctCount: 0,
            rating: .again,
            multiplier: .standard,
            nowIso: nowIso
        )
        XCTAssertEqual(entry.reviewsCount, 1)
        XCTAssertEqual(entry.correctCount, 0)

        entry = SRSEngine.applySRSReview(
            srsStageNum: entry.srsStageNum,
            score: entry.score,
            reviewsCount: entry.reviewsCount,
            correctCount: entry.correctCount,
            rating: .again,
            multiplier: .standard,
            nowIso: nowIso
        )
        entry = SRSEngine.applySRSReview(
            srsStageNum: entry.srsStageNum,
            score: entry.score,
            reviewsCount: entry.reviewsCount,
            correctCount: entry.correctCount,
            rating: .again,
            multiplier: .standard,
            nowIso: nowIso
        )
        entry = SRSEngine.applySRSReview(
            srsStageNum: entry.srsStageNum,
            score: entry.score,
            reviewsCount: entry.reviewsCount,
            correctCount: entry.correctCount,
            rating: .good,
            multiplier: .standard,
            nowIso: nowIso
        )
        XCTAssertEqual(entry.reviewsCount, 4)
        XCTAssertEqual(entry.correctCount, 1)

        let baseItem = TracksData.grammarPoints[0]
        let merged = SRSEngine.mergeGrammarWithProgress(baseItem, override: entry)
        // 1 / 4 = 25.0% — must NOT apply an artificial 50% floor
        XCTAssertEqual(merged.retention, "25.0%")
        XCTAssertEqual(merged.correctCount, 1)

        let zeroCorrectEntry = GrammarProgressEntry(
            srsStageNum: 1,
            srsStage: "SRS Stage 1",
            score: 25,
            status: .pending,
            reviewsCount: 5,
            correctCount: 1,
            lastReviewedAt: nowIso,
            dueAt: nowIso,
            nextDueLabel: "10m"
        )
        let merged20 = SRSEngine.mergeGrammarWithProgress(baseItem, override: zeroCorrectEntry)
        XCTAssertEqual(merged20.retention, "20.0%")

        let breakdown = SRSEngine.calculateRetentionBreakdown([merged, merged20])
        // (1 + 1) / (4 + 5) = 2 / 9 = 22.2%
        XCTAssertEqual(breakdown.retentionPct, 22.2, accuracy: 0.1)
        XCTAssertEqual(breakdown.totalReviews, 9)
    }

    func testSRSEngineIsItemDueAndVacationMode() {
        let now = SRSEngine.parseISO8601("2026-12-09T12:00:00.000Z")!

        XCTAssertTrue(SRSEngine.isItemDue(dueAt: nil, now: now, vacationMode: false))
        XCTAssertTrue(SRSEngine.isItemDue(dueAt: "", now: now, vacationMode: false))
        XCTAssertTrue(SRSEngine.isItemDue(dueAt: "not-a-date", now: now, vacationMode: false))
        XCTAssertTrue(SRSEngine.isItemDue(dueAt: "2026-12-09T11:59:59.000Z", now: now, vacationMode: false))
        XCTAssertTrue(SRSEngine.isItemDue(dueAt: "2026-12-09T12:00:00.000Z", now: now, vacationMode: false))
        XCTAssertFalse(SRSEngine.isItemDue(dueAt: "2026-12-09T12:00:01.000Z", now: now, vacationMode: false))

        // Vacation mode pauses all due items regardless of timestamp
        XCTAssertFalse(SRSEngine.isItemDue(dueAt: nil, now: now, vacationMode: true))
        XCTAssertFalse(SRSEngine.isItemDue(dueAt: "2026-12-09T11:59:59.000Z", now: now, vacationMode: true))

        let jlptItems = TracksData.grammarPoints.filter { $0.track == .jlpt }
        let futureOverride = GrammarProgressEntry(
            srsStageNum: 4,
            srsStage: "SRS Stage 4",
            score: 80,
            status: .pending,
            reviewsCount: 5,
            correctCount: 4,
            lastReviewedAt: "2026-12-09T12:00:00.000Z",
            dueAt: "2026-12-11T12:00:00.000Z",
            nextDueLabel: "2d"
        )
        let dueNormal = SRSEngine.getDueGrammarItems(
            jlptItems,
            progress: ["jlpt-zaru": futureOverride],
            now: now,
            vacationMode: false
        )
        XCTAssertFalse(dueNormal.contains { $0.id == "jlpt-zaru" })
        XCTAssertTrue(dueNormal.contains { $0.id == "jlpt-kakatte" })

        let dueVacation = SRSEngine.getDueGrammarItems(
            jlptItems,
            progress: ["jlpt-zaru": futureOverride],
            now: now,
            vacationMode: true
        )
        XCTAssertTrue(dueVacation.isEmpty)
    }

    func testApplyFlashcardSRSReview() {
        let nowIso = "2026-12-09T00:00:00.000Z"
        let baseDate = SRSEngine.parseISO8601(nowIso)!

        let first = SRSEngine.applyFlashcardSRSReview(
            srsStageNum: nil,
            reviewsCount: nil,
            correctCount: nil,
            rating: .good,
            multiplier: .standard,
            nowIso: nowIso
        )
        XCTAssertEqual(first.srsStageNum, 2)
        XCTAssertEqual(first.reviewsCount, 1)
        XCTAssertEqual(first.correctCount, 1)
        XCTAssertEqual(first.lastReviewedAt, nowIso)
        XCTAssertEqual(first.nextDueLabel, "2d")
        let firstDue = SRSEngine.parseISO8601(first.dueAt)
        XCTAssertNotNil(firstDue)
        XCTAssertEqual(firstDue!.timeIntervalSince(baseDate), 48.0 * 3600.0, accuracy: 1.0)

        let lapsed = SRSEngine.applyFlashcardSRSReview(
            srsStageNum: 4,
            reviewsCount: 3,
            correctCount: 2,
            rating: .again,
            multiplier: .standard,
            nowIso: nowIso
        )
        XCTAssertEqual(lapsed.srsStageNum, 3)
        XCTAssertEqual(lapsed.reviewsCount, 4)
        XCTAssertEqual(lapsed.correctCount, 2)
        XCTAssertEqual(lapsed.nextDueLabel, "10m")

        let easy = SRSEngine.applyFlashcardSRSReview(
            srsStageNum: 3,
            reviewsCount: 4,
            correctCount: 2,
            rating: .easy,
            multiplier: .rapid,
            nowIso: nowIso
        )
        XCTAssertEqual(easy.srsStageNum, 5)
        XCTAssertEqual(easy.reviewsCount, 5)
        XCTAssertEqual(easy.correctCount, 3)
    }

    func testRetentionBreakdown() {
        let mockItems = [
            GrammarPointItem(
                id: "1", track: .jlpt, title: "A", badge: "N3", level: "N3", pos: "Verb",
                srsStage: "Master", srsStageNum: 7, score: 100, status: .mastered,
                nuance: "", formality: "", usage: "", construction: "", examples: [],
                meaningShort: "", reviewsCount: 20, correctCount: 20, retention: "100.0%"
            ),
            GrammarPointItem(
                id: "2", track: .jlpt, title: "B", badge: "N3", level: "N3", pos: "Verb",
                srsStage: "SRS Stage 3", srsStageNum: 3, score: 60, status: .pending,
                nuance: "", formality: "", usage: "", construction: "", examples: [],
                meaningShort: "", reviewsCount: 10, correctCount: 6, retention: "60.0%"
            ),
        ]
        let stats = SRSEngine.calculateRetentionBreakdown(mockItems)
        XCTAssertEqual(stats.masteredCount, 1)
        XCTAssertEqual(stats.pendingCount, 1)
        XCTAssertEqual(stats.masteredPct, 50)
        XCTAssertEqual(stats.learningPct, 50)
        // (20 + 6) / (20 + 10) = 86.7%
        XCTAssertEqual(stats.retentionPct, 86.7, accuracy: 0.1)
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

    // MARK: - TracksData Completeness & Parity

    func testAllFourTracksDatasetCompletenessAndLiveMetricDefaults() {
        XCTAssertEqual(TracksData.grammarPoints.count, 74)
        XCTAssertEqual(TracksData.defaultSavedIds.count, 4)
        XCTAssertEqual(TracksData.initialNotifications.count, 4)
        XCTAssertEqual(TracksData.initialStudyHistory.count, 3)

        var totalFlashcards = 0
        var totalSRSPrompts = 0
        var totalNews = 0
        var totalChars = 0
        var totalVocab = 0
        var totalListening = 0

        let expectedGrammarCounts: [TrackKey: Int] = [.jlpt: 20, .toeic: 17, .hsk: 23, .topik: 14]
        let expectedCharCounts: [TrackKey: Int] = [.jlpt: 12, .toeic: 10, .hsk: 10, .topik: 9]
        let expectedVocabCounts: [TrackKey: Int] = [.jlpt: 8, .toeic: 7, .hsk: 9, .topik: 8]

        for track in TrackKey.allCases {
            let meta = TracksData.trackMeta[track]
            XCTAssertNotNil(meta)
            // Hardcoded demo counts were zeroed so views use live AppStore.trackStats
            XCTAssertEqual(meta?.pendingCount, 0)
            XCTAssertEqual(meta?.masteredCount, 0)
            XCTAssertEqual(meta?.deckLearnedSummary, "")
            XCTAssertEqual(meta?.statsPassed, "0")
            XCTAssertEqual(meta?.statsPending, "0")

            let trackGrammar = TracksData.grammarPoints.filter { $0.track == track }
            let trackFlashcards = TracksData.flashcardsByTrack[track] ?? []
            let trackSRS = TracksData.srsItemsByTrack[track] ?? []
            let trackNews = TracksData.newsByTrack[track] ?? []
            let trackChars = TracksData.kanjiVocabByTrack[track]?.chars ?? []
            let trackVocab = TracksData.kanjiVocabByTrack[track]?.vocab ?? []
            let trackListening = TracksData.listeningByTrack[track] ?? []

            XCTAssertEqual(trackGrammar.count, expectedGrammarCounts[track])
            XCTAssertEqual(trackFlashcards.count, expectedGrammarCounts[track])
            XCTAssertEqual(trackSRS.count, expectedGrammarCounts[track])
            XCTAssertFalse((TracksData.quizzesByTrack[track]?.daily ?? []).isEmpty)
            XCTAssertFalse((TracksData.quizzesByTrack[track]?.mini ?? []).isEmpty)
            XCTAssertEqual(trackNews.count, 4)
            XCTAssertEqual(trackChars.count, expectedCharCounts[track])
            XCTAssertEqual(trackVocab.count, expectedVocabCounts[track])
            XCTAssertEqual(trackListening.count, 4)

            totalFlashcards += trackFlashcards.count
            totalSRSPrompts += trackSRS.count
            totalNews += trackNews.count
            totalChars += trackChars.count
            totalVocab += trackVocab.count
            totalListening += trackListening.count
        }

        XCTAssertEqual(totalFlashcards, 74)
        XCTAssertEqual(totalSRSPrompts, 74)
        XCTAssertEqual(totalNews, 16)
        XCTAssertEqual(totalChars, 41)
        XCTAssertEqual(totalVocab, 32)
        XCTAssertEqual(totalListening, 16)
    }

    func testAllSeventyFourGrammarPointsHaveMatchingSRSPrompts() {
        let allGrammarIds = Set(TracksData.grammarPoints.map(\.id))
        XCTAssertEqual(allGrammarIds.count, 74)

        let expectedCounts: [TrackKey: Int] = [.jlpt: 20, .toeic: 17, .hsk: 23, .topik: 14]
        var coveredGrammarIds = Set<String>()
        for track in TrackKey.allCases {
            let trackGrammarIds = Set(TracksData.grammarPoints.filter { $0.track == track }.map(\.id))
            XCTAssertEqual(trackGrammarIds.count, expectedCounts[track])
            let promptItems = TracksData.srsItemsByTrack[track] ?? []
            XCTAssertEqual(promptItems.count, expectedCounts[track])
            let promptGrammarIds = Set(promptItems.map(\.grammarId))

            XCTAssertEqual(promptGrammarIds, trackGrammarIds, "Track \(track.rawValue) SRS prompts must cover every grammar point")
            for item in promptItems {
                XCTAssertFalse(item.blank.isEmpty)
                XCTAssertFalse(item.en.isEmpty)
                XCTAssertFalse(item.speech.isEmpty)
                coveredGrammarIds.insert(item.grammarId)
            }
        }
        XCTAssertEqual(coveredGrammarIds, allGrammarIds)
    }

    func testAllFourTracksHaveDistinctSectionQuizzes() {
        var allVerbsPrompts = Set<String>()
        var allParticlesPrompts = Set<String>()
        var allNuancePrompts = Set<String>()

        for track in TrackKey.allCases {
            guard let sq = TracksData.quizzesByTrack[track]?.sectionQuizzes else {
                XCTFail("Missing sectionQuizzes for \(track.rawValue)")
                continue
            }
            XCTAssertEqual(sq.verbs.count, 4)
            XCTAssertEqual(sq.particles.count, 4)
            XCTAssertEqual(sq.nuance.count, 4)

            let verbsPrompts = Set(sq.verbs.map(\.prompt))
            let particlesPrompts = Set(sq.particles.map(\.prompt))
            let nuancePrompts = Set(sq.nuance.map(\.prompt))

            XCTAssertEqual(verbsPrompts.count, 4)
            XCTAssertEqual(particlesPrompts.count, 4)
            XCTAssertEqual(nuancePrompts.count, 4)

            // Sections within the same track must be distinct
            XCTAssertTrue(verbsPrompts.isDisjoint(with: particlesPrompts))
            XCTAssertTrue(verbsPrompts.isDisjoint(with: nuancePrompts))
            XCTAssertTrue(particlesPrompts.isDisjoint(with: nuancePrompts))

            for q in sq.verbs + sq.particles + sq.nuance {
                XCTAssertFalse(q.options.isEmpty)
                XCTAssertTrue(q.answer >= 0 && q.answer < q.options.count)
            }

            // Prompts across tracks must be distinct
            XCTAssertTrue(allVerbsPrompts.isDisjoint(with: verbsPrompts))
            XCTAssertTrue(allParticlesPrompts.isDisjoint(with: particlesPrompts))
            XCTAssertTrue(allNuancePrompts.isDisjoint(with: nuancePrompts))

            allVerbsPrompts.formUnion(verbsPrompts)
            allParticlesPrompts.formUnion(particlesPrompts)
            allNuancePrompts.formUnion(nuancePrompts)
        }

        XCTAssertEqual(allVerbsPrompts.count, 16)
        XCTAssertEqual(allParticlesPrompts.count, 16)
        XCTAssertEqual(allNuancePrompts.count, 16)
    }

    // MARK: - SQLiteDatabase Persistence, Migration & Multi-Profile Isolation

    func testSQLiteDatabasePersistenceAcrossReopen() throws {
        let env = makeTempDBEnvironment(prefix: "sqlite-persist")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        do {
            let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
            _ = try db.updateProfile("default", learnerName: "Hana", activeTrack: .hsk, dailyGoalMinutes: 35)
            _ = try db.recordSRSReview(profileId: "default", grammarId: "hsk-budan", rating: .good)
            _ = try db.markNewsRead(profileId: "default", articleId: "news-hsk-1", track: .hsk)
            _ = try db.recordQuizAttempt(profileId: "default", track: .hsk, quizKey: "daily", title: "HSK Daily", score: 2, total: 2, durationSec: 45)
            _ = try db.recordWritingPractice(profileId: "default", track: .hsk, charKey: "hsk:把", strokeCount: 7, label: "把")
            _ = try db.recordListeningProgress(profileId: "default", track: .hsk, episodeId: "listen-hsk-1", comprehensionPassed: true, selectedAnswer: 0, shadowScore: 91, title: "Train")
            try db.replaceChatMessages(profileId: "default", defaultTrack: .hsk, messages: [
                ChatMessage(id: "msg-1", sender: "You", text: "Explain 把", isUser: true, track: .hsk)
            ])
        }

        let reopened = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let snap = try reopened.getBootstrap(profileId: "default")
        XCTAssertEqual(snap.profile.learnerName, "Hana")
        XCTAssertEqual(snap.profile.activeTrack, .hsk)
        XCTAssertEqual(snap.profile.dailyGoalMinutes, 35)
        XCTAssertEqual(snap.grammarProgress["hsk-budan"]?.srsStageNum, 2)
        XCTAssertTrue(snap.readNewsIds.contains("news-hsk-1"))
        XCTAssertEqual(snap.quizBestScores["hsk:daily"]?.bestPct, 100)
        XCTAssertEqual(snap.practicedCharDetails.first?.charKey, "hsk:把")
        XCTAssertEqual(snap.practicedCharDetails.first?.strokeCount, 7)
        XCTAssertEqual(snap.listeningProgress.first?.bestShadowScore, 91)
        XCTAssertEqual(snap.chatMessages.count, 1)
        XCTAssertEqual(snap.chatMessages.first?.text, "Explain 把")
    }

    func testSQLiteDatabaseUserDefaultsMigrationIsOneTime() throws {
        let env = makeTempDBEnvironment(prefix: "sqlite-migrate")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        env.defaults.set("Mika", forKey: AppStore.StorageKey.learnerName)
        env.defaults.set(TrackKey.topik.rawValue, forKey: AppStore.StorageKey.activeTrack)
        env.defaults.set(true, forKey: AppStore.StorageKey.darkMode)
        env.defaults.set(550, forKey: AppStore.StorageKey.xpEarned)
        env.defaults.set(12, forKey: AppStore.StorageKey.reviewsToday)
        env.defaults.set(9, forKey: AppStore.StorageKey.streakDays)
        env.defaults.set(false, forKey: AppStore.StorageKey.isFreshStart)

        let legacyProgress: [String: GrammarProgressEntry] = [
            "topik-barame": GrammarProgressEntry(
                srsStageNum: 5,
                srsStage: "SRS Stage 5",
                score: 84,
                status: .pending,
                reviewsCount: 10,
                correctCount: 8,
                lastReviewedAt: "2026-12-08T10:00:00.000Z",
                dueAt: "2026-12-10T10:00:00.000Z",
                nextDueLabel: "2d"
            )
        ]
        env.defaults.set(try JSONEncoder().encode(legacyProgress), forKey: AppStore.StorageKey.grammarProgress)
        env.defaults.set(try JSONEncoder().encode(["topik-barame"]), forKey: AppStore.StorageKey.savedGrammarIds)
        env.defaults.set(try JSONEncoder().encode(["topik:가"]), forKey: AppStore.StorageKey.practicedChars)

        do {
            let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
            let snap = try db.getBootstrap(profileId: "default")
            XCTAssertEqual(snap.profile.learnerName, "Mika")
            XCTAssertEqual(snap.profile.activeTrack, .topik)
            XCTAssertTrue(snap.profile.darkMode)
            XCTAssertEqual(snap.profile.xpEarned, 550)
            XCTAssertEqual(snap.profile.reviewsCompletedToday, 12)
            XCTAssertEqual(snap.profile.streakDays, 9)
            XCTAssertEqual(snap.grammarProgress["topik-barame"]?.correctCount, 8)
            XCTAssertEqual(snap.savedGrammarIds, ["topik-barame"])
            XCTAssertEqual(snap.practicedChars, ["topik:가"])

            // Mutate SQLite directly and change UserDefaults; reopening must not re-migrate
            _ = try db.updateProfile("default", learnerName: "MikaUpdated")
        }

        env.defaults.set("OldNameShouldBeIgnored", forKey: AppStore.StorageKey.learnerName)
        let reopened = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let snap2 = try reopened.getBootstrap(profileId: "default")
        XCTAssertEqual(snap2.profile.learnerName, "MikaUpdated")
    }

    func testMultiProfileIsolationAndSwitching() throws {
        let env = makeTempDBEnvironment(prefix: "sqlite-profiles")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)

        XCTAssertEqual(store.activeProfileId, "default")
        let initialDefaultXP = store.xpEarned
        let initialDefaultSavedCount = store.savedGrammarIds.count

        let created = store.createProfile(
            learnerName: "Alice",
            activeTrack: .toeic,
            dailyGoalMinutes: 30,
            translationLang: .vietnamese,
            freshStart: true
        )
        XCTAssertNotNil(created)
        XCTAssertEqual(store.profiles.count, 2)
        XCTAssertEqual(store.activeProfileId, created?.id)
        XCTAssertEqual(store.learnerName, "Alice")
        XCTAssertEqual(store.activeTrack, .toeic)
        XCTAssertEqual(store.xpEarned, 0)
        XCTAssertTrue(store.isFreshStart)

        // Mutate Alice's profile
        store.addCustomFlashcard(
            track: .toeic,
            lang: "en-US",
            stage: "TOEIC 750",
            pattern: "Allocate",
            pos: "Verb",
            meaning: "Distribute",
            nuance: "Budget",
            jp: "Allocate funds",
            en: "Distribute resources"
        )
        _ = store.markNewsRead("news-toeic-1", track: .toeic, title: "Q4 Earnings")
        _ = store.recordSRSReview(grammarId: "toeic-inspite", rating: .good)
        XCTAssertEqual(store.customFlashcards.count, 1)
        XCTAssertEqual(store.readNewsIds, ["news-toeic-1"])
        XCTAssertEqual(store.xpEarned, 30)

        // Switch back to default profile — must be completely isolated from Alice's edits
        store.switchProfile("default")
        XCTAssertEqual(store.activeProfileId, "default")
        XCTAssertEqual(store.learnerName, "Kenji")
        XCTAssertEqual(store.activeTrack, .jlpt)
        XCTAssertEqual(store.xpEarned, initialDefaultXP)
        XCTAssertEqual(store.savedGrammarIds.count, initialDefaultSavedCount)
        XCTAssertTrue(store.customFlashcards.isEmpty)
        XCTAssertTrue(store.readNewsIds.isEmpty)
        XCTAssertNil(store.grammarProgress["toeic-inspite"])

        // Switch back to Alice and reopen DB to confirm isolation persisted
        store.switchProfile(created!.id)
        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reloaded = AppStore(defaults: env.defaults, database: db2)
        XCTAssertEqual(reloaded.activeProfileId, created!.id)
        XCTAssertEqual(reloaded.learnerName, "Alice")
        XCTAssertEqual(reloaded.customFlashcards.count, 1)
        XCTAssertEqual(reloaded.readNewsIds, ["news-toeic-1"])
    }

    // MARK: - AppStore Core Flows & Persistence Parity

    func testAppStoreNavigationAndMutationsPersistAndReset() throws {
        let env = makeTempDBEnvironment(prefix: "store-reset")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)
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
        XCTAssertEqual(updated?.srsStageNum, 2)
        XCTAssertTrue(try XCTUnwrap(store.exportProgressJSON()).contains("\"learnerName\""))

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
        XCTAssertTrue(store.readNewsIds.isEmpty)
        XCTAssertTrue(store.quizAttempts.isEmpty)
        XCTAssertTrue(store.quizBestScores.isEmpty)
        XCTAssertTrue(store.practicedChars.isEmpty)
        XCTAssertTrue(store.listeningProgress.isEmpty)
        XCTAssertEqual(store.weeklyCheckins, Array(repeating: false, count: 7))
        XCTAssertEqual(store.activeTrack, .jlpt)
        XCTAssertTrue(store.grammarPoints.allSatisfy { $0.srsStageNum == 1 && $0.score == 0 && $0.status == .pending })

        // API keys remain intact across study progress reset
        XCTAssertEqual(store.geminiAPIKey, "AIza-test-key")
        XCTAssertEqual(store.elevenLabsAPIKey, "sk-test-11labs")

        // Persists across SQLite re-open & AppStore re-instantiation
        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reloaded = AppStore(defaults: env.defaults, database: db2)
        XCTAssertTrue(reloaded.isFreshStart)
        XCTAssertEqual(reloaded.xpEarned, 0)
        XCTAssertEqual(reloaded.reviewsCompletedToday, 0)
        XCTAssertEqual(reloaded.streakDays, 0)
        XCTAssertTrue(reloaded.studyHistory.isEmpty)
        XCTAssertTrue(reloaded.savedGrammarIds.isEmpty)
        XCTAssertTrue(reloaded.notifications.isEmpty)
        XCTAssertTrue(reloaded.grammarPoints.allSatisfy { $0.srsStageNum == 1 && $0.score == 0 })
    }

    func testResetAllProgressZeroesAllCountersAndPersistsAcrossReopen() throws {
        let env = makeTempDBEnvironment(prefix: "store-reset-zero")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)

        // Seed realistic study state before resetting
        _ = store.recordSRSReview(grammarId: "jlpt-wake", rating: .good)
        _ = store.markNewsRead("news-jlpt-1", track: .jlpt, title: "Railways")
        _ = store.recordQuizAttempt(track: .jlpt, quizKey: "daily", title: "Daily", score: 3, total: 3, durationSec: 30)
        store.markCharPracticed("jlpt:鉄", strokeCount: 13, track: .jlpt, label: "鉄")

        store.resetAllProgress()

        XCTAssertTrue(store.isFreshStart)
        XCTAssertTrue(store.dueGrammarPoints.isEmpty)
        XCTAssertTrue(store.dueGrammarIds.isEmpty)
        XCTAssertEqual(store.currentTrackLevel, "JLPT N5")
        XCTAssertEqual(store.trackStats.totalCount, 3)
        XCTAssertEqual(store.trackStats.dueCount, 0)
        XCTAssertEqual(store.trackStats.pendingCount, 0)
        XCTAssertEqual(store.trackStats.masteredCount, 0)
        XCTAssertEqual(store.trackStats.learningCount, 0)
        XCTAssertEqual(store.trackStats.newCount, 0)
        XCTAssertEqual(store.trackStats.retentionPct, 0.0, accuracy: 0.001)
        XCTAssertEqual(store.trackStats.totalReviews, 0)
        XCTAssertEqual(store.xpEarned, 0)
        XCTAssertEqual(store.streakDays, 0)
        XCTAssertEqual(store.reviewsCompletedToday, 0)
        XCTAssertTrue(store.weeklyCheckins.allSatisfy { !$0 })
        XCTAssertEqual(store.weeklyCheckins.count, 7)
        XCTAssertTrue(store.studyHistory.isEmpty)
        XCTAssertTrue(store.notifications.isEmpty)

        // Recreate AppStore on the same SQLite DB path and verify zeroed state persists
        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reopened = AppStore(defaults: env.defaults, database: db2)

        XCTAssertTrue(reopened.isFreshStart)
        XCTAssertTrue(reopened.dueGrammarPoints.isEmpty)
        XCTAssertTrue(reopened.dueGrammarIds.isEmpty)
        XCTAssertEqual(reopened.currentTrackLevel, "JLPT N5")
        XCTAssertEqual(reopened.trackStats.dueCount, 0)
        XCTAssertEqual(reopened.trackStats.pendingCount, 0)
        XCTAssertEqual(reopened.trackStats.masteredCount, 0)
        XCTAssertEqual(reopened.trackStats.learningCount, 0)
        XCTAssertEqual(reopened.trackStats.newCount, 0)
        XCTAssertEqual(reopened.trackStats.retentionPct, 0.0, accuracy: 0.001)
        XCTAssertEqual(reopened.trackStats.totalReviews, 0)
        XCTAssertEqual(reopened.xpEarned, 0)
        XCTAssertEqual(reopened.streakDays, 0)
        XCTAssertEqual(reopened.reviewsCompletedToday, 0)
        XCTAssertTrue(reopened.weeklyCheckins.allSatisfy { !$0 })
        XCTAssertTrue(reopened.studyHistory.isEmpty)
        XCTAssertTrue(reopened.notifications.isEmpty)

        // Reviewing 1 unlocked N5 item after reset increments only tracked progress cleanly from 0
        let firstReview = reopened.recordSRSReview(grammarId: "jlpt-n5-wa", rating: .good)
        XCTAssertNotNil(firstReview)
        XCTAssertEqual(reopened.grammarProgress.count, 1)
        XCTAssertEqual(firstReview?.srsStageNum, 2)
        XCTAssertEqual(firstReview?.reviewsCount, 1)
        XCTAssertEqual(firstReview?.correctCount, 1)
        XCTAssertEqual(reopened.trackStats.pendingCount, 1)
        XCTAssertEqual(reopened.trackStats.learningCount, 1)
        XCTAssertEqual(reopened.trackStats.masteredCount, 0)
        XCTAssertEqual(reopened.trackStats.newCount, 0)
        XCTAssertEqual(reopened.trackStats.totalReviews, 1)
        XCTAssertEqual(reopened.trackStats.retentionPct, 100.0, accuracy: 0.1)
        XCTAssertEqual(reopened.xpEarned, 15)
        XCTAssertEqual(reopened.reviewsCompletedToday, 1)
        XCTAssertEqual(reopened.streakDays, 1)
        XCTAssertEqual(reopened.studyHistory.count, 1)
        XCTAssertEqual(reopened.stats(for: .toeic).totalReviews, 0)
        XCTAssertEqual(reopened.stats(for: .hsk).totalReviews, 0)
        XCTAssertEqual(reopened.stats(for: .topik).totalReviews, 0)
    }

    func testLoadLocalSampleDataPopulatesSQLiteAndPersists() throws {
        let env = makeTempDBEnvironment(prefix: "store-sample-data")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)
        store.resetAllProgress()
        XCTAssertTrue(store.isFreshStart)

        let didLoad = store.loadLocalSampleData()
        XCTAssertTrue(didLoad)
        XCTAssertFalse(store.isFreshStart)
        XCTAssertEqual(store.currentTrackLevel, "JLPT N3")
        XCTAssertGreaterThan(store.xpEarned, 0)
        XCTAssertGreaterThan(store.streakDays, 0)
        XCTAssertGreaterThan(store.reviewsCompletedToday, 0)
        XCTAssertEqual(store.grammarProgress.count, 74)
        XCTAssertFalse(store.dueGrammarPoints.isEmpty)
        XCTAssertEqual(store.trackStats.totalCount, 14)
        XCTAssertEqual(store.trackStats.dueCount, 3)
        XCTAssertEqual(store.trackStats.masteredCount, 2)
        XCTAssertEqual(store.trackStats.learningCount, 12)
        XCTAssertFalse(store.customFlashcards.isEmpty)
        XCTAssertFalse(store.quizAttempts.isEmpty)
        XCTAssertFalse(store.practicedChars.isEmpty)
        XCTAssertFalse(store.listeningProgress.isEmpty)
        XCTAssertFalse(store.studyHistory.isEmpty)
        XCTAssertFalse(store.notifications.isEmpty)

        // Persists across SQLite reopen & AppStore re-instantiation
        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reopened = AppStore(defaults: env.defaults, database: db2)

        XCTAssertFalse(reopened.isFreshStart)
        XCTAssertEqual(reopened.currentTrackLevel, "JLPT N3")
        XCTAssertEqual(reopened.xpEarned, store.xpEarned)
        XCTAssertEqual(reopened.streakDays, store.streakDays)
        XCTAssertEqual(reopened.reviewsCompletedToday, store.reviewsCompletedToday)
        XCTAssertEqual(reopened.grammarProgress.count, 74)
        XCTAssertEqual(reopened.dueGrammarPoints.count, 3)
        XCTAssertEqual(reopened.trackStats.masteredCount, 2)
        XCTAssertEqual(reopened.trackStats.learningCount, 12)
        XCTAssertEqual(reopened.customFlashcards.count, 4)
        XCTAssertEqual(reopened.quizAttempts.count, 4)
        XCTAssertEqual(reopened.practicedChars.count, 8)
        XCTAssertEqual(reopened.listeningProgress.count, 4)
        XCTAssertEqual(reopened.studyHistory.count, 8)
        XCTAssertEqual(reopened.notifications.count, 4)
    }

    func testAppStoreSRSNewsWritingQuizzesListeningAndFlashcards() throws {
        let env = makeTempDBEnvironment(prefix: "store-flows")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)
        store.setLevel("JLPT N3", for: .jlpt)
        let startXP = store.xpEarned
        let startReviews = store.reviewsCompletedToday

        // 1. recordSRSReview updates progress, due list, stats, XP, and reviews count
        let srsResult = store.recordSRSReview(grammarId: "jlpt-zaru", rating: .good)
        XCTAssertEqual(srsResult?.srsStageNum, 2)
        XCTAssertEqual(store.xpEarned, startXP + 15)
        XCTAssertEqual(store.reviewsCompletedToday, startReviews + 1)
        XCTAssertFalse(store.dueGrammarPoints(for: .jlpt).contains { $0.id == "jlpt-zaru" })
        XCTAssertGreaterThan(store.stats(for: .jlpt).totalReviews, 0)

        // 2. markNewsRead idempotency (+15 XP only once)
        let xpBeforeNews = store.xpEarned
        let firstRead = store.markNewsRead("news-jlpt-1", track: .jlpt, title: "Railways")
        XCTAssertFalse(firstRead.alreadyRead)
        XCTAssertEqual(firstRead.xpDelta, 15)
        XCTAssertEqual(store.xpEarned, xpBeforeNews + 15)
        XCTAssertEqual(store.readNewsIds, ["news-jlpt-1"])

        let secondRead = store.markNewsRead("news-jlpt-1", track: .jlpt, title: "Railways")
        XCTAssertTrue(secondRead.alreadyRead)
        XCTAssertEqual(secondRead.xpDelta, 0)
        XCTAssertEqual(store.xpEarned, xpBeforeNews + 15)
        XCTAssertEqual(store.readNewsIds.count, 1)

        // 3. markCharPracticed zero-stroke guard
        let xpBeforeWriting = store.xpEarned
        store.markCharPracticed("jlpt:漢", strokeCount: 0, track: .jlpt, label: "漢")
        XCTAssertFalse(store.practicedChars.contains("jlpt:漢"))
        XCTAssertEqual(store.xpEarned, xpBeforeWriting)

        store.markCharPracticed("jlpt:漢", strokeCount: -3, track: .jlpt, label: "漢")
        XCTAssertFalse(store.practicedChars.contains("jlpt:漢"))
        XCTAssertEqual(store.xpEarned, xpBeforeWriting)

        store.markCharPracticed("jlpt:漢", strokeCount: 6, track: .jlpt, label: "漢")
        XCTAssertTrue(store.practicedChars.contains("jlpt:漢"))
        XCTAssertEqual(store.practicedCharDetails.first(where: { $0.charKey == "jlpt:漢" })?.strokeCount, 6)
        XCTAssertEqual(store.xpEarned, xpBeforeWriting + 15)

        // Re-practicing with more strokes updates strokeCount without duplicate XP
        store.markCharPracticed("jlpt:漢", strokeCount: 10, track: .jlpt, label: "漢")
        XCTAssertEqual(store.practicedCharDetails.first(where: { $0.charKey == "jlpt:漢" })?.strokeCount, 10)
        XCTAssertEqual(store.xpEarned, xpBeforeWriting + 15)

        // 4. recordQuizAttempt & quizBestScores
        let attempt1 = store.recordQuizAttempt(track: .jlpt, quizKey: "daily", title: "Daily Test", score: 2, total: 3, durationSec: 40)
        XCTAssertEqual(attempt1?.pct, 67)
        XCTAssertEqual(store.quizBestScores["jlpt:daily"]?.bestPct, 67)
        XCTAssertEqual(store.quizBestScores["jlpt:daily"]?.attempts, 1)

        _ = store.recordQuizAttempt(track: .jlpt, quizKey: "daily", title: "Daily Test", score: 3, total: 3, durationSec: 35)
        XCTAssertEqual(store.quizBestScores["jlpt:daily"]?.bestPct, 100)
        XCTAssertEqual(store.quizBestScores["jlpt:daily"]?.bestScore, 3)
        XCTAssertEqual(store.quizBestScores["jlpt:daily"]?.attempts, 2)

        // Subsequent lower score preserves bestPct while incrementing attempts
        _ = store.recordQuizAttempt(track: .jlpt, quizKey: "daily", title: "Daily Test", score: 1, total: 3, durationSec: 30)
        XCTAssertEqual(store.quizBestScores["jlpt:daily"]?.bestPct, 100)
        XCTAssertEqual(store.quizBestScores["jlpt:daily"]?.attempts, 3)
        XCTAssertEqual(store.quizAttempts.count, 3)

        // 5. recordListeningProgress
        let listen1 = store.recordListeningProgress(
            track: .jlpt,
            episodeId: "ep-1",
            comprehensionPassed: true,
            selectedAnswer: 1,
            shadowScore: nil,
            title: "Station"
        )
        XCTAssertEqual(listen1?.xpDelta, 20)
        XCTAssertEqual(listen1?.progress.comprehensionPassed, true)
        XCTAssertEqual(listen1?.progress.attemptsCount, 1)

        let listen2 = store.recordListeningProgress(
            track: .jlpt,
            episodeId: "ep-1",
            comprehensionPassed: true,
            selectedAnswer: 1,
            shadowScore: 88,
            title: "Station"
        )
        XCTAssertEqual(listen2?.xpDelta, 15)
        XCTAssertEqual(listen2?.progress.bestShadowScore, 88)
        XCTAssertEqual(listen2?.progress.attemptsCount, 2)

        let listen3 = store.recordListeningProgress(
            track: .jlpt,
            episodeId: "ep-1",
            comprehensionPassed: true,
            selectedAnswer: 1,
            shadowScore: 65,
            title: "Station"
        )
        XCTAssertEqual(listen3?.xpDelta, 0)
        XCTAssertEqual(listen3?.progress.bestShadowScore, 88)
        XCTAssertEqual(listen3?.progress.attemptsCount, 3)

        // 6. updateCustomFlashcard & reviewCustomFlashcard
        store.addCustomFlashcard(
            track: .jlpt,
            lang: "ja-JP",
            stage: "N3",
            pattern: "〜ばかりに",
            pos: "Phrase",
            meaning: "Just because",
            nuance: "Negative result",
            jp: "雨ばかりに",
            en: "Just because of rain"
        )
        let cardId = try XCTUnwrap(store.customFlashcards.first?.id)
        let editedCard = store.updateCustomFlashcard(
            id: cardId,
            track: .toeic,
            stage: "TOEIC 750",
            pattern: "Contingent on",
            meaning: "Dependent on"
        )
        XCTAssertEqual(editedCard?.track, .toeic)
        XCTAssertEqual(editedCard?.lang, "en-US")
        XCTAssertEqual(editedCard?.pattern, "Contingent on")
        XCTAssertEqual(editedCard?.meaning, "Dependent on")

        let reviewedCard = store.reviewCustomFlashcard(id: cardId, rating: .good)
        XCTAssertEqual(reviewedCard?.srsStageNum, 2)
        XCTAssertEqual(reviewedCard?.reviewsCount, 1)
        XCTAssertEqual(reviewedCard?.correctCount, 1)
        XCTAssertNotNil(reviewedCard?.dueAt)

        // 7. deleteCustomNews & deleteCustomQuiz
        let customArticle = NewsArticle(
            id: "custom-news-1",
            track: .jlpt,
            lang: "ja-JP",
            badge: "AI Read",
            date: "Today",
            readTime: "1 min",
            titleSegments: [NewsSegment(text: "テスト")],
            paragraphs: [[NewsSegment(text: "例文")]],
            translation: "Sample",
            speech: "例文",
            grammarIds: [],
            isCustom: true
        )
        store.addCustomNews(customArticle)
        XCTAssertEqual(store.customNews.count, 1)
        store.deleteCustomNews("custom-news-1")
        XCTAssertTrue(store.customNews.isEmpty)

        store.addCustomQuiz(
            track: .jlpt,
            questions: [
                QuizQuestion(cat: "Custom", prompt: "Q1", en: "E1", options: ["A", "B"], answer: 0)
            ],
            title: "Custom Set 1"
        )
        XCTAssertEqual(store.customQuizSets.count, 1)
        XCTAssertEqual(store.customQuizzes[.jlpt]?.count, 1)
        let quizSetId = try XCTUnwrap(store.customQuizSets.first?.id)
        store.deleteCustomQuiz(quizSetId)
        XCTAssertTrue(store.customQuizSets.isEmpty)
        XCTAssertTrue((store.customQuizzes[.jlpt] ?? []).isEmpty)

        // 8. clearChatMessages (track-scoped and full clear)
        store.chatMessages = [
            ChatMessage(id: "c-jlpt", sender: "You", text: "JLPT question", isUser: true, track: .jlpt),
            ChatMessage(id: "c-toeic", sender: "You", text: "TOEIC question", isUser: true, track: .toeic),
        ]
        store.clearChatMessages(track: .jlpt)
        XCTAssertEqual(store.chatMessages.count, 1)
        XCTAssertEqual(store.chatMessages.first?.id, "c-toeic")

        store.clearChatMessages(track: nil)
        XCTAssertEqual(store.chatMessages.count, 1)
        XCTAssertEqual(store.chatMessages.first?.id, "welcome")
    }

    func testExportAndImportProgressJSONRoundTrip() throws {
        let env1 = makeTempDBEnvironment(prefix: "store-export")
        let env2 = makeTempDBEnvironment(prefix: "store-import")
        defer {
            cleanupTempDBEnvironment(tempDir: env1.tempDir, suiteName: env1.suiteName)
            cleanupTempDBEnvironment(tempDir: env2.tempDir, suiteName: env2.suiteName)
        }

        let db1 = try SQLiteDatabase(path: env1.dbPath, migrationDefaults: env1.defaults)
        let source = AppStore(defaults: env1.defaults, database: db1)

        source.setLearnerName("Sora")
        source.setActiveTrack(.topik)
        source.setLevel("TOPIK II (5-6)", for: .topik)
        source.setDarkMode(true)
        source.setDailyGoalMinutes(40)
        _ = source.recordSRSReview(grammarId: "topik-barame", rating: .easy)
        _ = source.toggleSavedGrammar("topik-ppunman")
        source.addCustomFlashcard(
            track: .topik,
            lang: "ko-KR",
            stage: "TOPIK II",
            pattern: "-기 마련이다",
            pos: "Ending",
            meaning: "Bound to",
            nuance: "Natural tendency",
            jp: "노력하면 성공하기 마련이다.",
            en: "If you work hard, you are bound to succeed."
        )
        _ = source.markNewsRead("news-topik-1", track: .topik, title: "Seoul Transit")
        _ = source.recordQuizAttempt(track: .topik, quizKey: "verbs", title: "Verb Endings", score: 3, total: 3, durationSec: 50)
        _ = source.recordListeningProgress(track: .topik, episodeId: "topik-ep-1", comprehensionPassed: true, selectedAnswer: 0, shadowScore: 93, title: "Weather")
        source.markCharPracticed("topik:한", strokeCount: 4, track: .topik, label: "한")
        source.addCustomQuiz(
            track: .topik,
            questions: [QuizQuestion(cat: "TOPIK", prompt: "P", en: "E", options: ["1", "2"], answer: 1)],
            title: "TOPIK Custom"
        )
        source.chatMessages = [
            ChatMessage(id: "chat-1", sender: "You", text: "Explain -는 바람에", isUser: true, track: .topik)
        ]

        let exportedJSON = try XCTUnwrap(source.exportProgressJSON())
        XCTAssertTrue(exportedJSON.contains("\"Sora\""))
        XCTAssertTrue(exportedJSON.contains("TOPIK II (5-6)"))

        let db2 = try SQLiteDatabase(path: env2.dbPath, migrationDefaults: env2.defaults)
        let dest = AppStore(defaults: env2.defaults, database: db2)

        // Invalid inputs fail cleanly
        XCTAssertFalse(dest.importProgressJSON("").ok)
        XCTAssertFalse(dest.importProgressJSON("{not-valid-json").ok)

        let res = dest.importProgressJSON(exportedJSON)
        XCTAssertTrue(res.ok, res.error ?? "Expected import to succeed")
        XCTAssertNil(res.error)

        XCTAssertEqual(dest.learnerName, "Sora")
        XCTAssertEqual(dest.activeTrack, .topik)
        XCTAssertEqual(dest.currentLevel(for: .topik), "TOPIK II (5-6)")
        XCTAssertTrue(dest.darkMode)
        XCTAssertEqual(dest.dailyGoalMinutes, 40)
        XCTAssertEqual(dest.xpEarned, source.xpEarned)
        XCTAssertEqual(dest.grammarProgress["topik-barame"]?.srsStageNum, 3)
        XCTAssertTrue(dest.savedGrammarIds.contains("topik-ppunman"))
        XCTAssertEqual(dest.customFlashcards.count, 1)
        XCTAssertEqual(dest.customFlashcards.first?.pattern, "-기 마련이다")
        XCTAssertEqual(dest.readNewsIds, ["news-topik-1"])
        XCTAssertEqual(dest.quizBestScores["topik:verbs"]?.bestPct, 100)
        XCTAssertEqual(dest.listeningProgress.first?.bestShadowScore, 93)
        XCTAssertEqual(dest.practicedCharDetails.first?.strokeCount, 4)
        XCTAssertEqual(dest.customQuizSets.first?.title, "TOPIK Custom")
        XCTAssertEqual(dest.chatMessages.first?.text, "Explain -는 바람에")
    }

    func testGeminiAndElevenLabsAPIConfigPersistence() throws {
        let env = makeTempDBEnvironment(prefix: "store-api")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db1 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db1)
        store.geminiAPIKey = "AIzaTest123"
        store.geminiModel = "gemini-2.5-pro"
        store.elevenLabsAPIKey = "sk_11labs_456"
        store.elevenLabsVoiceId = "voice_abc"
        store.elevenLabsModel = "eleven_turbo_v2_5"

        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reloaded = AppStore(defaults: env.defaults, database: db2)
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

    // MARK: - MongoDB Backend Contract & Curriculum Sync Parity

    func testProgressBackupPayloadMatchesServerContract() throws {
        let serverJSON = """
        {
          "version": 2,
          "exportedAt": "2026-12-12T10:00:00.000Z",
          "updatedAt": "2026-12-12T10:05:00.000Z",
          "learnerName": "Kenji",
          "activeTrack": "jlpt",
          "currentLevelByTrack": {
            "jlpt": "JLPT N4",
            "toeic": "TOEIC 600",
            "hsk": "HSK 2",
            "topik": "TOPIK II (3-4)"
          },
          "xpEarned": 120,
          "reviewsCompletedToday": 4,
          "srsMultiplier": "1.25x",
          "dailyGoalMinutes": 30,
          "savedGrammarIds": ["jlpt-wake"],
          "grammarProgress": {
            "jlpt-wake": {
              "srsStageNum": 5,
              "srsStage": "SRS Stage 5",
              "score": 85,
              "status": "pending",
              "reviewsCount": 3,
              "correctCount": 3,
              "lastReviewedAt": "2026-12-12T09:50:00.000Z",
              "nextDueLabel": "2.5d"
            }
          },
          "customFlashcards": [],
          "customNews": [],
          "customQuizzes": {
            "jlpt": [
              {
                "cat": "Custom",
                "prompt": "Q1",
                "en": "Meaning",
                "options": ["A", "B"],
                "answer": 0
              }
            ]
          },
          "customQuizSets": [],
          "readNewsIds": ["news-jlpt-1"],
          "quizAttempts": [],
          "listeningProgress": [],
          "practicedChars": [],
          "practicedCharDetails": [],
          "studyHistory": [
            {
              "id": "hist-1",
              "grammarId": "jlpt-wake",
              "track": "jlpt",
              "title": "Reviewed ～わけにはいかない",
              "subtitle": "Good · +15 XP",
              "dateLabel": "Today",
              "xp": 15,
              "kind": "srs"
            }
          ],
          "dailyCheckins": [],
          "weeklyCheckins": [true, false, false, false, false, false, false],
          "notifications": [
            {
              "id": "notif-web-1",
              "section": "today",
              "icon": "local_fire_department",
              "iconBgClass": "bg-secondary",
              "title": "Streak",
              "body": "Keep going",
              "time": "Just now",
              "unread": true
            }
          ],
          "chatMessages": [],
          "streakDays": 3,
          "isFreshStart": false,
          "darkMode": true,
          "voicePreset": "kenji",
          "vacationMode": false,
          "hapticsEnabled": true,
          "translationLang": "Vietnamese",
          "furiganaOn": true
        }
        """

        let decoded = try JSONDecoder().decode(
            ProgressBackupPayload.self,
            from: XCTUnwrap(serverJSON.data(using: .utf8))
        )
        XCTAssertEqual(decoded.version, 2)
        XCTAssertEqual(decoded.updatedAt, "2026-12-12T10:05:00.000Z")
        XCTAssertEqual(decoded.currentLevelByTrack?[.jlpt], "JLPT N4")
        XCTAssertEqual(decoded.currentLevelByTrack?[.topik], "TOPIK II (3-4)")
        XCTAssertEqual(decoded.srsMultiplier, .fast)
        XCTAssertEqual(decoded.translationLang, .vietnamese)
        XCTAssertEqual(decoded.customQuizzes[.jlpt]?.count, 1)
        XCTAssertEqual(decoded.notifications.first?.sfSymbol, "flame.fill")
        XCTAssertEqual(decoded.notifications.first?.iconStyle, .secondary)

        // Ensure customQuizzes encodes as a JSON dictionary object {"jlpt": [...]}, not a Swift Array
        let reencoded = try JSONEncoder().encode(decoded)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: reencoded) as? [String: Any])
        XCTAssertTrue(obj["customQuizzes"] is [String: Any], "customQuizzes must serialize as JSON object for server.ts")
        XCTAssertEqual(obj["updatedAt"] as? String, "2026-12-12T10:05:00.000Z")
        XCTAssertNotNil(obj["currentLevelByTrack"])
    }

    func testCurriculumBundleDecodingAndAppStoreMergeCache() throws {
        let curriculumJSON = """
        {
          "id": "default",
          "version": 1,
          "updatedAt": "2026-12-12T11:00:00.000Z",
          "source": "mongodb",
          "trackMeta": {
            "jlpt": {
              "key": "jlpt",
              "shortName": "JLPT",
              "nativeLabel": "JLPT · 日本語",
              "levelBadge": "JLPT N3+",
              "themeName": "Sakura Rose",
              "swatchColor": "#D70070",
              "langCode": "ja-JP",
              "reviewSubtitle": "Updated Subtitle",
              "pendingHeading": "Pending JLPT N3 Reviews",
              "pendingCount": 142,
              "masteredCount": 28,
              "deckTitle": "JLPT N3 Deck",
              "deckLearnedSummary": "1,420 of 1,680 learned",
              "deckPct": "84.5%",
              "newsCardSub": "N3 graded reading",
              "kvTitle": "Kanji & Vocab",
              "kvSub": "Stroke pad & N3 words",
              "kvBadge": "N3",
              "kvTabLabel": "Kanji Writing",
              "listenCardSub": "Choukai & shadowing",
              "statsPathLabel": "N3 Path",
              "statsPathTitle": "JLPT N3 Mastery",
              "statsLearned": "1,420",
              "statsPassed": "1,278",
              "statsPending": "142",
              "dailyTestTitle": "JLPT N3 Daily Test",
              "dailyTestDesc": "Mixed grammar",
              "srsSessionTitle": "JLPT N3 Session",
              "srsInputLabel": "Answer",
              "aiTrackName": "Japanese (JLPT)",
              "aiLevels": ["JLPT N3"],
              "aiDefaultLevel": "JLPT N3",
              "aiPromptChips": ["Explain"]
            }
          },
          "grammarPoints": [
            {
              "id": "jlpt-custom-sync-1",
              "track": "jlpt",
              "title": "～に違いない",
              "badge": "N3",
              "level": "N3",
              "pos": "Auxiliary",
              "srsStage": "SRS Stage 1",
              "srsStageNum": 1,
              "score": 0,
              "status": "pending",
              "nuance": "Strong conviction",
              "formality": "Standard",
              "usage": "Verb plain + に違いない",
              "construction": "Plain + に違いない",
              "examples": ["彼に違いない。"],
              "meaningShort": "Must be",
              "reviewsCount": 0,
              "retention": "0.0%"
            }
          ],
          "flashcardsByTrack": {},
          "srsItemsByTrack": {},
          "quizzesByTrack": {
            "jlpt": {
              "daily": [
                { "cat": "Grammar", "prompt": "Server Daily Q", "en": "EN", "options": ["1", "2"], "answer": 0 }
              ],
              "mini": [
                { "cat": "Grammar", "prompt": "Server Mini Q", "en": "EN", "options": ["1", "2"], "answer": 1 }
              ]
            }
          },
          "newsByTrack": {},
          "kanjiVocabByTrack": {},
          "listeningByTrack": {
            "jlpt": {
              "badge": "Synced Episode",
              "topic": "Station",
              "native": "電車が来ます。",
              "trans": "The train is coming.",
              "speech": "電車が来ます。",
              "q": "What is coming?",
              "opts": [{ "text": "Train", "ok": true }],
              "shadow": "電車が来ます。"
            }
          },
          "defaultSavedIds": ["jlpt-wake"],
          "initialNotifications": [],
          "assets": {
            "heroNewsImage": "https://example.com/news.png",
            "kenjiAvatarImage": "https://example.com/avatar.png"
          }
        }
        """

        let bundle = try JSONDecoder().decode(
            CurriculumBundle.self,
            from: XCTUnwrap(curriculumJSON.data(using: .utf8))
        )
        XCTAssertEqual(bundle.source, "mongodb")
        XCTAssertEqual(bundle.trackMeta[.jlpt]?.swatchHex, "#D70070")
        XCTAssertEqual(bundle.trackMeta[.jlpt]?.levelBadge, "JLPT N3+")
        XCTAssertEqual(bundle.listeningByTrack[.jlpt]?.count, 1)
        XCTAssertEqual(bundle.listeningByTrack[.jlpt]?.first?.badge, "Synced Episode")

        let env = makeTempDBEnvironment(prefix: "curriculum-cache")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)
        store.applySyncedCurriculum(bundle)

        XCTAssertEqual(store.curriculumSource, "mongodb")
        XCTAssertEqual(store.curriculumUpdatedAt, "2026-12-12T11:00:00.000Z")
        XCTAssertEqual(store.currentTrackMeta.levelBadge, "JLPT N3+")
        // Deprecated demo counts remain zeroed for live trackStats parity
        XCTAssertEqual(store.currentTrackMeta.pendingCount, 0)
        // Dynamic grammar point appended alongside bundled 74 fallback items
        XCTAssertEqual(store.curriculumGrammarCount, 75)
        XCTAssertTrue(store.grammarPoints.contains { $0.id == "jlpt-custom-sync-1" && $0.title == "～に違いない" })
        // Section quizzes preserved from local TracksData even when server omits sectionQuizzes
        XCTAssertEqual(store.curriculumQuizzes(for: .jlpt).daily.first?.prompt, "Server Daily Q")
        XCTAssertEqual(store.curriculumQuizzes(for: .jlpt).sectionQuizzes.verbs.count, 4)
        XCTAssertTrue(store.curriculumListening(for: .jlpt).contains { $0.badge == "Synced Episode" })

        // Cached curriculum persists across AppStore re-instantiation
        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reopened = AppStore(defaults: env.defaults, database: db2)
        XCTAssertEqual(reopened.curriculumSource, "cached")
        XCTAssertEqual(reopened.curriculumGrammarCount, 75)
        XCTAssertEqual(reopened.currentTrackMeta.levelBadge, "JLPT N3+")
    }

    // MARK: - Level Roadmap, Progression Gating & Server Gemini Status

    func testLevelRoadmapOrderingUnlockingAndNormalization() {
        XCTAssertEqual(TrackRoadmap.getTrackLevels(.jlpt), ["JLPT N5", "JLPT N4", "JLPT N3", "JLPT N2", "JLPT N1"])
        XCTAssertEqual(TrackRoadmap.getTrackLevels(.toeic), ["TOEIC 450", "TOEIC 600", "TOEIC 750", "TOEIC 900"])
        XCTAssertEqual(TrackRoadmap.getTrackLevels(.hsk), ["HSK 1", "HSK 2", "HSK 3", "HSK 4", "HSK 5", "HSK 6"])
        XCTAssertEqual(TrackRoadmap.getTrackLevels(.topik), ["TOPIK I (1-2)", "TOPIK II (3-4)", "TOPIK II (5-6)"])

        XCTAssertEqual(TrackRoadmap.defaultLevelByTrack[.jlpt], "JLPT N5")
        XCTAssertEqual(TrackRoadmap.defaultLevelByTrack[.toeic], "TOEIC 450")
        XCTAssertEqual(TrackRoadmap.defaultLevelByTrack[.hsk], "HSK 1")
        XCTAssertEqual(TrackRoadmap.defaultLevelByTrack[.topik], "TOPIK I (1-2)")

        // Normalization handles legacy aliases and invalid levels
        XCTAssertEqual(TrackRoadmap.normalizeTrackLevel(.topik, level: "TOPIK II"), "TOPIK II (3-4)")
        XCTAssertEqual(TrackRoadmap.normalizeTrackLevel(.jlpt, level: "N3"), "JLPT N3")
        XCTAssertEqual(TrackRoadmap.normalizeTrackLevel(.jlpt, level: "Unknown"), "JLPT N5")

        // Strict unlocking rules
        XCTAssertTrue(TrackRoadmap.isLevelUnlocked(track: .jlpt, itemLevel: "JLPT N5", currentLevel: "JLPT N5"))
        XCTAssertFalse(TrackRoadmap.isLevelUnlocked(track: .jlpt, itemLevel: "JLPT N4", currentLevel: "JLPT N5"))
        XCTAssertFalse(TrackRoadmap.isLevelUnlocked(track: .jlpt, itemLevel: "JLPT N3", currentLevel: "JLPT N5"))

        XCTAssertTrue(TrackRoadmap.isLevelUnlocked(track: .jlpt, itemLevel: "JLPT N5", currentLevel: "JLPT N3"))
        XCTAssertTrue(TrackRoadmap.isLevelUnlocked(track: .jlpt, itemLevel: "JLPT N4", currentLevel: "JLPT N3"))
        XCTAssertTrue(TrackRoadmap.isLevelUnlocked(track: .jlpt, itemLevel: "JLPT N3", currentLevel: "JLPT N3"))
        XCTAssertFalse(TrackRoadmap.isLevelUnlocked(track: .jlpt, itemLevel: "JLPT N2", currentLevel: "JLPT N3"))

        // Next level progression
        XCTAssertEqual(TrackRoadmap.getNextLevel(.jlpt, currentLevel: "JLPT N5"), "JLPT N4")
        XCTAssertNil(TrackRoadmap.getNextLevel(.jlpt, currentLevel: "JLPT N1"))
        XCTAssertEqual(TrackRoadmap.getNextLevel(.topik, currentLevel: "TOPIK I (1-2)"), "TOPIK II (3-4)")
        XCTAssertNil(TrackRoadmap.getNextLevel(.topik, currentLevel: "TOPIK II (5-6)"))
    }

    func testAppStoreLevelGatingAdvanceAndSQLitePersistence() throws {
        let env = makeTempDBEnvironment(prefix: "level-gating")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)

        // Fresh profile starts at beginner level for each track
        XCTAssertEqual(store.currentTrackLevel, "JLPT N5")
        XCTAssertEqual(store.currentLevel(for: .toeic), "TOEIC 450")
        XCTAssertEqual(store.currentLevel(for: .hsk), "HSK 1")
        XCTAssertEqual(store.currentLevel(for: .topik), "TOPIK I (1-2)")

        // Only JLPT N5 points are unlocked initially
        XCTAssertEqual(store.trackStats.totalCount, 3)
        XCTAssertTrue(store.dueGrammarPoints.allSatisfy { $0.level == "JLPT N5" })
        XCTAssertFalse(store.dueGrammarPoints.contains { $0.id == "jlpt-wake" })

        // Advance JLPT N5 -> JLPT N4
        let next = store.advanceLevel(for: .jlpt)
        XCTAssertEqual(next, "JLPT N4")
        XCTAssertEqual(store.currentTrackLevel, "JLPT N4")
        XCTAssertEqual(store.trackStats.totalCount, 6)

        // Set HSK directly to HSK 4 and verify persistence across SQLite reopen
        store.setLevel("HSK 4", for: .hsk)
        XCTAssertEqual(store.currentLevel(for: .hsk), "HSK 4")
        XCTAssertEqual(store.stats(for: .hsk).totalCount, 17)

        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reopened = AppStore(defaults: env.defaults, database: db2)
        XCTAssertEqual(reopened.currentLevel(for: .jlpt), "JLPT N4")
        XCTAssertEqual(reopened.currentLevel(for: .hsk), "HSK 4")
        XCTAssertEqual(reopened.stats(for: .jlpt).totalCount, 6)
        XCTAssertEqual(reopened.stats(for: .hsk).totalCount, 17)

        // Resetting progress restores beginner default levels
        reopened.resetAllProgress()
        XCTAssertEqual(reopened.currentLevel(for: .jlpt), "JLPT N5")
        XCTAssertEqual(reopened.currentLevel(for: .hsk), "HSK 1")
        XCTAssertEqual(reopened.trackStats.totalCount, 3)
    }

    func testServerHealthGeminiConfiguredDecoding() throws {
        let json = """
        {
          "ok": true,
          "db": "mongodb",
          "profileCount": 2,
          "curriculumCount": 1,
          "geminiConfigured": true
        }
        """
        let health = try JSONDecoder().decode(
            BackendHealthResult.self,
            from: XCTUnwrap(json.data(using: .utf8))
        )
        XCTAssertTrue(health.ok)
        XCTAssertEqual(health.db, "mongodb")
        XCTAssertEqual(health.geminiConfigured, true)

        let env = makeTempDBEnvironment(prefix: "health-gemini")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }
        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)
        XCTAssertFalse(store.serverGeminiConfigured)

        store.updateHealthResult(health)
        XCTAssertTrue(store.serverGeminiConfigured)
    }

    // MARK: - Duolingo Stage Engine, Calendar Streak & Backup Parity

    func testGamificationStageGenerationAcrossAllFourTracks() {
        let curriculum = StageCurriculumInput(
            grammarPoints: TracksData.grammarPoints,
            srsItemsByTrack: TracksData.srsItemsByTrack,
            flashcardsByTrack: TracksData.flashcardsByTrack,
            quizzesByTrack: TracksData.quizzesByTrack,
            trackMeta: TracksData.trackMeta
        )

        var totalStages = 0
        for track in TrackKey.allCases {
            let groups = GamificationEngine.buildAllStagesForTrack(
                track: track,
                grammarPoints: TracksData.grammarPoints
            )
            XCTAssertEqual(groups.map(\.level), TrackRoadmap.getTrackLevels(track))

            for group in groups {
                XCTAssertGreaterThanOrEqual(group.stages.count, 2, "\(track.rawValue) \(group.level) must have stages + boss")
                let regularStages = Array(group.stages.dropLast())
                guard let bossStage = group.stages.last else {
                    XCTFail("Missing boss stage")
                    continue
                }

                for (idx, stage) in regularStages.enumerated() {
                    XCTAssertEqual(stage.order, idx + 1)
                    XCTAssertFalse(stage.isBoss)
                    XCTAssertEqual(stage.baseXp, 25)
                    XCTAssertEqual(stage.grammarIds.count, 1)
                    XCTAssertEqual(stage.id, "stage-\(stage.grammarIds[0])")
                }

                XCTAssertTrue(bossStage.isBoss)
                XCTAssertEqual(bossStage.baseXp, 50)
                XCTAssertEqual(bossStage.order, regularStages.count + 1)
                let expectedSlug = GamificationEngine.slugifyStageLevel(track: track, level: group.level)
                XCTAssertEqual(bossStage.id, "stage-boss-\(track.rawValue)-\(expectedSlug)")
                XCTAssertEqual(bossStage.grammarIds.count, regularStages.count)

                for stage in group.stages {
                    totalStages += 1
                    let exercises = GamificationEngine.buildExercisesForStage(stage: stage, curriculum: curriculum)
                    let repeated = GamificationEngine.buildExercisesForStage(stage: stage, curriculum: curriculum)
                    XCTAssertEqual(exercises, repeated, "Exercises must be deterministic for \(stage.id)")

                    if stage.isBoss {
                        XCTAssertTrue(exercises.count >= 5 && exercises.count <= 6)
                    } else {
                        XCTAssertEqual(exercises.count, 5)
                        let kinds = Set(exercises.map(\.kind))
                        XCTAssertEqual(kinds.count, 5, "Regular stage \(stage.id) should cover all 5 exercise kinds")
                    }

                    for ex in exercises {
                        XCTAssertFalse(ex.correctAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        XCTAssertFalse(ex.explanation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        XCTAssertTrue(GamificationEngine.checkStageExerciseAnswer(exercise: ex, userAnswer: ex.correctAnswer))
                        XCTAssertFalse(GamificationEngine.checkStageExerciseAnswer(exercise: ex, userAnswer: "__definitely_wrong__"))

                        if ex.kind == .meaningChoice || ex.kind == .fillBlank || ex.kind == .listenMatch {
                            let opts = ex.options ?? []
                            XCTAssertEqual(opts.count, 4, "\(ex.id) must have 4 options")
                            XCTAssertEqual(Set(opts).count, 4, "\(ex.id) options must be unique")
                            XCTAssertTrue(opts.contains(ex.correctAnswer), "\(ex.id) options must include correctAnswer")
                        }

                        if ex.kind == .fillBlank {
                            let before = (ex.sentenceBefore ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                            let after = (ex.sentenceAfter ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                            XCTAssertTrue(!before.isEmpty || !after.isEmpty, "\(ex.id) fill-blank must include sentence context")
                        }

                        if ex.kind == .sentenceBuild {
                            let bank = ex.wordBank ?? []
                            XCTAssertTrue(bank.count >= 4 && bank.count <= 7, "\(ex.id) wordBank count \(bank.count)")
                            let ordered = GamificationEngine.tokenizeSentenceForWordBank(ex.correctAnswer, langCode: ex.langCode)
                            XCTAssertEqual(
                                GamificationEngine.joinWordBankTokens(ordered, langCode: ex.langCode),
                                ex.correctAnswer
                            )
                            XCTAssertEqual(bank.sorted(), ordered.sorted())
                            XCTAssertNotEqual(bank, ordered)
                        }

                        if ex.kind == .typeAnswer {
                            XCTAssertFalse((ex.acceptedAnswers ?? []).isEmpty)
                            XCTAssertTrue(GamificationEngine.checkStageExerciseAnswer(exercise: ex, userAnswer: "  \(ex.correctAnswer)  "))
                        }
                    }
                }
            }
        }

        XCTAssertGreaterThanOrEqual(totalStages, 74)
        XCTAssertEqual(GamificationEngine.findStageById("stage-boss-jlpt-n5", grammarPoints: TracksData.grammarPoints)?.isBoss, true)
        XCTAssertEqual(GamificationEngine.findStageById("stage-boss-topik-i-1-2", grammarPoints: TracksData.grammarPoints)?.level, "TOPIK I (1-2)")
    }

    func testSequentialStageLockingAndUnlocking() {
        let n5Stages = GamificationEngine.buildStagesForLevel(track: .jlpt, level: "JLPT N5", grammarPoints: TracksData.grammarPoints)
        let n4Stages = GamificationEngine.buildStagesForLevel(track: .jlpt, level: "JLPT N4", grammarPoints: TracksData.grammarPoints)
        XCTAssertEqual(n5Stages.count, 4)

        var completed: [String: StageCompletionRecord] = [:]

        XCTAssertTrue(GamificationEngine.isStageUnlocked(stage: n5Stages[0], levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5"))
        XCTAssertFalse(GamificationEngine.isStageUnlocked(stage: n5Stages[1], levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5"))
        XCTAssertFalse(GamificationEngine.isStageUnlocked(stage: n5Stages[2], levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5"))
        XCTAssertFalse(GamificationEngine.isStageUnlocked(stage: n5Stages[3], levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5"))
        XCTAssertEqual(GamificationEngine.findNextPlayableStage(levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5")?.id, n5Stages[0].id)

        // Higher level locked even for stage 1
        XCTAssertFalse(GamificationEngine.isStageUnlocked(stage: n4Stages[0], levelStages: n4Stages, completedStages: completed, currentTrackLevel: "JLPT N5"))

        // Clear Stage 1 -> unlocks Stage 2 only
        completed[n5Stages[0].id] = StageCompletionRecord(
            stageId: n5Stages[0].id, track: .jlpt, level: "JLPT N5",
            stars: 2, bestAccuracy: 80, attempts: 1, xpEarned: 45, completedAt: "2026-12-13T08:00:00.000Z"
        )
        XCTAssertTrue(GamificationEngine.isStageUnlocked(stage: n5Stages[1], levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5"))
        XCTAssertFalse(GamificationEngine.isStageUnlocked(stage: n5Stages[2], levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5"))
        XCTAssertEqual(GamificationEngine.findNextPlayableStage(levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5")?.id, n5Stages[1].id)

        // Clear Stages 2 and 3 -> unlocks Boss
        for st in [n5Stages[1], n5Stages[2]] {
            completed[st.id] = StageCompletionRecord(
                stageId: st.id, track: .jlpt, level: "JLPT N5",
                stars: 3, bestAccuracy: 100, attempts: 1, xpEarned: 60, completedAt: "2026-12-13T08:10:00.000Z"
            )
        }
        XCTAssertTrue(GamificationEngine.isStageUnlocked(stage: n5Stages[3], levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5"))
        XCTAssertEqual(GamificationEngine.findNextPlayableStage(levelStages: n5Stages, completedStages: completed, currentTrackLevel: "JLPT N5")?.id, n5Stages[3].id)

        // Advancing level unlocks N4 Stage 1
        XCTAssertTrue(GamificationEngine.isStageUnlocked(stage: n4Stages[0], levelStages: n4Stages, completedStages: completed, currentTrackLevel: "JLPT N4"))
        XCTAssertFalse(GamificationEngine.isStageUnlocked(stage: n4Stages[1], levelStages: n4Stages, completedStages: completed, currentTrackLevel: "JLPT N4"))
    }

    func testCalculateStageRewardStarAndXpMath() {
        let perfect = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: 25, correctCount: 5, totalCount: 5, maxCombo: 5, heartsLeft: 5, isFirstClear: true, isBoss: false)
        )
        XCTAssertTrue(perfect.passed)
        XCTAssertEqual(perfect.accuracyPct, 100)
        XCTAssertEqual(perfect.stars, 3)
        XCTAssertEqual(perfect.comboBonus, 12)
        XCTAssertEqual(perfect.accuracyBonus, 15)
        XCTAssertEqual(perfect.firstClearBonus, 15)
        XCTAssertEqual(perfect.totalXp, 67)

        let twoStar = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: 25, correctCount: 4, totalCount: 5, maxCombo: 3, heartsLeft: 4, isFirstClear: false, isBoss: false)
        )
        XCTAssertTrue(twoStar.passed)
        XCTAssertEqual(twoStar.stars, 2)
        XCTAssertEqual(twoStar.totalXp, 39)

        let oneStar = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: 25, correctCount: 3, totalCount: 5, maxCombo: 2, heartsLeft: 3, isFirstClear: true, isBoss: false)
        )
        XCTAssertTrue(oneStar.passed)
        XCTAssertEqual(oneStar.stars, 1)
        XCTAssertEqual(oneStar.totalXp, 43)

        let bossClear = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: 50, correctCount: 6, totalCount: 6, maxCombo: 6, heartsLeft: 5, isFirstClear: true, isBoss: true)
        )
        XCTAssertTrue(bossClear.passed)
        XCTAssertEqual(bossClear.stars, 3)
        XCTAssertEqual(bossClear.firstClearBonus, 30)
        XCTAssertEqual(bossClear.totalXp, 110)

        let zeroHearts = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: 25, correctCount: 5, totalCount: 5, maxCombo: 5, heartsLeft: 0, isFirstClear: true, isBoss: false)
        )
        XCTAssertFalse(zeroHearts.passed)
        XCTAssertEqual(zeroHearts.stars, 0)
        XCTAssertEqual(zeroHearts.totalXp, 0)

        let lowAcc = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: 25, correctCount: 2, totalCount: 5, maxCombo: 1, heartsLeft: 2, isFirstClear: true, isBoss: false)
        )
        XCTAssertFalse(lowAcc.passed)
        XCTAssertEqual(lowAcc.stars, 0)
        XCTAssertEqual(lowAcc.totalXp, 0)
    }

    func testCalendarStreakFreezeVacationAndXpRankMath() {
        XCTAssertEqual(GamificationEngine.diffCalendarDays(from: "2026-12-12", to: "2026-12-13"), 1)
        XCTAssertEqual(GamificationEngine.diffCalendarDays(from: "2026-12-31", to: "2027-01-01"), 1)

        let first = GamificationEngine.applyDailyActivity(
            state: StreakStateInput(streakDays: 0, longestStreak: 0, xpToday: 0, dailyXpGoal: 50, lastStreakDate: nil, streakFreezes: 2),
            gainedXp: 30,
            todayIso: "2026-12-10",
            vacationMode: false
        )
        XCTAssertEqual(first.nextState.streakDays, 1)
        XCTAssertEqual(first.nextState.longestStreak, 1)
        XCTAssertEqual(first.nextState.xpToday, 30)
        XCTAssertTrue(first.streakExtendedToday)
        XCTAssertFalse(first.dailyGoalJustReached)

        // Same-day XP accumulates without double incrementing streak
        let sameDay = GamificationEngine.applyDailyActivity(
            state: StreakStateInput(from: first.nextState),
            gainedXp: 25,
            todayIso: "2026-12-10",
            vacationMode: false
        )
        XCTAssertEqual(sameDay.nextState.streakDays, 1)
        XCTAssertEqual(sameDay.nextState.xpToday, 55)
        XCTAssertFalse(sameDay.streakExtendedToday)
        XCTAssertTrue(sameDay.dailyGoalJustReached)

        // Next day launch resets xpToday, activity increments streak to 2
        let nextLaunch = GamificationEngine.reconcileStreakOnLaunch(
            state: StreakStateInput(from: sameDay.nextState),
            todayIso: "2026-12-11",
            vacationMode: false
        )
        XCTAssertEqual(nextLaunch.xpToday, 0)
        XCTAssertEqual(nextLaunch.streakDays, 1)

        let nextDay = GamificationEngine.applyDailyActivity(
            state: StreakStateInput(from: nextLaunch),
            gainedXp: 40,
            todayIso: "2026-12-11",
            vacationMode: false
        )
        XCTAssertEqual(nextDay.nextState.streakDays, 2)
        XCTAssertEqual(nextDay.nextState.longestStreak, 2)

        // 1-day gap consumes 1 freeze on activity
        let gapLaunch = GamificationEngine.reconcileStreakOnLaunch(
            state: StreakStateInput(from: nextDay.nextState),
            todayIso: "2026-12-13",
            vacationMode: false
        )
        XCTAssertEqual(gapLaunch.streakDays, 2)
        XCTAssertEqual(gapLaunch.streakFreezes, 2)

        let recovered = GamificationEngine.applyDailyActivity(
            state: StreakStateInput(from: gapLaunch),
            gainedXp: 50,
            todayIso: "2026-12-13",
            vacationMode: false
        )
        XCTAssertEqual(recovered.nextState.streakDays, 3)
        XCTAssertEqual(recovered.nextState.streakFreezes, 1)
        XCTAssertTrue(recovered.freezeUsed)

        // 3-day gap resets streak to 0 on launch and 1 on next activity
        let brokenLaunch = GamificationEngine.reconcileStreakOnLaunch(
            state: StreakStateInput(from: recovered.nextState),
            todayIso: "2026-12-17",
            vacationMode: false
        )
        XCTAssertEqual(brokenLaunch.streakDays, 0)
        XCTAssertEqual(brokenLaunch.longestStreak, 3)

        let restarted = GamificationEngine.applyDailyActivity(
            state: StreakStateInput(from: brokenLaunch),
            gainedXp: 25,
            todayIso: "2026-12-17",
            vacationMode: false
        )
        XCTAssertEqual(restarted.nextState.streakDays, 1)
        XCTAssertEqual(restarted.nextState.longestStreak, 3)

        // Vacation mode protects across 10-day gap without consuming a freeze
        let vacLaunch = GamificationEngine.reconcileStreakOnLaunch(
            state: StreakStateInput(from: recovered.nextState),
            todayIso: "2026-12-23",
            vacationMode: true
        )
        XCTAssertEqual(vacLaunch.streakDays, 3)
        XCTAssertEqual(vacLaunch.streakFreezes, 1)

        // Sakura XP rank titles
        let lv1 = GamificationEngine.calculateXpLevelInfo(totalXp: 0)
        XCTAssertEqual(lv1.level, 1)
        XCTAssertEqual(lv1.title, "Sakura Seed")
        let lv2 = GamificationEngine.calculateXpLevelInfo(totalXp: 225)
        XCTAssertEqual(lv2.level, 2)
        XCTAssertEqual(lv2.title, "Petal Reader")
        XCTAssertEqual(lv2.progressPct, 50)
    }

    func testGamificationBackupPayloadJSONRoundTripAndBossAutoLevelUp() throws {
        let env1 = makeTempDBEnvironment(prefix: "gamification-roundtrip-1")
        let env2 = makeTempDBEnvironment(prefix: "gamification-roundtrip-2")
        defer {
            cleanupTempDBEnvironment(tempDir: env1.tempDir, suiteName: env1.suiteName)
            cleanupTempDBEnvironment(tempDir: env2.tempDir, suiteName: env2.suiteName)
        }

        let db1 = try SQLiteDatabase(path: env1.dbPath, migrationDefaults: env1.defaults)
        let store1 = AppStore(defaults: env1.defaults, database: db1)
        store1.resetAllProgress()
        store1.setDailyXpGoal(100)

        let n5Stages = store1.stages(for: .jlpt, level: "JLPT N5")
        guard let stage1 = n5Stages.first, let bossStage = n5Stages.last else {
            XCTFail("Missing JLPT N5 stages")
            return
        }

        // Complete Stage 1
        let reward1 = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: stage1.baseXp, correctCount: 5, totalCount: 5, maxCombo: 5, heartsLeft: 5, isFirstClear: true, isBoss: false)
        )
        let res1 = store1.completeStagePractice(stage: stage1, reward: reward1)
        XCTAssertEqual(res1?.record?.stars, 3)
        XCTAssertNil(res1?.autoUnlockedLevel)
        XCTAssertEqual(store1.xpToday, 67)
        XCTAssertEqual(store1.streakDays, 1)
        XCTAssertEqual(store1.longestStreak, 1)
        XCTAssertEqual(store1.lastStreakDate, GamificationEngine.getLocalDateIso())

        // Complete Boss stage -> auto-unlocks JLPT N4!
        let bossReward = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: bossStage.baseXp, correctCount: 6, totalCount: 6, maxCombo: 6, heartsLeft: 5, isFirstClear: true, isBoss: true)
        )
        let bossRes = store1.completeStagePractice(stage: bossStage, reward: bossReward)
        XCTAssertEqual(bossRes?.autoUnlockedLevel, "JLPT N4")
        XCTAssertEqual(store1.currentLevel(for: .jlpt), "JLPT N4")
        XCTAssertEqual(store1.completedStages[stage1.id]?.stars, 3)
        XCTAssertEqual(store1.completedStages[bossStage.id]?.stars, 3)
        XCTAssertEqual(store1.xpToday, 177)

        // Export & re-import JSON backup and verify all 6 gamification fields survive round-trip
        let exportedJSON = try XCTUnwrap(store1.exportProgressJSON())
        XCTAssertTrue(exportedJSON.contains("\"completedStages\""))
        XCTAssertTrue(exportedJSON.contains("\"xpToday\""))
        XCTAssertTrue(exportedJSON.contains("\"dailyXpGoal\""))
        XCTAssertTrue(exportedJSON.contains("\"lastStreakDate\""))
        XCTAssertTrue(exportedJSON.contains("\"longestStreak\""))
        XCTAssertTrue(exportedJSON.contains("\"streakFreezes\""))

        let decodedPayload = try JSONDecoder().decode(
            ProgressBackupPayload.self,
            from: XCTUnwrap(exportedJSON.data(using: .utf8))
        )
        XCTAssertEqual(decodedPayload.completedStages?[stage1.id]?.stars, 3)
        XCTAssertEqual(decodedPayload.completedStages?[bossStage.id]?.bestAccuracy, 100)
        XCTAssertEqual(decodedPayload.xpToday, 177)
        XCTAssertEqual(decodedPayload.dailyXpGoal, 100)
        XCTAssertEqual(decodedPayload.lastStreakDate, GamificationEngine.getLocalDateIso())
        XCTAssertEqual(decodedPayload.longestStreak, 1)
        XCTAssertEqual(decodedPayload.streakFreezes, 2)

        let db2 = try SQLiteDatabase(path: env2.dbPath, migrationDefaults: env2.defaults)
        let store2 = AppStore(defaults: env2.defaults, database: db2)
        let imported = store2.importProgressJSON(exportedJSON)
        XCTAssertTrue(imported.ok, imported.error ?? "Import failed")
        XCTAssertEqual(store2.completedStages[stage1.id]?.stars, 3)
        XCTAssertEqual(store2.completedStages[bossStage.id]?.stars, 3)
        XCTAssertEqual(store2.xpToday, 177)
        XCTAssertEqual(store2.dailyXpGoal, 100)
        XCTAssertEqual(store2.lastStreakDate, GamificationEngine.getLocalDateIso())
        XCTAssertEqual(store2.longestStreak, 1)
        XCTAssertEqual(store2.streakFreezes, 2)
        XCTAssertEqual(store2.currentLevel(for: .jlpt), "JLPT N4")
    }

    func testFreshDatabaseStartsCleanAndPreservesAuthToken() throws {
        let env = makeTempDBEnvironment(prefix: "fresh-clean")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)

        XCTAssertTrue(store.isFreshStart)
        XCTAssertEqual(store.xpEarned, 0)
        XCTAssertEqual(store.streakDays, 0)
        XCTAssertEqual(store.longestStreak, 0)
        XCTAssertEqual(store.reviewsCompletedToday, 0)
        XCTAssertNil(store.lastStreakDate)
        XCTAssertTrue(store.savedGrammarIds.isEmpty)
        XCTAssertTrue(store.notifications.isEmpty)

        store.apiAuthToken = "secret-tok-123"
        XCTAssertEqual(env.defaults.string(forKey: AppStore.StorageKey.apiAuthToken), "secret-tok-123")
        XCTAssertFalse(try XCTUnwrap(store.exportProgressJSON()).contains("secret-tok-123"))

        store.resetAllProgress()
        XCTAssertEqual(store.apiAuthToken, "secret-tok-123")
        XCTAssertTrue(env.defaults.bool(forKey: AppStore.StorageKey.pendingPushKey(for: "default")))

        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reloaded = AppStore(defaults: env.defaults, database: db2)
        XCTAssertEqual(reloaded.apiAuthToken, "secret-tok-123")
    }

    func testMultiProfileResetAndSwitchIsolatesSyncFlagsAndLastSyncedAt() throws {
        let env = makeTempDBEnvironment(prefix: "multi-profile-sync-flags")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)

        env.defaults.set("2026-12-10T00:00:00.000Z", forKey: AppStore.StorageKey.lastSyncedAtKey(for: "default"))

        let profileB = try XCTUnwrap(
            store.createProfile(learnerName: "Mika", activeTrack: .jlpt, freshStart: true)
        )
        env.defaults.set("2026-12-12T12:00:00.000Z", forKey: AppStore.StorageKey.lastSyncedAtKey(for: profileB.id))
        store.switchProfile(profileB.id)
        XCTAssertEqual(store.lastSyncedAt, "2026-12-12T12:00:00.000Z")
        _ = store.toggleSavedGrammar("jlpt-n5-wa")
        XCTAssertTrue(store.activeSyncFlagsForTesting.hasPendingLocalChanges)
        XCTAssertFalse(store.activeSyncFlagsForTesting.pendingReplacePush)

        store.switchProfile("default")
        XCTAssertEqual(store.activeProfileId, "default")
        XCTAssertEqual(store.lastSyncedAt, "2026-12-10T00:00:00.000Z")
        XCTAssertFalse(store.activeSyncFlagsForTesting.hasPendingLocalChanges)
        XCTAssertFalse(store.activeSyncFlagsForTesting.pendingReplacePush)

        store.resetAllProgress()
        XCTAssertNil(store.lastSyncedAt)
        XCTAssertTrue(store.activeSyncFlagsForTesting.hasPendingLocalChanges)
        XCTAssertTrue(store.activeSyncFlagsForTesting.pendingReplacePush)

        let defaultFlags = store.syncFlagsForTesting(profileId: "default")
        XCTAssertTrue(defaultFlags.hasPendingLocalChanges)
        XCTAssertTrue(defaultFlags.pendingReplacePush)
        XCTAssertNil(defaultFlags.lastSyncedAt)

        // Resetting default must not clear or set replace on profile B
        let profileBFlags = store.syncFlagsForTesting(profileId: profileB.id)
        XCTAssertTrue(profileBFlags.hasPendingLocalChanges)
        XCTAssertFalse(profileBFlags.pendingReplacePush)
        XCTAssertEqual(profileBFlags.lastSyncedAt, "2026-12-12T12:00:00.000Z")

        store.switchProfile(profileB.id)
        XCTAssertEqual(store.activeProfileId, profileB.id)
        XCTAssertEqual(store.lastSyncedAt, "2026-12-12T12:00:00.000Z")
        XCTAssertTrue(store.activeSyncFlagsForTesting.hasPendingLocalChanges)
        XCTAssertFalse(store.activeSyncFlagsForTesting.pendingReplacePush)

        // Reloading from disk preserves isolation across profiles
        let db2 = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reloaded = AppStore(defaults: env.defaults, database: db2)
        XCTAssertEqual(reloaded.activeProfileId, profileB.id)
        XCTAssertEqual(reloaded.lastSyncedAt, "2026-12-12T12:00:00.000Z")
        XCTAssertFalse(reloaded.activeSyncFlagsForTesting.pendingReplacePush)

        reloaded.switchProfile("default")
        XCTAssertNil(reloaded.lastSyncedAt)
        XCTAssertTrue(reloaded.activeSyncFlagsForTesting.hasPendingLocalChanges)
        XCTAssertTrue(reloaded.activeSyncFlagsForTesting.pendingReplacePush)

        // Creating a new profile while pendingReplacePush is set does not inherit it
        let profileC = try XCTUnwrap(reloaded.createProfile(learnerName: "Sora"))
        XCTAssertEqual(reloaded.activeProfileId, profileC.id)
        XCTAssertNil(reloaded.lastSyncedAt)
        XCTAssertFalse(reloaded.activeSyncFlagsForTesting.hasPendingLocalChanges)
        XCTAssertFalse(reloaded.activeSyncFlagsForTesting.pendingReplacePush)
        XCTAssertTrue(reloaded.syncFlagsForTesting(profileId: "default").pendingReplacePush)

        // Resetting a secondary profile preserves legacy bunpro_* sync keys used as fallback by unmigrated default
        env.defaults.removeObject(forKey: AppStore.StorageKey.pendingPushKey(for: "default"))
        env.defaults.removeObject(forKey: AppStore.StorageKey.pendingReplaceKey(for: "default"))
        env.defaults.removeObject(forKey: AppStore.StorageKey.lastSyncedAtKey(for: "default"))
        env.defaults.set(true, forKey: AppStore.StorageKey.hasPendingLocalChanges)
        env.defaults.set(true, forKey: AppStore.StorageKey.pendingReplacePush)
        env.defaults.set("2026-12-09T00:00:00.000Z", forKey: AppStore.StorageKey.lastSyncedAt)
        reloaded.resetAllProgress()
        let legacyDefault = reloaded.syncFlagsForTesting(profileId: "default")
        XCTAssertTrue(legacyDefault.hasPendingLocalChanges)
        XCTAssertTrue(legacyDefault.pendingReplacePush)
        XCTAssertEqual(legacyDefault.lastSyncedAt, "2026-12-09T00:00:00.000Z")
    }

    func testApplyDailyActivityCountsAsActivityAndLegacyStreakPreservation() {
        let empty = StreakStateInput(
            streakDays: 0,
            longestStreak: 0,
            xpToday: 0,
            dailyXpGoal: 50,
            lastStreakDate: nil,
            streakFreezes: 2
        )

        let ignored = GamificationEngine.applyDailyActivity(
            state: empty,
            gainedXp: 0,
            todayIso: "2026-12-10",
            vacationMode: false,
            countsAsActivity: false
        )
        XCTAssertEqual(ignored.nextState.streakDays, 0)
        XCTAssertNil(ignored.nextState.lastStreakDate)
        XCTAssertFalse(ignored.streakExtendedToday)

        let day1 = GamificationEngine.applyDailyActivity(
            state: empty,
            gainedXp: 0,
            todayIso: "2026-12-10",
            vacationMode: false,
            countsAsActivity: true
        )
        XCTAssertEqual(day1.nextState.streakDays, 1)
        XCTAssertEqual(day1.nextState.lastStreakDate, "2026-12-10")
        XCTAssertEqual(day1.nextState.xpToday, 0)
        XCTAssertTrue(day1.streakExtendedToday)

        let day2 = GamificationEngine.applyDailyActivity(
            state: StreakStateInput(from: day1.nextState),
            gainedXp: 0,
            todayIso: "2026-12-11",
            vacationMode: false,
            countsAsActivity: true
        )
        XCTAssertEqual(day2.nextState.streakDays, 2)
        XCTAssertEqual(day2.nextState.lastStreakDate, "2026-12-11")
        XCTAssertTrue(day2.streakExtendedToday)

        let legacy = StreakStateInput(
            streakDays: 28,
            longestStreak: 28,
            xpToday: 0,
            dailyXpGoal: 50,
            lastStreakDate: nil,
            streakFreezes: 2
        )
        let preserved = GamificationEngine.applyDailyActivity(
            state: legacy,
            gainedXp: 15,
            todayIso: "2026-12-10",
            vacationMode: false
        )
        XCTAssertEqual(preserved.nextState.streakDays, 28)
        XCTAssertEqual(preserved.nextState.longestStreak, 28)
        XCTAssertEqual(preserved.nextState.lastStreakDate, "2026-12-10")
        XCTAssertFalse(preserved.streakExtendedToday)

        let backward = GamificationEngine.applyDailyActivity(
            state: StreakStateInput(
                streakDays: 5,
                longestStreak: 5,
                xpToday: 20,
                dailyXpGoal: 50,
                lastStreakDate: "2026-12-15",
                streakFreezes: 2
            ),
            gainedXp: 10,
            todayIso: "2026-12-14",
            vacationMode: false
        )
        XCTAssertEqual(backward.nextState.streakDays, 5)
        XCTAssertEqual(backward.nextState.lastStreakDate, "2026-12-15")
        XCTAssertFalse(backward.streakExtendedToday)
    }

    func testFillBlankRegexMarkerStrippingAndBossParity() throws {
        let fullCurriculum = StageCurriculumInput(
            grammarPoints: TracksData.grammarPoints,
            srsItemsByTrack: TracksData.srsItemsByTrack,
            flashcardsByTrack: TracksData.flashcardsByTrack,
            quizzesByTrack: TracksData.quizzesByTrack,
            trackMeta: TracksData.trackMeta
        )

        // Verify full-width space quiz blank splits cleanly when using quiz fallback (no SRS)
        let n5WaQuiz = QuizQuestion(
            cat: "N5 · Particle",
            level: "JLPT N5",
            prompt: "私（　　）学生です。",
            en: "I am a student.",
            options: ["は", "を", "へ", "で"],
            answer: 0
        )
        let quizOnlyCurriculum = StageCurriculumInput(
            grammarPoints: TracksData.grammarPoints,
            srsItemsByTrack: [:],
            flashcardsByTrack: [:],
            quizzesByTrack: [.jlpt: TrackQuizzes(daily: [n5WaQuiz], mini: [])],
            trackMeta: TracksData.trackMeta
        )
        let waStage = try XCTUnwrap(GamificationEngine.findStageById("stage-jlpt-n5-wa", grammarPoints: TracksData.grammarPoints))
        let waFill = try XCTUnwrap(
            GamificationEngine.buildExercisesForStage(stage: waStage, curriculum: quizOnlyCurriculum)
                .first(where: { $0.kind == .fillBlank })
        )
        XCTAssertEqual(waFill.sentenceBefore, "私")
        XCTAssertEqual(waFill.sentenceAfter, "学生です。")
        XCTAssertEqual(waFill.correctAnswer, "は")
        XCTAssertFalse(GamificationEngine.checkStageExerciseAnswer(exercise: waFill, userAnswer: "を"))

        // Cross-level N5 は quiz must not match JLPT N3 grammar
        let kakatteStage = try XCTUnwrap(GamificationEngine.findStageById("stage-jlpt-kakatte", grammarPoints: TracksData.grammarPoints))
        let kakatteFill = try XCTUnwrap(
            GamificationEngine.buildExercisesForStage(stage: kakatteStage, curriculum: quizOnlyCurriculum)
                .first(where: { $0.kind == .fillBlank })
        )
        XCTAssertNotEqual(kakatteFill.correctAnswer, "は")

        // Synthesized fill-blank fallback must not leak the answer pattern in the subtitle
        let kuseniStage = try XCTUnwrap(GamificationEngine.findStageById("stage-jlpt-kuseni", grammarPoints: TracksData.grammarPoints))
        let kuseniFill = try XCTUnwrap(
            GamificationEngine.buildExercisesForStage(stage: kuseniStage, curriculum: quizOnlyCurriculum)
                .first(where: { $0.id == "stage-jlpt-kuseni-ex-2" })
        )
        XCTAssertEqual(kuseniFill.kind, .fillBlank)
        XCTAssertEqual(kuseniFill.correctAnswer, "くせに")
        XCTAssertEqual(kuseniFill.subtitle, "Although, despite the fact that (criticism)")

        // No fill-blank, type-answer, or sentence-build subtitle may equal its completed sentence
        let normCue: (String) -> String = { raw in
            raw.precomposedStringWithCompatibilityMapping
                .replacingOccurrences(of: "\u{2019}", with: "'")
                .replacingOccurrences(of: "\u{2018}", with: "'")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
                .split(whereSeparator: { $0.isWhitespace })
                .joined(separator: " ")
                .trimmingCharacters(in: CharacterSet(charactersIn: ".?!。？！"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for track in TrackKey.allCases {
            let stages = GamificationEngine.buildAllStagesForTrack(track: track, grammarPoints: TracksData.grammarPoints).flatMap { $0.stages }
            for stage in stages {
                for ex in GamificationEngine.buildExercisesForStage(stage: stage, curriculum: fullCurriculum) {
                    guard let sub = ex.subtitle, !sub.isEmpty else { continue }
                    if ex.kind == .fillBlank || ex.kind == .typeAnswer {
                        let completed = "\(ex.sentenceBefore ?? "")\(ex.correctAnswer)\(ex.sentenceAfter ?? "")"
                        XCTAssertNotEqual(normCue(sub), normCue(completed), "\(ex.id) subtitle must not equal completed sentence")
                    } else if ex.kind == .sentenceBuild {
                        XCTAssertNotEqual(normCue(sub), normCue(ex.correctAnswer), "\(ex.id) sentence-build subtitle must not equal target sentence")
                    }
                }
            }
        }
        XCTAssertFalse((kuseniFill.subtitle ?? "").contains(kuseniFill.correctAnswer))

        // Boss ex-5 must match its tagged grammar point and include non-empty split context
        let n5Boss = try XCTUnwrap(GamificationEngine.findStageById("stage-boss-jlpt-n5", grammarPoints: TracksData.grammarPoints))
        let n5BossEx5 = try XCTUnwrap(
            GamificationEngine.buildExercisesForStage(stage: n5Boss, curriculum: fullCurriculum)
                .first(where: { $0.id == "stage-boss-jlpt-n5-ex-5" })
        )
        XCTAssertEqual(n5BossEx5.grammarId, "jlpt-n5-teiru")
        XCTAssertEqual(n5BossEx5.correctAnswer, "ている")
        XCTAssertEqual(n5BossEx5.sentenceBefore, "今、日本語を勉強し")
        XCTAssertEqual(n5BossEx5.sentenceAfter, "。")

        // Marker stripping runs before NFKC (……吗？) and strips wave dash (〜ている)
        let maStage = try XCTUnwrap(GamificationEngine.findStageById("stage-hsk-1-ma", grammarPoints: TracksData.grammarPoints))
        let maType = try XCTUnwrap(
            GamificationEngine.buildExercisesForStage(stage: maStage, curriculum: fullCurriculum)
                .first(where: { $0.kind == .typeAnswer })
        )
        XCTAssertTrue(GamificationEngine.checkStageExerciseAnswer(exercise: maType, userAnswer: "……吗？"))
        XCTAssertTrue(GamificationEngine.checkStageExerciseAnswer(exercise: maType, userAnswer: "……吗"))
        XCTAssertFalse(GamificationEngine.checkStageExerciseAnswer(exercise: maType, userAnswer: "……"))
        XCTAssertFalse(GamificationEngine.checkStageExerciseAnswer(exercise: maType, userAnswer: "呢"))

        let teiruStage = try XCTUnwrap(GamificationEngine.findStageById("stage-jlpt-n5-teiru", grammarPoints: TracksData.grammarPoints))
        let teiruType = try XCTUnwrap(
            GamificationEngine.buildExercisesForStage(stage: teiruStage, curriculum: fullCurriculum)
                .first(where: { $0.kind == .typeAnswer })
        )
        XCTAssertTrue(GamificationEngine.checkStageExerciseAnswer(exercise: teiruType, userAnswer: "〜ている"))
        XCTAssertTrue(GamificationEngine.checkStageExerciseAnswer(exercise: teiruType, userAnswer: "～ている"))
        XCTAssertFalse(GamificationEngine.checkStageExerciseAnswer(exercise: teiruType, userAnswer: "ました"))
    }

    func testIncrementReviewsCompletedAdvancesStreakAcrossDays() throws {
        let env = makeTempDBEnvironment(prefix: "increment-reviews")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let day1 = try XCTUnwrap(SRSEngine.parseISO8601("2026-12-10T12:00:00.000Z"))
        let day2 = try XCTUnwrap(SRSEngine.parseISO8601("2026-12-11T12:00:00.000Z"))

        try db.incrementReviewsCompleted(profileId: "default", now: day1)
        let p1 = try XCTUnwrap(try db.getProfile("default"))
        XCTAssertEqual(p1.streakDays, 1)
        XCTAssertEqual(p1.reviewsCompletedToday, 1)
        XCTAssertEqual(p1.lastStreakDate, GamificationEngine.getLocalDateIso(day1))

        try db.incrementReviewsCompleted(profileId: "default", now: day2)
        let p2 = try XCTUnwrap(try db.getProfile("default"))
        XCTAssertEqual(p2.streakDays, 2)
        XCTAssertEqual(p2.reviewsCompletedToday, 1)
        XCTAssertEqual(p2.lastStreakDate, GamificationEngine.getLocalDateIso(day2))
    }

    func testCompleteStagePracticeUpdatesGrammarProgress() throws {
        let env = makeTempDBEnvironment(prefix: "stage-srs-progress")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }

        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)

        let stage1 = try XCTUnwrap(store.stages(for: .jlpt, level: "JLPT N5").first)
        let gid = try XCTUnwrap(stage1.grammarIds.first)
        XCTAssertNil(store.grammarProgress[gid])

        let twoStar = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: stage1.baseXp, correctCount: 4, totalCount: 5, maxCombo: 3, heartsLeft: 4, isFirstClear: true, isBoss: false)
        )
        let summary = [
            StageExerciseSummary(grammarId: gid, correct: true),
            StageExerciseSummary(grammarId: gid, correct: true),
            StageExerciseSummary(grammarId: gid, correct: false),
        ]
        _ = store.completeStagePractice(stage: stage1, reward: twoStar, exerciseSummary: summary)

        let firstProgress = try XCTUnwrap(store.grammarProgress[gid])
        XCTAssertEqual(firstProgress.srsStageNum, 2)
        XCTAssertEqual(firstProgress.reviewsCount, 1)
        XCTAssertEqual(firstProgress.correctCount, 1)

        // Empty summary on a 3-star pass defaults to .easy (+2 stages)
        let perfect = GamificationEngine.calculateStageReward(
            StageRewardInput(baseXp: stage1.baseXp, correctCount: 5, totalCount: 5, maxCombo: 5, heartsLeft: 5, isFirstClear: false, isBoss: false)
        )
        _ = store.completeStagePractice(stage: stage1, reward: perfect)

        let secondProgress = try XCTUnwrap(store.grammarProgress[gid])
        XCTAssertEqual(secondProgress.srsStageNum, 4)
        XCTAssertEqual(secondProgress.reviewsCount, 2)
        XCTAssertEqual(secondProgress.correctCount, 2)
    }

    func testBackupHardeningHistoryExportLevelsDueAtAndLossyDecoding() throws {
        let env = makeTempDBEnvironment(prefix: "audit-pr2")
        defer { cleanupTempDBEnvironment(tempDir: env.tempDir, suiteName: env.suiteName) }
        let db = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let store = AppStore(defaults: env.defaults, database: db)

        store.setLearnerName("Hana")
        store.addCustomFlashcard(
            track: .jlpt,
            lang: "ja-JP",
            level: "JLPT N4",
            stage: "JLPT N4 · AI Generated",
            pattern: "〜てしまう",
            pos: "Verb",
            meaning: "to finish completely / accidentally",
            nuance: "",
            jp: "食べてしまった。",
            en: "I ate it all."
        )
        store.addCustomNews(NewsArticle(
            id: "news-lvl-1",
            track: .jlpt,
            lang: "ja-JP",
            level: "JLPT N3",
            badge: "AI Read · JLPT N3",
            date: "Today",
            readTime: "2 min",
            titleSegments: [NewsSegment(text: "見出し")],
            paragraphs: [[NewsSegment(text: "本文")]],
            translation: "Body",
            speech: "本文",
            grammarIds: [],
            isCustom: true
        ))

        // Reject empty and unrecognized JSON objects without wiping existing profile
        XCTAssertFalse(store.importProgressJSON("{}").ok)
        XCTAssertFalse(store.importProgressJSON("{\"foo\":\"bar\"}").ok)
        XCTAssertEqual(store.learnerName, "Hana")
        XCTAssertNotNil(store.exportProgressJSON())

        // Insert 55 study_history rows; default getBootstrap stays at 50 while exportBackup keeps all 55
        let baseDate = Date(timeIntervalSince1970: 1_766_000_000)
        for i in 0..<55 {
            try db.addStudyHistory(
                profileId: "default",
                track: .jlpt,
                title: "Item \(i)",
                subtitle: "Sub",
                xp: 10,
                kind: .srs,
                now: baseDate.addingTimeInterval(Double(i))
            )
        }
        let defaultSnap = try db.getBootstrap(profileId: "default")
        XCTAssertEqual(defaultSnap.studyHistory.count, 50)
        let exported = try db.exportBackup(profileId: "default")
        XCTAssertEqual(exported.studyHistory.count, 55)

        // custom_flashcards and custom_news preserve level across SQLite reopen
        let reopened = try SQLiteDatabase(path: env.dbPath, migrationDefaults: env.defaults)
        let reopenedSnap = try reopened.getBootstrap(profileId: "default")
        XCTAssertEqual(reopenedSnap.customFlashcards.first?.level, "JLPT N4")
        XCTAssertEqual(reopenedSnap.customNews.first?.level, "JLPT N3")

        // Web-origin grammarProgress without dueAt gets a future due_at on import,
        // and lossy decoding skips single malformed entries without dropping valid siblings
        let reviewedAt = "2026-12-09T00:00:00.000Z"
        let mixedJSON = """
        {
          "version": 2,
          "learnerName": "Mika",
          "srsMultiplier": "1.0x",
          "grammarProgress": {
            "jlpt-n5-wa": {
              "srsStageNum": 5,
              "srsStage": "SRS Stage 5",
              "score": 80,
              "status": "pending",
              "reviewsCount": 4,
              "correctCount": 4,
              "lastReviewedAt": "\(reviewedAt)",
              "nextDueLabel": "2d"
            },
            "bad-entry": { "unexpected": true }
          },
          "customFlashcards": [
            {
              "id": "fc-ok",
              "track": "jlpt",
              "lang": "ja-JP",
              "level": "JLPT N5",
              "stage": "N5",
              "pattern": "は",
              "pos": "particle",
              "meaning": "topic",
              "nuance": "",
              "jp": "私は猫です。",
              "en": "I am a cat."
            },
            "not-an-object"
          ]
        }
        """
        let importRes = store.importProgressJSON(mixedJSON)
        XCTAssertTrue(importRes.ok, importRes.error ?? "Expected mixed backup import to succeed")
        let gp = try XCTUnwrap(store.grammarProgress["jlpt-n5-wa"])
        XCTAssertNil(store.grammarProgress["bad-entry"])
        let dueAt = try XCTUnwrap(gp.dueAt)
        XCTAssertNotEqual(dueAt, reviewedAt)
        let dueDate = try XCTUnwrap(SRSEngine.parseISO8601(dueAt))
        let revDate = try XCTUnwrap(SRSEngine.parseISO8601(reviewedAt))
        XCTAssertGreaterThan(dueDate, revDate)
        XCTAssertEqual(store.customFlashcards.count, 1)
        XCTAssertEqual(store.customFlashcards.first?.id, "fc-ok")
        XCTAssertEqual(store.customFlashcards.first?.level, "JLPT N5")

        // Reject generic package.json / string-profile / non-profile-nested files without wiping profile; accept object profile with specific field
        XCTAssertFalse(store.importProgressJSON("{\"name\":\"app\",\"version\":\"1.0.0\"}").ok)
        XCTAssertFalse(store.importProgressJSON("{\"profile\":\"work\"}").ok)
        XCTAssertFalse(store.importProgressJSON("{\"profile\":{\"notifications\":false}}").ok)
        XCTAssertFalse(store.importProgressJSON("{\"updatedAt\":\"2026-12-18T00:00:00Z\"}").ok)
        XCTAssertEqual(store.learnerName, "Mika")

        // BackendHealthResult rejects status: error without ok
        let errHealth = try JSONDecoder().decode(
            BackendHealthResult.self,
            from: XCTUnwrap("{\"status\":\"error\"}".data(using: .utf8))
        )
        XCTAssertFalse(errHealth.ok)
        let okHealth = try JSONDecoder().decode(
            BackendHealthResult.self,
            from: XCTUnwrap("{\"status\":\"ok\"}".data(using: .utf8))
        )
        XCTAssertTrue(okHealth.ok)

        // Importing a payload with stale customQuizSets/practicedCharDetails still preserves extra customQuizzes/practicedChars
        // and merges legacy <track>-ep-<i> listening rows into canonical exercise.id without duplicates (newer selectedAnswer wins)
        let canonicalTopik = try XCTUnwrap(TracksData.listeningByTrack[.topik]?.first?.id)
        let mergeJSON = """
        {
          "profile": { "learnerName": "Yuki" },
          "activeTrack": "topik",
          "customQuizSets": [
            {
              "id": "set-ios-1",
              "track": "topik",
              "title": "iOS Set",
              "questions": [
                { "cat": "TOPIK", "prompt": "Q1", "en": "E1", "options": ["A", "B"], "answer": 0 }
              ],
              "createdAt": "2026-12-17T00:00:00.000Z"
            }
          ],
          "customQuizzes": {
            "topik": [
              { "cat": "TOPIK", "prompt": "Q1", "en": "E1", "options": ["A", "B"], "answer": 0 },
              { "cat": "TOPIK", "prompt": "Q2-web", "en": "E2", "options": ["C", "D"], "answer": 1 }
            ]
          },
          "practicedCharDetails": [
            { "track": "jlpt", "charKey": "jlpt:あ", "strokeCount": 5, "practicedAt": "2026-12-17T00:00:00.000Z" }
          ],
          "practicedChars": ["jlpt:あ", "jlpt:い"],
          "listeningProgress": [
            { "track": "topik", "episodeId": "\(canonicalTopik)", "comprehensionPassed": false, "selectedAnswer": 2, "bestShadowScore": 60, "attemptsCount": 1, "updatedAt": "2026-12-16T00:00:00.000Z" },
            { "track": "topik", "episodeId": "topik-ep-0", "comprehensionPassed": true, "selectedAnswer": 1, "bestShadowScore": 88, "attemptsCount": 2, "updatedAt": "2026-12-17T00:00:00.000Z" }
          ]
        }
        """
        let mergeRes = store.importProgressJSON(mergeJSON)
        XCTAssertTrue(mergeRes.ok, mergeRes.error ?? "Expected profile-wrapped import to succeed")
        XCTAssertEqual(store.learnerName, "Yuki")
        let allTopikPrompts = Set((store.customQuizzes[.topik] ?? []).map(\.prompt))
        XCTAssertTrue(allTopikPrompts.contains("Q1"))
        XCTAssertTrue(allTopikPrompts.contains("Q2-web"))
        XCTAssertEqual(store.customQuizzes[.topik]?.count, 2)
        XCTAssertEqual(Set(store.practicedChars), Set(["jlpt:あ", "jlpt:い"]))
        XCTAssertEqual(store.practicedCharDetails.first(where: { $0.charKey == "jlpt:あ" })?.strokeCount, 5)
        let topikListening = store.listeningProgress.filter { $0.track == .topik }
        XCTAssertEqual(topikListening.count, 1)
        XCTAssertEqual(topikListening.first?.episodeId, canonicalTopik)
        XCTAssertEqual(topikListening.first?.comprehensionPassed, true)
        XCTAssertEqual(topikListening.first?.selectedAnswer, 1)
        XCTAssertEqual(topikListening.first?.bestShadowScore, 88)

        // Legacy UserDefaults migration estimates missing dueAt, and schema reopen migrates legacy <track>-ep-<i> rows
        let env2 = makeTempDBEnvironment(prefix: "audit-listen-mig")
        defer { cleanupTempDBEnvironment(tempDir: env2.tempDir, suiteName: env2.suiteName) }
        let legacyReviewedAt = "2026-12-09T00:00:00.000Z"
        let legacyGrammarJSON = """
        {
          "jlpt-wake": {
            "srsStageNum": 5,
            "srsStage": "SRS Stage 5",
            "score": 80,
            "status": "pending",
            "reviewsCount": 4,
            "correctCount": 3,
            "lastReviewedAt": "\(legacyReviewedAt)",
            "nextDueLabel": "7d"
          }
        }
        """
        env2.defaults.set(legacyGrammarJSON.data(using: .utf8), forKey: "bunpro_grammar_progress_v1")
        let db2 = try SQLiteDatabase(path: env2.dbPath, migrationDefaults: env2.defaults)
        let store2 = AppStore(defaults: env2.defaults, database: db2)
        let canonicalJlpt = try XCTUnwrap(TracksData.listeningByTrack[.jlpt]?.first?.id)
        _ = store2.recordListeningProgress(track: .jlpt, episodeId: canonicalJlpt, comprehensionPassed: false, selectedAnswer: 2, shadowScore: 50, title: "Older")
        _ = store2.recordListeningProgress(track: .jlpt, episodeId: "jlpt-ep-0", comprehensionPassed: true, selectedAnswer: 0, shadowScore: 77, title: "Legacy")
        let reopened2 = try SQLiteDatabase(path: env2.dbPath, migrationDefaults: env2.defaults)
        let snap2 = try reopened2.getBootstrap(profileId: "default")
        XCTAssertEqual(
            snap2.grammarProgress["jlpt-wake"]?.dueAt,
            SRSEngine.estimateDueAtIso(lastReviewedAt: legacyReviewedAt, stageNum: 5, multiplier: .standard)
        )
        XCTAssertEqual(snap2.listeningProgress.count, 1)
        XCTAssertEqual(snap2.listeningProgress.first?.episodeId, canonicalJlpt)
        XCTAssertEqual(snap2.listeningProgress.first?.comprehensionPassed, true)
        XCTAssertEqual(snap2.listeningProgress.first?.selectedAnswer, 0)
    }
}
