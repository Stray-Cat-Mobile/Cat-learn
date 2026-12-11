// Port of src/context/AppContext.tsx
// Evidence: apps/Cat-learn/src/context/AppContext.tsx, apps/Cat-learn/src/db/database.ts

import Foundation
import Combine

public final class AppStore: ObservableObject {
    // Storage keys matching web localStorage keys verbatim (AppContext.tsx L388-513)
    public enum StorageKey {
        public static let activeProfileId = "bunpro_active_profile_id"
        public static let activeTrack = "bunpro_active_track"
        public static let darkMode = "bunpro_dark_mode"
        public static let grammarProgress = "bunpro_grammar_progress_v1"
        public static let savedGrammarIds = "bunpro_saved_grammar_ids"
        public static let customFlashcards = "bunpro_custom_flashcards_v2"
        public static let customNews = "bunpro_custom_news_v2"
        public static let customQuizzes = "bunpro_custom_quizzes_v2"
        public static let practicedChars = "bunpro_practiced_chars_v1"
        public static let voicePreset = "bunpro_voice_preset"
        public static let srsMultiplier = "bunpro_srs_multiplier"
        public static let vacationMode = "bunpro_vacation_mode"
        public static let hapticsEnabled = "bunpro_haptics_enabled"
        public static let translationLang = "bunpro_translation_lang"
        public static let furiganaOn = "bunpro_furigana_on"
        public static let learnerName = "bunpro_learner_name"
        public static let dailyGoalMinutes = "bunpro_daily_goal_mins"
        public static let weeklyCheckins = "bunpro_weekly_checkins"
        public static let studyHistory = "bunpro_study_history_v1"
        public static let notifications = "bunpro_notifications_v2"
        public static let xpEarned = "bunpro_xp_earned"
        public static let reviewsToday = "bunpro_reviews_today"
        public static let aiGeminiKey = "bunpro_ai_gemini_key"
        public static let aiGeminiModel = "bunpro_ai_gemini_model"
        public static let aiServerURL = "bunpro_ai_server_url"
        public static let elevenLabsAPIKey = "bunpro_elevenlabs_api_key"
        public static let elevenLabsVoiceId = "bunpro_elevenlabs_voice_id"
        public static let elevenLabsModel = "bunpro_elevenlabs_model"
        public static let isFreshStart = "bunpro_fresh_start_v1"
        public static let streakDays = "bunpro_streak_days"
        fileprivate static let testSQLitePath = "catlearn_test_sqlite_path"
    }

    private static let welcomeChatMessage = ChatMessage(
        id: "welcome",
        sender: "Bunpro AI",
        text: "Ask me anything about grammar, nuance, or example sentences. Tap a prompt chip above or type your own question below.",
        isUser: false
    )

    private let defaults: UserDefaults
    private let database: SQLiteDatabase
    private var toastWorkItem: DispatchWorkItem?
    private var isHydrating = false

    // Navigation state
    @Published public private(set) var routeStack: [RouteId] = [.review]
    @Published public private(set) var navDirection: NavDirection = .tab

    public var route: RouteId {
        routeStack.last ?? .review
    }

    public var previousRoute: RouteId {
        routeStack.count > 1 ? routeStack[routeStack.count - 2] : .review
    }

    public var canGoBack: Bool {
        routeStack.count > 1 && !route.isPrimaryTab
    }

    public var backLabel: String {
        previousRoute.routeTitle
    }

    // Multi-profile & Sync State
    @Published public private(set) var activeProfileId: String
    @Published public private(set) var profiles: [ProfileSummary] = []
    @Published public private(set) var syncStatus: SyncStatus = .offline
    @Published public private(set) var lastSyncError: String?
    @Published public private(set) var lastHealthResult: BackendHealthResult?

