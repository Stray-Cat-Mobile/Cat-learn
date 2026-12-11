// Port of src/context/AppContext.tsx
// Evidence: apps/Cat-learn/src/context/AppContext.tsx

import Foundation
import Combine

public final class AppStore: ObservableObject {
    // Storage keys matching web localStorage keys verbatim (AppContext.tsx L201-270)
    public enum StorageKey {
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
    }

    private let defaults: UserDefaults
    private var toastWorkItem: DispatchWorkItem?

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

    // Domain & Persisted State
    @Published public private(set) var activeTrack: TrackKey
    @Published public private(set) var darkMode: Bool
    @Published public var selectedGrammarId: String
    @Published public private(set) var grammarProgress: [String: GrammarProgressEntry]
    @Published public private(set) var savedGrammarIds: [String]
    @Published public private(set) var customFlashcards: [FlashcardItem]
    @Published public var flashcardSourceMode: FlashcardSourceMode = .deck
    @Published public private(set) var customNews: [NewsArticle]
    @Published public private(set) var customQuizzes: [TrackKey: [QuizQuestion]]
    @Published public private(set) var practicedChars: [String]
    @Published public private(set) var voicePreset: VoicePreset
    @Published public private(set) var srsMultiplier: SRSMultiplier
    @Published public private(set) var vacationMode: Bool
    @Published public private(set) var hapticsEnabled: Bool
    @Published public private(set) var translationLang: TranslationLang
    @Published public private(set) var furiganaOn: Bool
    @Published public private(set) var learnerName: String
    @Published public private(set) var dailyGoalMinutes: Int
    @Published public private(set) var weeklyCheckins: [Bool]
    @Published public private(set) var studyHistory: [StudyHistoryEntry]
    @Published public private(set) var notifications: [NotificationItem]
    @Published public private(set) var xpEarned: Int
    @Published public private(set) var reviewsCompletedToday: Int
    @Published public var chatMessages: [ChatMessage]
    @Published public private(set) var toastMessage: String?
    @Published public private(set) var isFreshStart: Bool
    @Published public private(set) var streakDays: Int

    // Optional Gemini / ElevenLabs / Server settings
    @Published public var geminiAPIKey: String {
        didSet { defaults.set(geminiAPIKey, forKey: StorageKey.aiGeminiKey) }
    }
    @Published public var geminiModel: String {
        didSet { defaults.set(geminiModel, forKey: StorageKey.aiGeminiModel) }
    }
    @Published public var aiServerURL: String {
        didSet { defaults.set(aiServerURL, forKey: StorageKey.aiServerURL) }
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

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let savedTrackRaw = defaults.string(forKey: StorageKey.activeTrack) ?? TrackKey.jlpt.rawValue
        let track = TrackKey(rawValue: savedTrackRaw) ?? .jlpt
        self.activeTrack = track

        self.darkMode = Self.readBool(defaults, key: StorageKey.darkMode, fallback: false)
        self.selectedGrammarId = TracksData.grammarPoints.first(where: { $0.track == track })?.id ?? "jlpt-wake"
        self.grammarProgress = Self.readJSON(defaults, key: StorageKey.grammarProgress, fallback: [:])
        self.savedGrammarIds = Self.readJSON(defaults, key: StorageKey.savedGrammarIds, fallback: TracksData.defaultSavedIds)
        self.customFlashcards = Self.readJSON(defaults, key: StorageKey.customFlashcards, fallback: [])
        self.customNews = Self.readJSON(defaults, key: StorageKey.customNews, fallback: [])

        let rawQuizzes = Self.readJSON(defaults, key: StorageKey.customQuizzes, fallback: [String: [QuizQuestion]]())
        var decodedQuizzes: [TrackKey: [QuizQuestion]] = [:]
        for (k, v) in rawQuizzes {
            if let tk = TrackKey(rawValue: k) {
                decodedQuizzes[tk] = v
            }
        }
        self.customQuizzes = decodedQuizzes

        self.practicedChars = Self.readJSON(defaults, key: StorageKey.practicedChars, fallback: [])
        self.voicePreset = VoicePreset(rawValue: defaults.string(forKey: StorageKey.voicePreset) ?? "") ?? .keiko
        self.srsMultiplier = SRSMultiplier(rawValue: defaults.string(forKey: StorageKey.srsMultiplier) ?? "") ?? .standard
        self.vacationMode = Self.readBool(defaults, key: StorageKey.vacationMode, fallback: false)
        self.hapticsEnabled = Self.readBool(defaults, key: StorageKey.hapticsEnabled, fallback: true)
        self.translationLang = TranslationLang(rawValue: defaults.string(forKey: StorageKey.translationLang) ?? "") ?? .english
        self.furiganaOn = Self.readBool(defaults, key: StorageKey.furiganaOn, fallback: true)

        let rawName = defaults.string(forKey: StorageKey.learnerName) ?? "Kenji"
        self.learnerName = rawName.isEmpty ? "Kenji" : rawName

        let goal = defaults.object(forKey: StorageKey.dailyGoalMinutes) as? Int ?? 20
        self.dailyGoalMinutes = goal > 0 ? goal : 20

        let checkins = Self.readJSON(defaults, key: StorageKey.weeklyCheckins, fallback: [true, true, true, false, false, false, false])
        self.weeklyCheckins = checkins.count == 7 ? checkins : [true, true, true, false, false, false, false]

        self.studyHistory = Self.readJSON(defaults, key: StorageKey.studyHistory, fallback: TracksData.initialStudyHistory)
        self.notifications = Self.readJSON(defaults, key: StorageKey.notifications, fallback: TracksData.initialNotifications)
        self.xpEarned = defaults.object(forKey: StorageKey.xpEarned) as? Int ?? 240
        self.reviewsCompletedToday = defaults.object(forKey: StorageKey.reviewsToday) as? Int ?? 18

        self.chatMessages = [
            ChatMessage(
                id: "welcome",
                sender: "Bunpro AI",
                text: "Ask me anything about grammar, nuance, or example sentences. Tap a prompt chip above or type your own question below.",
                isUser: false
            ),
        ]

        let freshStart = Self.readBool(defaults, key: StorageKey.isFreshStart, fallback: false)
        self.isFreshStart = freshStart
        if let savedStreak = defaults.object(forKey: StorageKey.streakDays) as? Int {
            self.streakDays = max(0, savedStreak)
        } else {
            self.streakDays = freshStart ? 0 : 28
        }

        self.geminiAPIKey = defaults.string(forKey: StorageKey.aiGeminiKey) ?? ""
        self.geminiModel = defaults.string(forKey: StorageKey.aiGeminiModel) ?? "gemini-2.5-flash"
        self.aiServerURL = defaults.string(forKey: StorageKey.aiServerURL) ?? ""
        self.elevenLabsAPIKey = defaults.string(forKey: StorageKey.elevenLabsAPIKey) ?? ""
        let savedVoiceId = defaults.string(forKey: StorageKey.elevenLabsVoiceId) ?? ""
        self.elevenLabsVoiceId = savedVoiceId
        let savedElevenModel = defaults.string(forKey: StorageKey.elevenLabsModel) ?? "eleven_multilingual_v2"
        self.elevenLabsModel = savedElevenModel.isEmpty ? "eleven_multilingual_v2" : savedElevenModel

        syncElevenLabsConfig()
    }

    private func syncElevenLabsConfig() {
        SpeechSynthesizerService.shared.configureElevenLabs(
            apiKey: elevenLabsAPIKey,
            voiceId: elevenLabsVoiceId,
            model: elevenLabsModel
        )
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

    public var unreadCount: Int {
        notifications.filter(\.unread).count
    }

    // MARK: - Actions & Navigation (AppContext.tsx L280-685)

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
        activeTrack = track
        defaults.set(track.rawValue, forKey: StorageKey.activeTrack)
        if let first = TracksData.grammarPoints.first(where: { $0.track == track }) {
            selectedGrammarId = first.id
        }
    }