    // Domain & Persisted State (SQLite-backed)
    @Published public private(set) var activeTrack: TrackKey = .jlpt
    @Published public private(set) var darkMode: Bool = false
    @Published public var selectedGrammarId: String = "jlpt-wake"
    @Published public private(set) var grammarProgress: [String: GrammarProgressEntry] = [:]
    @Published public private(set) var dueGrammarIds: [String] = []
    @Published public private(set) var savedGrammarIds: [String] = []
    @Published public private(set) var customFlashcards: [FlashcardItem] = []
    @Published public var flashcardSourceMode: FlashcardSourceMode = .deck
    @Published public private(set) var customNews: [NewsArticle] = []
    @Published public private(set) var readNewsIds: [String] = []
    @Published public private(set) var customQuizzes: [TrackKey: [QuizQuestion]] = [:]
    @Published public private(set) var customQuizSets: [CustomQuizSet] = []
    @Published public private(set) var quizAttempts: [QuizAttempt] = []
    @Published public private(set) var quizBestScores: [String: QuizBestScore] = [:]
    @Published public private(set) var practicedChars: [String] = []
    @Published public private(set) var practicedCharDetails: [PracticedCharEntry] = []
    @Published public private(set) var listeningProgress: [ListeningProgress] = []
    @Published public private(set) var voicePreset: VoicePreset = .keiko
    @Published public private(set) var srsMultiplier: SRSMultiplier = .standard
    @Published public private(set) var vacationMode: Bool = false
    @Published public private(set) var hapticsEnabled: Bool = true
    @Published public private(set) var translationLang: TranslationLang = .english
    @Published public private(set) var furiganaOn: Bool = true
    @Published public private(set) var learnerName: String = "Kenji"
    @Published public private(set) var dailyGoalMinutes: Int = 20
    @Published public private(set) var weeklyCheckins: [Bool] = Array(repeating: false, count: 7)
    @Published public private(set) var dailyCheckins: [DailyCheckin] = []
    @Published public private(set) var todayIndex: Int = 0
    @Published public private(set) var studyHistory: [StudyHistoryEntry] = []
    @Published public private(set) var notifications: [NotificationItem] = []
    @Published public private(set) var xpEarned: Int = 0
    @Published public private(set) var reviewsCompletedToday: Int = 0
    @Published public var chatMessages: [ChatMessage] = [] {
        didSet {
            guard !isHydrating else { return }
            try? database.replaceChatMessages(
                profileId: activeProfileId,
                defaultTrack: activeTrack,
                messages: chatMessages
            )
        }
    }
    @Published public private(set) var toastMessage: String?
    @Published public private(set) var isFreshStart: Bool = false
    @Published public private(set) var streakDays: Int = 0

    // Optional Gemini / ElevenLabs / Server settings (device-local UserDefaults)
    @Published public var geminiAPIKey: String {
        didSet { defaults.set(geminiAPIKey, forKey: StorageKey.aiGeminiKey) }
    }
    @Published public var geminiModel: String {
        didSet { defaults.set(geminiModel, forKey: StorageKey.aiGeminiModel) }
    }
    @Published public var aiServerURL: String {
        didSet {
            defaults.set(aiServerURL, forKey: StorageKey.aiServerURL)
            if aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                syncStatus = .offline
            }
        }
    }
    @Published public var elevenLabsAPIKey: String {
        didSet {
            defaults.set(elevenLabsAPIKey, forKey: StorageKey.elevenLabsAPIKey)
            syncElevenLabsConfig()
        }
    }
    @Published public var elevenLabsVoiceId: String {
        didSet {
            defaults.set(elevenLabsVoiceId, forKey: StorageKey.elevenLabsVoiceId)
            syncElevenLabsConfig()
        }
    }
    @Published public var elevenLabsModel: String {
        didSet {
            defaults.set(elevenLabsModel, forKey: StorageKey.elevenLabsModel)
            syncElevenLabsConfig()
        }
    }

    public init(defaults: UserDefaults = .standard, database: SQLiteDatabase? = nil) {
        self.defaults = defaults

        if let providedDb = database {
            self.database = providedDb
        } else if defaults === UserDefaults.standard {
            if let opened = try? SQLiteDatabase(path: nil, migrationDefaults: defaults) {
                self.database = opened
            } else {
                self.database = try! SQLiteDatabase(path: ":memory:", migrationDefaults: defaults)
            }
        } else {
            let suitePath: String
            if let existingPath = defaults.string(forKey: StorageKey.testSQLitePath), !existingPath.isEmpty {
                suitePath = existingPath
            } else {
                suitePath = FileManager.default.temporaryDirectory
                    .appendingPathComponent("catlearn-suite-\(UUID().uuidString).db").path
                defaults.set(suitePath, forKey: StorageKey.testSQLitePath)
            }
            if let opened = try? SQLiteDatabase(path: suitePath, migrationDefaults: defaults) {
                self.database = opened
            } else {
                self.database = try! SQLiteDatabase(path: ":memory:", migrationDefaults: defaults)
            }
        }

        let savedProfileId = (defaults.string(forKey: StorageKey.activeProfileId) ?? "default")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.activeProfileId = savedProfileId.isEmpty ? "default" : savedProfileId

        self.geminiAPIKey = defaults.string(forKey: StorageKey.aiGeminiKey) ?? ""
        self.geminiModel = defaults.string(forKey: StorageKey.aiGeminiModel) ?? "gemini-2.5-flash"
        self.aiServerURL = defaults.string(forKey: StorageKey.aiServerURL) ?? ""
        self.elevenLabsAPIKey = defaults.string(forKey: StorageKey.elevenLabsAPIKey) ?? ""
        self.elevenLabsVoiceId = defaults.string(forKey: StorageKey.elevenLabsVoiceId) ?? ""
        let savedElevenModel = defaults.string(forKey: StorageKey.elevenLabsModel) ?? "eleven_multilingual_v2"
        self.elevenLabsModel = savedElevenModel.isEmpty ? "eleven_multilingual_v2" : savedElevenModel

        reloadFromDB()
        syncElevenLabsConfig()
    }

    private func syncElevenLabsConfig() {
        SpeechSynthesizerService.shared.configureElevenLabs(
            apiKey: elevenLabsAPIKey,
            voiceId: elevenLabsVoiceId,
            model: elevenLabsModel
        )
    }

    private func reloadFromDB() {
        let targetId: String
        if (try? database.getProfile(activeProfileId)) != nil {
            targetId = activeProfileId
        } else {
            targetId = "default"
            activeProfileId = "default"
            defaults.set("default", forKey: StorageKey.activeProfileId)
        }
        guard let snap = try? database.getBootstrap(profileId: targetId) else { return }
        applySnapshot(snap)
    }

    private func applySnapshot(_ snap: DatabaseSnapshot) {
        isHydrating = true
        defer { isHydrating = false }

        let p = snap.profile
        profiles = snap.profiles
        activeTrack = p.activeTrack
        darkMode = p.darkMode
        voicePreset = p.voicePreset
        srsMultiplier = p.srsMultiplier
        vacationMode = p.vacationMode
        hapticsEnabled = p.hapticsEnabled
        translationLang = p.translationLang
        furiganaOn = p.furiganaOn
        learnerName = p.learnerName
        dailyGoalMinutes = p.dailyGoalMinutes
        xpEarned = p.xpEarned
        streakDays = p.streakDays
        reviewsCompletedToday = p.reviewsCompletedToday
        isFreshStart = p.isFreshStart

        grammarProgress = snap.grammarProgress
        dueGrammarIds = snap.dueGrammarIds
        savedGrammarIds = snap.savedGrammarIds
        customFlashcards = snap.customFlashcards
        customNews = snap.customNews
        readNewsIds = snap.readNewsIds
        customQuizzes = snap.customQuizzes
        customQuizSets = snap.customQuizSets
        quizAttempts = snap.quizAttempts
        quizBestScores = snap.quizBestScores
        practicedChars = snap.practicedChars
        practicedCharDetails = snap.practicedCharDetails
        listeningProgress = snap.listeningProgress
        studyHistory = snap.studyHistory
        dailyCheckins = snap.dailyCheckins
        weeklyCheckins = snap.weeklyCheckins.count == 7 ? snap.weeklyCheckins : Array(repeating: false, count: 7)
        todayIndex = snap.todayIndex
        notifications = snap.notifications
        chatMessages = snap.chatMessages.isEmpty ? [Self.welcomeChatMessage] : snap.chatMessages

        let currentTrackMatches = TracksData.grammarPoints.first(where: { $0.id == selectedGrammarId })?.track == activeTrack
        if !currentTrackMatches {
            selectedGrammarId = TracksData.grammarPoints.first(where: { $0.track == activeTrack })?.id ?? "jlpt-wake"
        }
    }

    // MARK: - Computed Properties

    public var currentTrackMeta: TrackMeta {
        TracksData.trackMeta[activeTrack] ?? TracksData.trackMeta[.jlpt]!
    }

    public var grammarPoints: [GrammarPointItem] {
        TracksData.grammarPoints.map { gp in
            if let override = grammarProgress[gp.id] {
                return SRSEngine.mergeGrammarWithProgress(gp, override: override)
            }
            if isFreshStart {
                var fresh = gp
                fresh.srsStage = "SRS Stage 1"
                fresh.srsStageNum = 1
                fresh.score = 0
                fresh.status = .pending
                fresh.reviewsCount = 0
                fresh.correctCount = 0
                fresh.dueAt = nil
                fresh.retention = "0.0%"
                return fresh
            }
            return SRSEngine.mergeGrammarWithProgress(gp, override: nil)
        }
    }

    public var selectedGrammar: GrammarPointItem {
        let all = grammarPoints
        return all.first(where: { $0.id == selectedGrammarId })
            ?? all.first(where: { $0.track == activeTrack })
            ?? all[0]
    }

    public var dueGrammarPoints: [GrammarPointItem] {
        dueGrammarPoints(for: activeTrack)
    }

    public func dueGrammarPoints(for track: TrackKey) -> [GrammarPointItem] {
        let trackItems = grammarPoints.filter { $0.track == track }
        return SRSEngine.getDueGrammarItems(
            trackItems,
            progress: grammarProgress,
            now: Date(),
            vacationMode: vacationMode,
            includeUnstartedPending: !isFreshStart
        )
    }

    public var trackStats: TrackStatsSummary {
        stats(for: activeTrack)
    }

    // Port of trackStats memo (src/context/AppContext.tsx L796-831)
    public func stats(for track: TrackKey) -> TrackStatsSummary {
        let trackGrammar = grammarPoints.filter { $0.track == track }
        let dueForTrack = dueGrammarPoints(for: track)
        let dailyGoalReviewsTarget = max(10, Int((Double(dailyGoalMinutes) * 1.5).rounded()))
        let dailyGoalProgressPct = min(
            100,
            Int(((Double(reviewsCompletedToday) / Double(dailyGoalReviewsTarget)) * 100.0).rounded())
        )
        let weeklyActivityDays = weeklyCheckins.filter { $0 }.count

        if isFreshStart {
            let activeGrammar = trackGrammar.filter { grammarProgress[$0.id] != nil }
            if activeGrammar.isEmpty {
                return TrackStatsSummary(
                    totalCount: trackGrammar.count,
                    dueCount: 0,
                    pendingCount: 0,
                    masteredCount: 0,
                    learningCount: 0,
                    newCount: 0,
                    retentionPct: 0.0,
                    masteredPct: 0,
                    learningPct: 0,
                    newPct: 0,
                    totalReviews: 0,
                    dailyGoalReviewsTarget: dailyGoalReviewsTarget,
                    dailyGoalProgressPct: dailyGoalProgressPct,
                    weeklyActivityDays: weeklyActivityDays
                )
            }
            let breakdown = SRSEngine.calculateRetentionBreakdown(activeGrammar)
            let learningCount = activeGrammar.filter {
                $0.status != .mastered && $0.srsStageNum >= 2 && $0.srsStageNum < 6
            }.count
            let newCount = activeGrammar.filter {
                $0.status != .mastered && $0.srsStageNum < 2
            }.count
            return TrackStatsSummary(
                totalCount: trackGrammar.count,
                dueCount: dueForTrack.count,
                pendingCount: breakdown.pendingCount,
                masteredCount: breakdown.masteredCount,
                learningCount: learningCount,
                newCount: newCount,
                retentionPct: breakdown.retentionPct,
                masteredPct: breakdown.masteredPct,
                learningPct: breakdown.learningPct,
                newPct: breakdown.newPct,
                totalReviews: breakdown.totalReviews,
                dailyGoalReviewsTarget: dailyGoalReviewsTarget,
                dailyGoalProgressPct: dailyGoalProgressPct,
                weeklyActivityDays: weeklyActivityDays
            )
        }

        let breakdown = SRSEngine.calculateRetentionBreakdown(trackGrammar)
        let learningCount = trackGrammar.filter {
            $0.status != .mastered && $0.srsStageNum >= 2 && $0.srsStageNum < 6
        }.count
        let newCount = max(0, trackGrammar.count - breakdown.masteredCount - learningCount)
        return TrackStatsSummary(
            totalCount: trackGrammar.count,
            dueCount: dueForTrack.count,
            pendingCount: breakdown.pendingCount,
            masteredCount: breakdown.masteredCount,
            learningCount: learningCount,
            newCount: newCount,
            retentionPct: breakdown.retentionPct,
            masteredPct: breakdown.masteredPct,
            learningPct: breakdown.learningPct,
            newPct: breakdown.newPct,
            totalReviews: breakdown.totalReviews,
            dailyGoalReviewsTarget: dailyGoalReviewsTarget,
            dailyGoalProgressPct: dailyGoalProgressPct,
            weeklyActivityDays: weeklyActivityDays
        )
    }

    public var unreadCount: Int {
        notifications.filter(\.unread).count
    }

    public var localDatabaseSummary: String {
        let tracked = grammarProgress.count
        let cards = customFlashcards.count
        let quizzes = quizAttempts.count
        let history = studyHistory.count
        if isFreshStart && tracked == 0 && cards == 0 && quizzes == 0 && history == 0 {
            return "SQLite ready · 0 tracked reviews · 0 custom cards · 0 quiz attempts"
        }
        return "SQLite · \(tracked) tracked grammar · \(cards) custom cards · \(quizzes) quiz attempts · \(history) logs"
    }

    // MARK: - Multi-Profile Management

    public func switchProfile(_ profileId: String) {
        haptic(.selection)
        let cleanId = profileId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanId.isEmpty else { return }
        guard (try? database.getProfile(cleanId)) != nil else { return }
        activeProfileId = cleanId
        defaults.set(cleanId, forKey: StorageKey.activeProfileId)
        reloadFromDB()
    }

    @discardableResult
    public func createProfile(
        learnerName: String,
        activeTrack: TrackKey = .jlpt,
        dailyGoalMinutes: Int = 20,
        translationLang: TranslationLang = .english,
        freshStart: Bool = true
    ) -> ProfileSummary? {
        haptic(.success)
        guard let created = try? database.createProfile(
            learnerName: learnerName,
            activeTrack: activeTrack,
            dailyGoalMinutes: dailyGoalMinutes,
            translationLang: translationLang,
            freshStart: freshStart
        ) else {
            return nil
        }
        activeProfileId = created.id
        defaults.set(created.id, forKey: StorageKey.activeProfileId)
        reloadFromDB()
        return created.summary
    }

    // MARK: - Actions & Navigation

    public func haptic(_ style: HapticStyle = .light) {
        HapticsService.trigger(style, enabled: hapticsEnabled)
    }

    public func showToast(_ msg: String) {
        toastWorkItem?.cancel()
        toastMessage = msg
        let item = DispatchWorkItem { [weak self] in
            self?.toastMessage = nil
        }
        toastWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: item)
    }

    public func navigate(to target: RouteId, grammarId: String? = nil) {
        haptic(.light)
        if let grammarId = grammarId {
            selectedGrammarId = grammarId
        }
        if target.isPrimaryTab {
            navDirection = .tab
            routeStack = [target]
        } else {
            navDirection = .push
            if routeStack.last != target {
                var trimmed = Array(routeStack.suffix(6))
                trimmed.append(target)
                routeStack = trimmed
            }
        }
    }

    public func goBack() {
        haptic(.light)
        navDirection = .pop
        if routeStack.count > 1 {
            routeStack.removeLast()
        } else {
            routeStack = [.review]
        }
    }

    public func setActiveTrack(_ track: TrackKey) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, activeTrack: track)
        activeTrack = track
        if let first = TracksData.grammarPoints.first(where: { $0.track == track }) {
            selectedGrammarId = first.id
        }
        reloadFromDB()
    }

    public func setDarkMode(_ dark: Bool) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, darkMode: dark)
        darkMode = dark
    }

    public func addStudyHistory(
        grammarId: String? = nil,
        track: TrackKey,
        title: String,
        subtitle: String,
        xp: Int,
        kind: StudyHistoryKind
    ) {
        try? database.addStudyHistory(
            profileId: activeProfileId,
            grammarId: grammarId,
            track: track,
            title: title,
            subtitle: subtitle,
            xp: xp,
            kind: kind
        )
        reloadFromDB()
    }

    @discardableResult
    public func recordSRSReview(grammarId: String, rating: SRSRating) -> GrammarProgressEntry? {
        guard let updated = try? database.recordSRSReview(
            profileId: activeProfileId,
            grammarId: grammarId,
            rating: rating
        ) else {
            return nil
        }
        reloadFromDB()
        return updated
    }

    @discardableResult
    public func toggleSavedGrammar(_ id: String) -> Bool {
        haptic(.medium)
        guard let result = try? database.toggleSavedGrammar(profileId: activeProfileId, grammarId: id) else {
            return false
        }
        savedGrammarIds = result.ids
        return result.added
    }

    // MARK: - Flashcards

    public func addCustomFlashcard(
        track: TrackKey,
        lang: String,
        stage: String,
        pattern: String,
        pos: String,
        meaning: String,
        nuance: String,
        jp: String,
        en: String
    ) {
        haptic(.success)
        let card = FlashcardItem(
            id: "custom-fc-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(4))",
            track: track,
            lang: lang,
            stage: stage,
            pattern: pattern,
            pos: pos,
            meaning: meaning,
            nuance: nuance,
            jp: jp,
            en: en,
            isCustom: true,
            srsStageNum: 1,
            reviewsCount: 0,
            correctCount: 0,
            lastReviewedAt: nil,
            dueAt: SRSEngine.formatISO8601(Date())
        )
        _ = try? database.addCustomFlashcard(profileId: activeProfileId, card: card)
        reloadFromDB()
    }

    @discardableResult
    public func updateCustomFlashcard(
        id: String,
        track: TrackKey? = nil,
        stage: String? = nil,
        pattern: String? = nil,
        pos: String? = nil,
        meaning: String? = nil,
        nuance: String? = nil,
        jp: String? = nil,
        en: String? = nil
    ) -> FlashcardItem? {
        haptic(.light)
        let updated = try? database.updateCustomFlashcard(
            profileId: activeProfileId,
            id: id,
            track: track,
            stage: stage,
            pattern: pattern,
            pos: pos,
            meaning: meaning,
            nuance: nuance,
            jp: jp,
            en: en
        )
        reloadFromDB()
        return updated
    }

    public func deleteCustomFlashcard(_ id: String) {
        haptic(.warning)
        try? database.deleteCustomFlashcard(profileId: activeProfileId, id: id)
        reloadFromDB()
    }

    @discardableResult
    public func reviewCustomFlashcard(id: String, rating: SRSRating) -> FlashcardItem? {
        let updated = try? database.reviewCustomFlashcard(
            profileId: activeProfileId,
            id: id,
            rating: rating
        )
        reloadFromDB()
        return updated
    }

    // MARK: - News

    public func addCustomNews(_ article: NewsArticle) {
        try? database.addCustomNews(profileId: activeProfileId, article: article)
        reloadFromDB()
    }

    public func deleteCustomNews(_ id: String) {
        haptic(.warning)
        try? database.deleteCustomNews(profileId: activeProfileId, id: id)
        reloadFromDB()
    }

    @discardableResult
    public func markNewsRead(
        _ articleId: String,
        track: TrackKey? = nil,
        title: String? = nil,
        subtitle: String? = nil
    ) -> (alreadyRead: Bool, xpDelta: Int) {
        guard let res = try? database.markNewsRead(
            profileId: activeProfileId,
            articleId: articleId,
            track: track ?? activeTrack,
            title: title,
            subtitle: subtitle
        ) else {
            return (false, 0)
        }
        reloadFromDB()
        return (res.alreadyRead, res.xpDelta)
    }

    // MARK: - Quizzes

    public func addCustomQuiz(track: TrackKey, questions: [QuizQuestion], title: String? = nil) {
        _ = try? database.addCustomQuiz(
            profileId: activeProfileId,
            track: track,
            questions: questions,
            title: title
        )
        reloadFromDB()
    }

    public func deleteCustomQuiz(_ id: String) {
        haptic(.warning)
        try? database.deleteCustomQuiz(profileId: activeProfileId, id: id)
        reloadFromDB()
    }

    @discardableResult
    public func recordQuizAttempt(
        track: TrackKey,
        quizKey: String,
        title: String,
        score: Int,
        total: Int,
        durationSec: Int = 0
    ) -> QuizAttempt? {
        let attempt = try? database.recordQuizAttempt(
            profileId: activeProfileId,
            track: track,
            quizKey: quizKey,
            title: title,
            score: score,
            total: total,
            durationSec: durationSec
        )
        reloadFromDB()
        return attempt
    }

    // MARK: - Writing & Listening

    public func markCharPracticed(
        _ charKey: String,
        strokeCount: Int = 1,
        track: TrackKey? = nil,
        label: String? = nil
    ) {
        guard strokeCount > 0 else { return }
        haptic(.success)
        let inferredTrack = track
            ?? TrackKey(rawValue: String(charKey.split(separator: ":").first ?? ""))
            ?? activeTrack
        _ = try? database.recordWritingPractice(
            profileId: activeProfileId,
            track: inferredTrack,
            charKey: charKey,
            strokeCount: strokeCount,
            label: label
        )
        reloadFromDB()
    }

    @discardableResult
    public func recordListeningProgress(
        track: TrackKey? = nil,
        episodeId: String,
        comprehensionPassed: Bool? = nil,
        selectedAnswer: Int? = nil,
        shadowScore: Int? = nil,
        title: String? = nil
    ) -> (progress: ListeningProgress, xpDelta: Int)? {
        guard let res = try? database.recordListeningProgress(
            profileId: activeProfileId,
            track: track ?? activeTrack,
            episodeId: episodeId,
            comprehensionPassed: comprehensionPassed,
            selectedAnswer: selectedAnswer,
            shadowScore: shadowScore,
            title: title
        ) else {
            return nil
        }
        reloadFromDB()
        return res
    }

    // MARK: - Settings & Preferences

    public func setVoicePreset(_ preset: VoicePreset) {
        _ = try? database.updateProfile(activeProfileId, voicePreset: preset)
        voicePreset = preset
    }

    public func setSRSMultiplier(_ mult: SRSMultiplier) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, srsMultiplier: mult)
        srsMultiplier = mult
    }

    public func setVacationMode(_ on: Bool) {
        haptic(.medium)
        _ = try? database.updateProfile(activeProfileId, vacationMode: on)
        vacationMode = on
        reloadFromDB()
    }

    public func setHapticsEnabled(_ on: Bool) {
        _ = try? database.updateProfile(activeProfileId, hapticsEnabled: on)
        hapticsEnabled = on
        if on {
            HapticsService.trigger(.medium, enabled: true)
        }
    }

    public func setTranslationLang(_ lang: TranslationLang) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, translationLang: lang)
        translationLang = lang
    }

    public func setFuriganaOn(_ on: Bool) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, furiganaOn: on)
        furiganaOn = on
    }

    public func setLearnerName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let next = trimmed.isEmpty ? "Kenji" : trimmed
        _ = try? database.updateProfile(activeProfileId, learnerName: next)
        learnerName = next
        reloadFromDB()
    }

    public func setDailyGoalMinutes(_ mins: Int) {
        haptic(.light)
        let clamped = min(240, max(5, mins))
        _ = try? database.updateProfile(activeProfileId, dailyGoalMinutes: clamped)
        dailyGoalMinutes = clamped
    }

    public func toggleTodayCheckin(dateIso: String? = nil) {
        haptic(.success)
        _ = try? database.toggleDailyCheckin(profileId: activeProfileId, dateIso: dateIso)
        reloadFromDB()
    }

    // MARK: - Notifications & Chat

    public func markAllNotificationsRead() {
        haptic(.light)
        try? database.markAllNotificationsRead(profileId: activeProfileId)
        reloadFromDB()
    }

    public func markNotificationRead(_ id: String) {
        try? database.markNotificationRead(profileId: activeProfileId, id: id)
        reloadFromDB()
    }

    public func dismissNotification(_ id: String) {
        haptic(.light)
        try? database.dismissNotification(profileId: activeProfileId, id: id)
        reloadFromDB()
    }

    public func clearChatMessages(track: TrackKey? = nil) {
        haptic(.light)
        try? database.clearChatMessages(profileId: activeProfileId, track: track)
        reloadFromDB()
    }

    // MARK: - XP & Reviews

    public func addXP(_ amount: Int) {
        _ = try? database.addXP(profileId: activeProfileId, amount: amount)
        reloadFromDB()
    }

    public func incrementReviewsCompleted() {
        try? database.incrementReviewsCompleted(profileId: activeProfileId)
        reloadFromDB()
    }

    // MARK: - Export, Import & Reset

    public func exportProgressJSON() -> String {
        guard let payload = try? database.exportBackup(profileId: activeProfileId) else {
            return "{}"
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(payload),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return "{}"
    }

    public func writeBackupFileURL() -> URL? {
        let json = exportProgressJSON()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let stamp = formatter.string(from: Date())
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("bunpro-backup-\(stamp).json")
        do {
            try json.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    @discardableResult
    public func importProgressJSON(_ rawJson: String) -> (ok: Bool, error: String?) {
        let trimmed = rawJson.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            return (false, "Backup JSON is empty.")
        }
        do {
            let payload = try JSONDecoder().decode(ProgressBackupPayload.self, from: data)
            let snap = try database.importBackup(profileId: activeProfileId, payload: payload)
            applySnapshot(snap)
            haptic(.success)
            return (true, nil)
        } catch {
            return (false, error.localizedDescription)
        }
    }

    public func resetAllProgress() {
        haptic(.warning)
        let preservedKeys: Set<String> = [
            StorageKey.activeProfileId,
            StorageKey.aiGeminiKey,
            StorageKey.aiGeminiModel,
            StorageKey.aiServerURL,
            StorageKey.elevenLabsAPIKey,
            StorageKey.elevenLabsVoiceId,
            StorageKey.elevenLabsModel,
        ]
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("bunpro_") && !preservedKeys.contains(key) {
            defaults.removeObject(forKey: key)
        }
        if let snap = try? database.resetProfile(activeProfileId) {
            applySnapshot(snap)
        }
        selectedGrammarId = TracksData.grammarPoints.first(where: { $0.track == activeTrack })?.id
            ?? TracksData.grammarPoints.first?.id
            ?? "jlpt-wake"
        flashcardSourceMode = .deck
        syncStatus = .offline
        lastSyncError = nil
    }

    @discardableResult
    public func loadLocalSampleData() -> Bool {
        haptic(.success)
        guard let snap = try? database.seedLocalSampleData(profileId: activeProfileId) else {
            return false
        }
        applySnapshot(snap)
        selectedGrammarId = TracksData.grammarPoints.first(where: { $0.track == activeTrack })?.id
            ?? TracksData.grammarPoints.first?.id
            ?? "jlpt-wake"
        flashcardSourceMode = .deck
        if aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            syncStatus = .offline
        }
        return true
    }

    // MARK: - Optional Server Sync (SyncService)

    @MainActor
    @discardableResult
    public func checkBackendHealth() async -> Bool {
        let result = await SyncService.checkHealth(serverURL: aiServerURL)
        lastHealthResult = result
        if result.ok {
            syncStatus = .synced
            lastSyncError = nil
        } else {
            syncStatus = .offline
            lastSyncError = result.errorMessage
        }
        return result.ok
    }

    @MainActor
    @discardableResult
    public func pushToServer() async -> Bool {
        let trimmed = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            syncStatus = .offline
            lastSyncError = "Server URL not configured."
            return false
        }
        guard let payload = try? database.exportBackup(profileId: activeProfileId) else {
            syncStatus = .offline
            return false
        }
        syncStatus = .syncing
        let res = await SyncService.pushBackup(serverURL: trimmed, profileId: activeProfileId, payload: payload)
        if res.ok {
            syncStatus = .synced
            lastSyncError = nil
            return true
        } else {
            syncStatus = .offline
            lastSyncError = res.errorMessage
            return false
        }
    }

    @MainActor
    @discardableResult
    public func pullFromServer() async -> Bool {
        let trimmed = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            syncStatus = .offline
            lastSyncError = "Server URL not configured."
            return false
        }
        syncStatus = .syncing
        let res = await SyncService.pullBootstrap(serverURL: trimmed, profileId: activeProfileId)
        if res.ok, let payload = res.payload,
           let snap = try? database.importBackup(profileId: activeProfileId, payload: payload) {
            applySnapshot(snap)
            syncStatus = .synced
            lastSyncError = nil
            return true
        } else {
            syncStatus = .offline
            lastSyncError = res.errorMessage
            return false
        }
    }

    @MainActor
    @discardableResult
    public func syncWithServer() async -> Bool {
        let healthy = await checkBackendHealth()
        guard healthy else { return false }
        return await pushToServer()
    }
}