    public func setDarkMode(_ dark: Bool) {
        haptic(.light)
        darkMode = dark
        defaults.set(dark, forKey: StorageKey.darkMode)
    }

    private func bumpStreakIfZero() {
        if streakDays == 0 {
            streakDays = 1
            defaults.set(1, forKey: StorageKey.streakDays)
        }
    }

    public func addStudyHistory(
        grammarId: String? = nil,
        track: TrackKey,
        title: String,
        subtitle: String,
        xp: Int,
        kind: StudyHistoryKind
    ) {
        let entry = StudyHistoryEntry(
            id: "hist-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(4))",
            grammarId: grammarId,
            track: track,
            title: title,
            subtitle: subtitle,
            dateLabel: "Today",
            xp: xp,
            kind: kind
        )
        let next = [entry] + studyHistory
        studyHistory = Array(next.prefix(30))
        Self.writeJSON(defaults, key: StorageKey.studyHistory, value: studyHistory)

        if weeklyCheckins.count == 7 && !weeklyCheckins[3] {
            var nextWeek = weeklyCheckins
            nextWeek[3] = true
            weeklyCheckins = nextWeek
            Self.writeJSON(defaults, key: StorageKey.weeklyCheckins, value: nextWeek)
        }
        bumpStreakIfZero()
    }

    @discardableResult
    public func recordSRSReview(grammarId: String, rating: SRSRating) -> GrammarProgressEntry? {
        guard let base = TracksData.grammarPoints.first(where: { $0.id == grammarId }) else {
            return nil
        }
        let effectiveBase: GrammarPointItem
        if isFreshStart && grammarProgress[grammarId] == nil {
            var fresh = base
            fresh.srsStage = "SRS Stage 1"
            fresh.srsStageNum = 1
            fresh.score = 0
            fresh.status = .pending
            fresh.reviewsCount = 0
            fresh.retention = "0.0%"
            effectiveBase = fresh
        } else {
            effectiveBase = base
        }
        let merged = SRSEngine.mergeGrammarWithProgress(effectiveBase, override: grammarProgress[grammarId])
        let updated = SRSEngine.applySRSReview(
            srsStageNum: merged.srsStageNum,
            score: merged.score,
            reviewsCount: merged.reviewsCount,
            rating: rating,
            multiplier: srsMultiplier
        )
        grammarProgress[grammarId] = updated
        Self.writeJSON(defaults, key: StorageKey.grammarProgress, value: grammarProgress)

        addStudyHistory(
            grammarId: grammarId,
            track: base.track,
            title: base.title,
            subtitle: "\(updated.srsStage) · Rated \(rating.rawValue) (\(updated.nextDueLabel))",
            xp: rating == .again ? 5 : 15,
            kind: .srs
        )
        bumpStreakIfZero()
        return updated
    }

    @discardableResult
    public func toggleSavedGrammar(_ id: String) -> Bool {
        haptic(.medium)
        let added: Bool
        if let idx = savedGrammarIds.firstIndex(of: id) {
            savedGrammarIds.remove(at: idx)
            added = false
        } else {
            savedGrammarIds.insert(id, at: 0)
            added = true
        }
        Self.writeJSON(defaults, key: StorageKey.savedGrammarIds, value: savedGrammarIds)
        return added
    }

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
            isCustom: true
        )
        customFlashcards = Array(([card] + customFlashcards).prefix(40))
        Self.writeJSON(defaults, key: StorageKey.customFlashcards, value: customFlashcards)
    }

    public func deleteCustomFlashcard(_ id: String) {
        haptic(.warning)
        customFlashcards.removeAll { $0.id == id }
        Self.writeJSON(defaults, key: StorageKey.customFlashcards, value: customFlashcards)
    }

    public func addCustomNews(_ article: NewsArticle) {
        var copy = article
        copy.isCustom = true
        customNews = Array(([copy] + customNews).prefix(8))
        Self.writeJSON(defaults, key: StorageKey.customNews, value: customNews)
    }

    public func addCustomQuiz(track: TrackKey, questions: [QuizQuestion]) {
        let existing = customQuizzes[track] ?? []
        customQuizzes[track] = Array((questions + existing).prefix(12))
        var rawDict: [String: [QuizQuestion]] = [:]
        for (k, v) in customQuizzes {
            rawDict[k.rawValue] = v
        }
        Self.writeJSON(defaults, key: StorageKey.customQuizzes, value: rawDict)
    }

    public func markCharPracticed(_ charKey: String) {
        haptic(.success)
        guard !practicedChars.contains(charKey) else { return }
        practicedChars.append(charKey)
        Self.writeJSON(defaults, key: StorageKey.practicedChars, value: practicedChars)
    }

    public func setVoicePreset(_ preset: VoicePreset) {
        voicePreset = preset
        defaults.set(preset.rawValue, forKey: StorageKey.voicePreset)
    }

    public func setSRSMultiplier(_ mult: SRSMultiplier) {
        haptic(.light)
        srsMultiplier = mult
        defaults.set(mult.rawValue, forKey: StorageKey.srsMultiplier)
    }

    public func setVacationMode(_ on: Bool) {
        haptic(.medium)
        vacationMode = on
        defaults.set(on, forKey: StorageKey.vacationMode)
    }

    public func setHapticsEnabled(_ on: Bool) {
        hapticsEnabled = on
        defaults.set(on, forKey: StorageKey.hapticsEnabled)
        if on {
            HapticsService.trigger(.medium, enabled: true)
        }
    }

    public func setTranslationLang(_ lang: TranslationLang) {
        haptic(.light)
        translationLang = lang
        defaults.set(lang.rawValue, forKey: StorageKey.translationLang)
    }

    public func setFuriganaOn(_ on: Bool) {
        haptic(.light)
        furiganaOn = on
        defaults.set(on, forKey: StorageKey.furiganaOn)
    }

    public func setLearnerName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        learnerName = trimmed.isEmpty ? "Kenji" : trimmed
        defaults.set(learnerName, forKey: StorageKey.learnerName)
    }

    public func setDailyGoalMinutes(_ mins: Int) {
        haptic(.light)
        dailyGoalMinutes = mins
        defaults.set(mins, forKey: StorageKey.dailyGoalMinutes)
    }

    public func toggleTodayCheckin() {
        haptic(.success)
        guard weeklyCheckins.count == 7 else { return }
        var next = weeklyCheckins
        next[3].toggle()
        weeklyCheckins = next
        Self.writeJSON(defaults, key: StorageKey.weeklyCheckins, value: next)
        if next[3] {
            bumpStreakIfZero()
        }
    }

    public func markAllNotificationsRead() {
        haptic(.light)
        notifications = notifications.map { item in
            var copy = item
            copy.unread = false
            return copy
        }
        Self.writeJSON(defaults, key: StorageKey.notifications, value: notifications)
    }

    public func markNotificationRead(_ id: String) {
        notifications = notifications.map { item in
            guard item.id == id else { return item }
            var copy = item
            copy.unread = false
            return copy
        }
        Self.writeJSON(defaults, key: StorageKey.notifications, value: notifications)
    }

    public func dismissNotification(_ id: String) {
        haptic(.light)
        notifications.removeAll { $0.id == id }
        Self.writeJSON(defaults, key: StorageKey.notifications, value: notifications)
    }

    public func addXP(_ amount: Int) {
        xpEarned += amount
        defaults.set(xpEarned, forKey: StorageKey.xpEarned)
    }

    public func incrementReviewsCompleted() {
        reviewsCompletedToday += 1
        defaults.set(reviewsCompletedToday, forKey: StorageKey.reviewsToday)
        bumpStreakIfZero()
    }

    public func exportProgressJSON() -> String {
        let payload = ProgressBackupPayload(
            exportedAt: ISO8601DateFormatter().string(from: Date()),
            learnerName: learnerName,
            activeTrack: activeTrack,
            xpEarned: xpEarned,
            reviewsCompletedToday: reviewsCompletedToday,
            srsMultiplier: srsMultiplier,
            dailyGoalMinutes: dailyGoalMinutes,
            savedGrammarIds: savedGrammarIds,
            grammarProgress: grammarProgress,
            customFlashcards: customFlashcards,
            practicedChars: practicedChars,
            studyHistory: studyHistory
        )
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

    public func resetAllProgress() {
        haptic(.warning)
        let emptyWeek = Array(repeating: false, count: 7)
        let emptyProgress: [String: GrammarProgressEntry] = [:]
        let emptyStringArray: [String] = []
        let emptyFlashcards: [FlashcardItem] = []
        let emptyNews: [NewsArticle] = []
        let emptyQuizzes: [String: [QuizQuestion]] = [:]
        let emptyHistory: [StudyHistoryEntry] = []
        let emptyNotifications: [NotificationItem] = []

        defaults.set(true, forKey: StorageKey.isFreshStart)
        Self.writeJSON(defaults, key: StorageKey.grammarProgress, value: emptyProgress)
        Self.writeJSON(defaults, key: StorageKey.savedGrammarIds, value: emptyStringArray)
        Self.writeJSON(defaults, key: StorageKey.customFlashcards, value: emptyFlashcards)
        Self.writeJSON(defaults, key: StorageKey.customNews, value: emptyNews)
        Self.writeJSON(defaults, key: StorageKey.customQuizzes, value: emptyQuizzes)
        Self.writeJSON(defaults, key: StorageKey.practicedChars, value: emptyStringArray)
        Self.writeJSON(defaults, key: StorageKey.weeklyCheckins, value: emptyWeek)
        Self.writeJSON(defaults, key: StorageKey.studyHistory, value: emptyHistory)
        Self.writeJSON(defaults, key: StorageKey.notifications, value: emptyNotifications)
        defaults.set(0, forKey: StorageKey.xpEarned)
        defaults.set(0, forKey: StorageKey.reviewsToday)
        defaults.set(0, forKey: StorageKey.streakDays)

        let preferenceKeys = [
            StorageKey.activeTrack,
            StorageKey.darkMode,
            StorageKey.voicePreset,
            StorageKey.srsMultiplier,
            StorageKey.vacationMode,
            StorageKey.hapticsEnabled,
            StorageKey.translationLang,
            StorageKey.furiganaOn,
            StorageKey.learnerName,
            StorageKey.dailyGoalMinutes,
        ]
        for k in preferenceKeys {
            defaults.removeObject(forKey: k)
        }

        isFreshStart = true
        grammarProgress = [:]
        savedGrammarIds = []
        customFlashcards = []
        customNews = []
        customQuizzes = [:]
        practicedChars = []
        weeklyCheckins = emptyWeek
        studyHistory = []
        notifications = []
        xpEarned = 0
        reviewsCompletedToday = 0
        streakDays = 0

        activeTrack = .jlpt
        selectedGrammarId = TracksData.grammarPoints.first(where: { $0.track == .jlpt })?.id ?? "jlpt-wake"
        flashcardSourceMode = .deck
        darkMode = false
        voicePreset = .keiko
        srsMultiplier = .standard
        vacationMode = false
        hapticsEnabled = true
        translationLang = .english
        furiganaOn = true
        learnerName = "Kenji"
        dailyGoalMinutes = 20
        chatMessages = [
            ChatMessage(
                id: "welcome",
                sender: "Bunpro AI",
                text: "Ask me anything about grammar, nuance, or example sentences. Tap a prompt chip above or type your own question below.",
                isUser: false
            ),
        ]
    }

    // MARK: - Persistence Helpers

    private static func readBool(_ defaults: UserDefaults, key: String, fallback: Bool) -> Bool {
        guard defaults.object(forKey: key) != nil else { return fallback }
        return defaults.bool(forKey: key)
    }

    private static func readJSON<T: Decodable>(_ defaults: UserDefaults, key: String, fallback: T) -> T {
        guard let data = defaults.data(forKey: key) else { return fallback }
        return (try? JSONDecoder().decode(T.self, from: data)) ?? fallback
    }

    private static func writeJSON<T: Encodable>(_ defaults: UserDefaults, key: String, value: T) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}
