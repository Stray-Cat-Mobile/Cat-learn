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
        // shortcut: keep API keys and auth token in UserDefaults because the unsigned/ad-hoc TrollStore 2 IPA ships an empty Entitlements.plist (Keychain risks errSecMissingEntitlement -34018).
        public static let aiGeminiKey = "bunpro_ai_gemini_key"
        public static let aiGeminiModel = "bunpro_ai_gemini_model"
        public static let aiServerURL = "bunpro_ai_server_url"
        public static let apiAuthToken = "bunpro_api_auth_token"
        public static let elevenLabsAPIKey = "bunpro_elevenlabs_api_key"
        public static let elevenLabsVoiceId = "bunpro_elevenlabs_voice_id"
        public static let elevenLabsModel = "bunpro_elevenlabs_model"
        public static let isFreshStart = "bunpro_fresh_start_v1"
        public static let streakDays = "bunpro_streak_days"
        public static let autoSyncEnabled = "bunpro_auto_sync_enabled"
        public static let lastSyncedAt = "bunpro_last_synced_at"
        public static let hasPendingLocalChanges = "bunpro_pending_push_v1"
        static let pendingReplacePush = "bunpro_pending_replace_push_v1"
        public static let currentLevels = "bunpro_current_levels_v1"
        fileprivate static let cachedCurriculum = "catlearn_cached_curriculum_v1"
        fileprivate static let testSQLitePath = "catlearn_test_sqlite_path"

        static func normalizedSyncProfileId(_ profileId: String) -> String {
            let trimmed = profileId.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "default" : trimmed
        }

        static func pendingPushKey(for profileId: String) -> String {
            "catlearn_sync_pending_\(normalizedSyncProfileId(profileId))"
        }

        static func pendingReplaceKey(for profileId: String) -> String {
            "catlearn_sync_pending_replace_\(normalizedSyncProfileId(profileId))"
        }

        static func lastSyncedAtKey(for profileId: String) -> String {
            "catlearn_sync_last_synced_\(normalizedSyncProfileId(profileId))"
        }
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
    private var mutationVersionByProfile: [String: Int] = [:]
    private var replaceVersionByProfile: [String: Int] = [:]
    private var pushSeqByProfile: [String: Int] = [:]
    private var serverConfigSeq: Int = 0
    private var hasPendingLocalChanges: Bool = false
    private var pendingReplacePush: Bool = false
    private var autoPushTask: Task<Void, Never>?
    private var didRunLaunchSync = false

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
    @Published public private(set) var lastSyncedAt: String?
    @Published public private(set) var syncedCurriculum: CurriculumBundle?
    @Published public private(set) var curriculumSource: String = "local"
    @Published public private(set) var curriculumUpdatedAt: String?
    @Published public private(set) var isSyncingCurriculum: Bool = false
    @Published public var autoSyncEnabled: Bool {
        didSet {
            defaults.set(autoSyncEnabled, forKey: StorageKey.autoSyncEnabled)
        }
    }

    // Domain & Persisted State (SQLite-backed)
    @Published public private(set) var activeTrack: TrackKey = .jlpt
    @Published public private(set) var currentLevelByTrack: [TrackKey: String] = TrackRoadmap.defaultLevelByTrack
    @Published public private(set) var darkMode: Bool = false
    @Published public var selectedGrammarId: String = "jlpt-n5-wa"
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
            markLocalMutationAndScheduleAutoPush()
        }
    }
    @Published public private(set) var toastMessage: String?
    @Published public private(set) var isFreshStart: Bool = false
    @Published public private(set) var streakDays: Int = 0
    @Published public var activeStageId: String? = nil
    @Published public private(set) var completedStages: [String: StageCompletionRecord] = [:]
    @Published public private(set) var xpToday: Int = 0
    @Published public private(set) var dailyXpGoal: Int = GamificationEngine.defaultDailyXpGoal
    @Published public private(set) var lastStreakDate: String? = nil
    @Published public private(set) var longestStreak: Int = 0
    @Published public private(set) var streakFreezes: Int = GamificationEngine.defaultStreakFreezes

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
            let newTrimmed = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
            let oldTrimmed = oldValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if newTrimmed != oldTrimmed {
                autoPushTask?.cancel()
                autoPushTask = nil
                serverConfigSeq &+= 1
                lastHealthResult = nil
                if syncStatus == .syncing {
                    syncStatus = .offline
                }
            }
            if newTrimmed.isEmpty {
                autoPushTask?.cancel()
                autoPushTask = nil
                syncStatus = .offline
            }
        }
    }
    @Published public var apiAuthToken: String {
        didSet {
            defaults.set(apiAuthToken, forKey: StorageKey.apiAuthToken)
            if apiAuthToken.trimmingCharacters(in: .whitespacesAndNewlines)
                != oldValue.trimmingCharacters(in: .whitespacesAndNewlines) {
                autoPushTask?.cancel()
                autoPushTask = nil
                serverConfigSeq &+= 1
                if syncStatus == .syncing {
                    syncStatus = .offline
                }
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
        self.apiAuthToken = defaults.string(forKey: StorageKey.apiAuthToken) ?? ""
        self.elevenLabsAPIKey = defaults.string(forKey: StorageKey.elevenLabsAPIKey) ?? ""
        self.elevenLabsVoiceId = defaults.string(forKey: StorageKey.elevenLabsVoiceId) ?? ""
        let savedElevenModel = defaults.string(forKey: StorageKey.elevenLabsModel) ?? "eleven_multilingual_v2"
        self.elevenLabsModel = savedElevenModel.isEmpty ? "eleven_multilingual_v2" : savedElevenModel
        self.autoSyncEnabled = defaults.object(forKey: StorageKey.autoSyncEnabled) as? Bool ?? true

        if let cachedData = defaults.data(forKey: StorageKey.cachedCurriculum),
           let cached = try? JSONDecoder().decode(CurriculumBundle.self, from: cachedData) {
            self.syncedCurriculum = cached
            self.curriculumSource = "cached"
            self.curriculumUpdatedAt = cached.updatedAt.isEmpty ? nil : cached.updatedAt
        }

        reconcileStreakOnLaunch()
        reloadFromDB()
        loadSyncFlags(for: activeProfileId)
        syncElevenLabsConfig()
    }

    private func syncElevenLabsConfig() {
        SpeechSynthesizerService.shared.configureElevenLabs(
            apiKey: elevenLabsAPIKey,
            voiceId: elevenLabsVoiceId,
            model: elevenLabsModel
        )
    }

    public func reconcileStreakOnLaunch(now: Date = Date()) {
        let targetId: String
        if (try? database.getProfile(activeProfileId)) != nil {
            targetId = activeProfileId
        } else {
            targetId = "default"
        }
        _ = try? database.reconcileStreakOnLaunch(profileId: targetId, now: now)
    }

    private func reloadFromDB() {
        let targetId: String
        if (try? database.getProfile(activeProfileId)) != nil {
            targetId = activeProfileId
        } else {
            targetId = "default"
            activateProfileSyncState(for: "default")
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
        currentLevelByTrack = TrackRoadmap.normalizeLevelMap(p.currentLevelByTrack)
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
        completedStages = p.completedStages ?? [:]
        xpToday = p.xpToday ?? 0
        dailyXpGoal = p.dailyXpGoal ?? GamificationEngine.defaultDailyXpGoal
        lastStreakDate = p.lastStreakDate
        longestStreak = max(p.streakDays, p.longestStreak ?? p.streakDays)
        streakFreezes = p.streakFreezes ?? GamificationEngine.defaultStreakFreezes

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

        let currentTrackMatches = curriculumGrammarPoints.first(where: { $0.id == selectedGrammarId })?.track == activeTrack
        if !currentTrackMatches {
            selectedGrammarId = defaultGrammarId(for: activeTrack)
        }
    }

    private func defaultGrammarId(for track: TrackKey) -> String {
        let trackItems = curriculumGrammarPoints.filter { $0.track == track }
        return trackItems.first(where: { isLevelUnlocked(track: track, itemLevel: $0.level) })?.id
            ?? trackItems.first?.id
            ?? curriculumGrammarPoints.first?.id
            ?? "jlpt-n5-wa"
    }

    // MARK: - Dynamic Curriculum & Computed Properties

    public func trackMeta(for track: TrackKey) -> TrackMeta {
        let local = TracksData.trackMeta[track] ?? TracksData.trackMeta[.jlpt]!
        guard let remote = syncedCurriculum?.trackMeta[track] else {
            return local
        }
        return TrackMeta(
            key: remote.key,
            shortName: remote.shortName.isEmpty ? local.shortName : remote.shortName,
            nativeLabel: remote.nativeLabel.isEmpty ? local.nativeLabel : remote.nativeLabel,
            levelBadge: remote.levelBadge.isEmpty ? local.levelBadge : remote.levelBadge,
            themeName: remote.themeName.isEmpty ? local.themeName : remote.themeName,
            swatchHex: remote.swatchHex.isEmpty ? local.swatchHex : remote.swatchHex,
            langCode: remote.langCode.isEmpty ? local.langCode : remote.langCode,
            reviewSubtitle: remote.reviewSubtitle.isEmpty ? local.reviewSubtitle : remote.reviewSubtitle,
            pendingHeading: remote.pendingHeading.isEmpty ? local.pendingHeading : remote.pendingHeading,
            pendingCount: 0,
            masteredCount: 0,
            deckTitle: remote.deckTitle.isEmpty ? local.deckTitle : remote.deckTitle,
            deckLearnedSummary: "",
            deckPct: "0.0%",
            newsCardSub: remote.newsCardSub.isEmpty ? local.newsCardSub : remote.newsCardSub,
            kvTitle: remote.kvTitle.isEmpty ? local.kvTitle : remote.kvTitle,
            kvSub: remote.kvSub.isEmpty ? local.kvSub : remote.kvSub,
            kvBadge: remote.kvBadge.isEmpty ? local.kvBadge : remote.kvBadge,
            kvTabLabel: remote.kvTabLabel.isEmpty ? local.kvTabLabel : remote.kvTabLabel,
            listenCardSub: remote.listenCardSub.isEmpty ? local.listenCardSub : remote.listenCardSub,
            statsPathLabel: remote.statsPathLabel.isEmpty ? local.statsPathLabel : remote.statsPathLabel,
            statsPathTitle: remote.statsPathTitle.isEmpty ? local.statsPathTitle : remote.statsPathTitle,
            statsLearned: "",
            statsPassed: "0",
            statsPending: "0",
            dailyTestTitle: remote.dailyTestTitle.isEmpty ? local.dailyTestTitle : remote.dailyTestTitle,
            dailyTestDesc: remote.dailyTestDesc.isEmpty ? local.dailyTestDesc : remote.dailyTestDesc,
            srsSessionTitle: remote.srsSessionTitle.isEmpty ? local.srsSessionTitle : remote.srsSessionTitle,
            srsInputLabel: remote.srsInputLabel.isEmpty ? local.srsInputLabel : remote.srsInputLabel,
            aiTrackName: remote.aiTrackName.isEmpty ? local.aiTrackName : remote.aiTrackName,
            aiLevels: remote.aiLevels.isEmpty ? local.aiLevels : remote.aiLevels,
            aiDefaultLevel: remote.aiDefaultLevel.isEmpty ? local.aiDefaultLevel : remote.aiDefaultLevel,
            aiPromptChips: remote.aiPromptChips.isEmpty ? local.aiPromptChips : remote.aiPromptChips
        )
    }

    public var currentTrackMeta: TrackMeta {
        trackMeta(for: activeTrack)
    }

    public var curriculumGrammarPoints: [GrammarPointItem] {
        let local = TracksData.grammarPoints
        guard let remote = syncedCurriculum?.grammarPoints, !remote.isEmpty else {
            return local
        }
        return Self.mergeById(local: local, remote: remote, id: \.id)
    }

    public var curriculumGrammarCount: Int {
        curriculumGrammarPoints.count
    }

    public func curriculumFlashcards(for track: TrackKey) -> [FlashcardItem] {
        let local = TracksData.flashcardsByTrack[track] ?? []
        guard let remote = syncedCurriculum?.flashcardsByTrack[track], !remote.isEmpty else {
            return local
        }
        return Self.mergeById(local: local, remote: remote, id: \.id)
    }

    public func curriculumSRSPrompts(for track: TrackKey) -> [SRSPromptItem] {
        let local = TracksData.srsItemsByTrack[track] ?? []
        guard let remote = syncedCurriculum?.srsItemsByTrack[track], !remote.isEmpty else {
            return local
        }
        return Self.mergeById(local: local, remote: remote, id: \.grammarId)
    }

    public func curriculumQuizzes(for track: TrackKey) -> TrackQuizzes {
        let local = TracksData.quizzesByTrack[track] ?? TracksData.quizzesByTrack[.jlpt]!
        guard let remote = syncedCurriculum?.quizzesByTrack[track] else {
            return local
        }
        let remoteSQ = remote.sectionQuizzes
        let hasRemoteSQ = !remoteSQ.verbs.isEmpty || !remoteSQ.particles.isEmpty || !remoteSQ.nuance.isEmpty
        return TrackQuizzes(
            daily: remote.daily.isEmpty ? local.daily : remote.daily,
            mini: remote.mini.isEmpty ? local.mini : remote.mini,
            sectionQuizzes: hasRemoteSQ ? remoteSQ : local.sectionQuizzes
        )
    }

    public func curriculumNews(for track: TrackKey) -> [NewsArticle] {
        let local = TracksData.newsByTrack[track] ?? []
        guard let remote = syncedCurriculum?.newsByTrack[track], !remote.isEmpty else {
            return local
        }
        return Self.mergeById(local: local, remote: remote, id: \.id)
    }

    public func curriculumKanjiVocab(for track: TrackKey) -> TrackKanjiVocab {
        let local = TracksData.kanjiVocabByTrack[track] ?? TracksData.kanjiVocabByTrack[.jlpt]!
        guard let remote = syncedCurriculum?.kanjiVocabByTrack[track] else {
            return local
        }
        return TrackKanjiVocab(
            chars: remote.chars.isEmpty ? local.chars : Self.mergeById(local: local.chars, remote: remote.chars, id: \.ch),
            vocab: remote.vocab.isEmpty ? local.vocab : Self.mergeById(local: local.vocab, remote: remote.vocab, id: \.raw)
        )
    }

    public func curriculumListening(for track: TrackKey) -> [ListeningExercise] {
        let local = TracksData.listeningByTrack[track] ?? TracksData.listeningByTrack[.jlpt]!
        guard let remote = syncedCurriculum?.listeningByTrack[track], !remote.isEmpty else {
            return local
        }
        return Self.mergeById(local: local, remote: remote, id: \.badge)
    }

    private static func mergeById<T>(local: [T], remote: [T], id: KeyPath<T, String>) -> [T] {
        var remoteById: [String: T] = [:]
        for item in remote {
            remoteById[item[keyPath: id]] = item
        }
        var seenIds = Set<String>()
        var merged: [T] = local.map { item in
            let key = item[keyPath: id]
            seenIds.insert(key)
            return remoteById[key] ?? item
        }
        for item in remote {
            let key = item[keyPath: id]
            if !seenIds.contains(key) {
                merged.append(item)
                seenIds.insert(key)
            }
        }
        return merged
    }

    public var grammarPoints: [GrammarPointItem] {
        curriculumGrammarPoints.map { gp in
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

    public var currentTrackLevel: String {
        currentLevel(for: activeTrack)
    }

    public func currentLevel(for track: TrackKey) -> String {
        TrackRoadmap.normalizeTrackLevel(track, level: currentLevelByTrack[track])
    }

    public func isLevelUnlocked(track: TrackKey, itemLevel: String?) -> Bool {
        TrackRoadmap.isLevelUnlocked(
            track: track,
            itemLevel: itemLevel,
            currentLevel: currentLevel(for: track)
        )
    }

    public func isGrammarUnlocked(_ grammar: GrammarPointItem) -> Bool {
        isLevelUnlocked(track: grammar.track, itemLevel: grammar.level)
    }

    public var serverGeminiConfigured: Bool {
        lastHealthResult?.geminiConfigured == true
    }

    public var selectedGrammar: GrammarPointItem {
        let all = grammarPoints
        return all.first(where: { $0.id == selectedGrammarId })
            ?? all.first(where: { $0.track == activeTrack && isLevelUnlocked(track: activeTrack, itemLevel: $0.level) })
            ?? all.first(where: { $0.track == activeTrack })
            ?? all[0]
    }

    public var dueGrammarPoints: [GrammarPointItem] {
        dueGrammarPoints(for: activeTrack)
    }

    public func dueGrammarPoints(for track: TrackKey) -> [GrammarPointItem] {
        let trackItems = grammarPoints.filter {
            $0.track == track && isLevelUnlocked(track: track, itemLevel: $0.level)
        }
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
        let trackGrammar = grammarPoints.filter {
            $0.track == track && isLevelUnlocked(track: track, itemLevel: $0.level)
        }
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

    // MARK: - Gamification & Duolingo Stage Helpers

    public var xpLevelInfo: XPLevelInfo {
        GamificationEngine.calculateXpLevelInfo(totalXp: xpEarned)
    }

    public var dailyXpProgressPct: Int {
        let target = max(10, dailyXpGoal)
        return min(100, Int(((Double(xpToday) / Double(target)) * 100.0).rounded()))
    }

    public var streakCompletedToday: Bool {
        lastStreakDate == GamificationEngine.getLocalDateIso() && streakDays > 0
    }

    public var stageCurriculumInput: StageCurriculumInput {
        var srsByTrack: [TrackKey: [SRSPromptItem]] = [:]
        var fcByTrack: [TrackKey: [FlashcardItem]] = [:]
        var quizByTrack: [TrackKey: TrackQuizzes] = [:]
        var metaByTrack: [TrackKey: TrackMeta] = [:]
        for tk in TrackKey.allCases {
            srsByTrack[tk] = curriculumSRSPrompts(for: tk)
            fcByTrack[tk] = curriculumFlashcards(for: tk)
            quizByTrack[tk] = curriculumQuizzes(for: tk)
            metaByTrack[tk] = trackMeta(for: tk)
        }
        return StageCurriculumInput(
            grammarPoints: curriculumGrammarPoints,
            srsItemsByTrack: srsByTrack,
            flashcardsByTrack: fcByTrack,
            quizzesByTrack: quizByTrack,
            trackMeta: metaByTrack
        )
    }

    public func stageGroups(for track: TrackKey) -> [LevelStageGroup] {
        GamificationEngine.buildAllStagesForTrack(track: track, grammarPoints: curriculumGrammarPoints)
    }

    public func stages(for track: TrackKey, level: String) -> [LessonStage] {
        GamificationEngine.buildStagesForLevel(track: track, level: level, grammarPoints: curriculumGrammarPoints)
    }

    public func findStage(_ stageId: String) -> LessonStage? {
        GamificationEngine.findStageById(stageId, grammarPoints: curriculumGrammarPoints)
    }

    public func isStageUnlocked(_ stage: LessonStage, in levelStages: [LessonStage]) -> Bool {
        GamificationEngine.isStageUnlocked(
            stage: stage,
            levelStages: levelStages,
            completedStages: completedStages,
            currentTrackLevel: currentLevel(for: stage.track)
        )
    }

    public func completedStageCount(for track: TrackKey? = nil) -> Int {
        completedStages.values.filter { rec in
            guard rec.stars >= 1 else { return false }
            if let track = track { return rec.track == track }
            return true
        }.count
    }

    public func totalStarsEarned(for track: TrackKey? = nil) -> Int {
        completedStages.values.reduce(0) { acc, rec in
            if let track = track, rec.track != track { return acc }
            return acc + max(0, rec.stars)
        }
    }

    // MARK: - Multi-Profile Management

    public func switchProfile(_ profileId: String) {
        haptic(.selection)
        let cleanId = profileId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanId.isEmpty else { return }
        guard (try? database.getProfile(cleanId)) != nil else { return }
        activateProfileSyncState(for: cleanId)
        reconcileStreakOnLaunch()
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
        activateProfileSyncState(for: created.id)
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
        selectedGrammarId = defaultGrammarId(for: track)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    public func setLevel(_ level: String, for track: TrackKey) {
        haptic(.selection)
        let normalized = TrackRoadmap.normalizeTrackLevel(track, level: level)
        var next = TrackRoadmap.normalizeLevelMap(currentLevelByTrack)
        next[track] = normalized
        currentLevelByTrack = next
        _ = try? database.updateProfile(activeProfileId, currentLevelByTrack: next)
        if track == activeTrack {
            let selected = curriculumGrammarPoints.first(where: { $0.id == selectedGrammarId })
            if selected == nil || selected?.track != track || !isLevelUnlocked(track: track, itemLevel: selected?.level) {
                selectedGrammarId = defaultGrammarId(for: track)
            }
        }
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    @discardableResult
    public func advanceLevel(for track: TrackKey) -> String? {
        guard let next = TrackRoadmap.getNextLevel(track, currentLevel: currentLevel(for: track)) else {
            return nil
        }
        setLevel(next, for: track)
        return next
    }

    public func setDarkMode(_ dark: Bool) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, darkMode: dark)
        darkMode = dark
        markLocalMutationAndScheduleAutoPush()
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
        markLocalMutationAndScheduleAutoPush()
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
        markLocalMutationAndScheduleAutoPush()
        return updated
    }

    @discardableResult
    public func toggleSavedGrammar(_ id: String) -> Bool {
        haptic(.medium)
        guard let result = try? database.toggleSavedGrammar(profileId: activeProfileId, grammarId: id) else {
            return false
        }
        savedGrammarIds = result.ids
        markLocalMutationAndScheduleAutoPush()
        return result.added
    }

    // MARK: - Flashcards

    public func addCustomFlashcard(
        track: TrackKey,
        lang: String,
        level: String? = nil,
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
            level: level,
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
        markLocalMutationAndScheduleAutoPush()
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
        markLocalMutationAndScheduleAutoPush()
        return updated
    }

    public func deleteCustomFlashcard(_ id: String) {
        haptic(.warning)
        try? database.deleteCustomFlashcard(profileId: activeProfileId, id: id)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    @discardableResult
    public func reviewCustomFlashcard(id: String, rating: SRSRating) -> FlashcardItem? {
        let updated = try? database.reviewCustomFlashcard(
            profileId: activeProfileId,
            id: id,
            rating: rating
        )
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
        return updated
    }

    // MARK: - News

    public func addCustomNews(_ article: NewsArticle) {
        try? database.addCustomNews(profileId: activeProfileId, article: article)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    public func deleteCustomNews(_ id: String) {
        haptic(.warning)
        try? database.deleteCustomNews(profileId: activeProfileId, id: id)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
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
        markLocalMutationAndScheduleAutoPush()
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
        markLocalMutationAndScheduleAutoPush()
    }

    public func deleteCustomQuiz(_ id: String) {
        haptic(.warning)
        try? database.deleteCustomQuiz(profileId: activeProfileId, id: id)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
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
        markLocalMutationAndScheduleAutoPush()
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
        markLocalMutationAndScheduleAutoPush()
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
        markLocalMutationAndScheduleAutoPush()
        return res
    }

    // MARK: - Settings & Preferences

    public func setVoicePreset(_ preset: VoicePreset) {
        _ = try? database.updateProfile(activeProfileId, voicePreset: preset)
        voicePreset = preset
        markLocalMutationAndScheduleAutoPush()
    }

    public func setSRSMultiplier(_ mult: SRSMultiplier) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, srsMultiplier: mult)
        srsMultiplier = mult
        markLocalMutationAndScheduleAutoPush()
    }

    public func setVacationMode(_ on: Bool) {
        haptic(.medium)
        _ = try? database.updateProfile(activeProfileId, vacationMode: on)
        vacationMode = on
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    public func setHapticsEnabled(_ on: Bool) {
        _ = try? database.updateProfile(activeProfileId, hapticsEnabled: on)
        hapticsEnabled = on
        if on {
            HapticsService.trigger(.medium, enabled: true)
        }
        markLocalMutationAndScheduleAutoPush()
    }

    public func setTranslationLang(_ lang: TranslationLang) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, translationLang: lang)
        translationLang = lang
        markLocalMutationAndScheduleAutoPush()
    }

    public func setFuriganaOn(_ on: Bool) {
        haptic(.light)
        _ = try? database.updateProfile(activeProfileId, furiganaOn: on)
        furiganaOn = on
        markLocalMutationAndScheduleAutoPush()
    }

    public func setLearnerName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let next = trimmed.isEmpty ? "Kenji" : trimmed
        _ = try? database.updateProfile(activeProfileId, learnerName: next)
        learnerName = next
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    public func setDailyGoalMinutes(_ mins: Int) {
        haptic(.light)
        let clamped = min(240, max(5, mins))
        _ = try? database.updateProfile(activeProfileId, dailyGoalMinutes: clamped)
        dailyGoalMinutes = clamped
        markLocalMutationAndScheduleAutoPush()
    }

    public func setDailyXpGoal(_ goal: Int) {
        haptic(.light)
        let clamped = min(500, max(10, goal))
        _ = try? database.updateProfile(activeProfileId, dailyXpGoal: clamped)
        dailyXpGoal = clamped
        markLocalMutationAndScheduleAutoPush()
    }

    public func toggleTodayCheckin(dateIso: String? = nil) {
        haptic(.success)
        _ = try? database.toggleDailyCheckin(profileId: activeProfileId, dateIso: dateIso)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    // MARK: - Duolingo Stage Practice

    public func startStagePractice(_ stageId: String) {
        let trimmed = stageId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let stage = findStage(trimmed) {
            let levelStages = stages(for: stage.track, level: stage.level)
            if !isStageUnlocked(stage, in: levelStages) {
                haptic(.warning)
                showToast("Complete the previous stage to unlock this lesson.")
                return
            }
            if stage.track != activeTrack {
                setActiveTrack(stage.track)
            }
        }
        activeStageId = trimmed
        navigate(to: .stagePractice)
    }

    @discardableResult
    public func completeStagePractice(
        stage: LessonStage,
        reward: StageRewardResult,
        exerciseSummary: [StageExerciseSummary] = [],
        now: Date = Date()
    ) -> (record: StageCompletionRecord?, streakUpdate: StreakUpdateResult, autoUnlockedLevel: String?)? {
        guard let result = try? database.completeStagePractice(
            profileId: activeProfileId,
            stage: stage,
            reward: reward,
            exerciseSummary: exerciseSummary,
            now: now
        ) else {
            return nil
        }
        if reward.passed {
            haptic(.success)
        }
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
        return result
    }

    // MARK: - Notifications & Chat

    public func markAllNotificationsRead() {
        haptic(.light)
        try? database.markAllNotificationsRead(profileId: activeProfileId)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    public func markNotificationRead(_ id: String) {
        try? database.markNotificationRead(profileId: activeProfileId, id: id)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    public func dismissNotification(_ id: String) {
        haptic(.light)
        try? database.dismissNotification(profileId: activeProfileId, id: id)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    public func clearChatMessages(track: TrackKey? = nil) {
        haptic(.light)
        try? database.clearChatMessages(profileId: activeProfileId, track: track)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    // MARK: - XP & Reviews

    @discardableResult
    public func addXP(_ amount: Int, now: Date = Date()) -> StreakUpdateResult? {
        let res = try? database.addXP(profileId: activeProfileId, amount: amount, now: now)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
        return res
    }

    public func incrementReviewsCompleted() {
        try? database.incrementReviewsCompleted(profileId: activeProfileId)
        reloadFromDB()
        markLocalMutationAndScheduleAutoPush()
    }

    // MARK: - Export, Import & Reset

    private static let recognizedProfileKeys: Set<String> = [
        "learnerName", "activeTrack", "currentLevelByTrack", "xpEarned", "srsMultiplier",
        "dailyGoalMinutes", "streakDays", "isFreshStart", "completedStages", "xpToday",
        "dailyXpGoal", "lastStreakDate", "longestStreak", "streakFreezes",
    ]

    private static let recognizedBackupKeys: Set<String> = recognizedProfileKeys.union([
        "grammarProgress", "savedGrammarIds", "customFlashcards", "customNews", "customQuizzes",
        "customQuizSets", "studyHistory", "dailyCheckins", "weeklyCheckins", "notifications",
        "chatMessages", "readNewsIds", "quizAttempts", "listeningProgress", "practicedChars",
        "practicedCharDetails",
    ])

    private static func hasRecognizedBackupField(_ dict: [String: Any]) -> Bool {
        if !recognizedBackupKeys.isDisjoint(with: dict.keys) {
            return true
        }
        if let profile = dict["profile"] as? [String: Any],
           !recognizedProfileKeys.isDisjoint(with: profile.keys) {
            return true
        }
        return false
    }

    public func exportProgressJSON() -> String? {
        guard let payload = try? database.exportBackup(profileId: activeProfileId) else {
            return nil
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(payload) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    public func writeBackupFileURL() -> URL? {
        guard let json = exportProgressJSON() else { return nil }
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
            guard let rawObj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  Self.hasRecognizedBackupField(rawObj) else {
                return (false, "Invalid backup JSON: missing recognized backup fields.")
            }
            let payload = try JSONDecoder().decode(ProgressBackupPayload.self, from: data)
            let snap = try database.importBackup(profileId: activeProfileId, payload: payload)
            applySnapshot(snap)
            haptic(.success)
            markLocalMutationAndScheduleAutoPush(replace: true)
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
            StorageKey.apiAuthToken,
            StorageKey.elevenLabsAPIKey,
            StorageKey.elevenLabsVoiceId,
            StorageKey.elevenLabsModel,
            StorageKey.autoSyncEnabled,
            StorageKey.lastSyncedAt,
            StorageKey.hasPendingLocalChanges,
            StorageKey.pendingReplacePush,
        ]
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("bunpro_") && !preservedKeys.contains(key) {
            defaults.removeObject(forKey: key)
        }
        if let snap = try? database.resetProfile(activeProfileId) {
            applySnapshot(snap)
        }
        activeStageId = nil
        selectedGrammarId = defaultGrammarId(for: activeTrack)
        flashcardSourceMode = .deck
        autoPushTask?.cancel()
        autoPushTask = nil
        syncStatus = .offline
        lastSyncError = nil
        setPendingLocalChanges(false, for: activeProfileId)
        setPendingReplacePush(false, for: activeProfileId)
        setLastSyncedAt(nil, for: activeProfileId)
        markLocalMutationAndScheduleAutoPush(replace: true)
    }

    @discardableResult
    public func loadLocalSampleData() -> Bool {
        haptic(.success)
        guard let snap = try? database.seedLocalSampleData(profileId: activeProfileId) else {
            return false
        }
        applySnapshot(snap)
        selectedGrammarId = defaultGrammarId(for: activeTrack)
        flashcardSourceMode = .deck
        if aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            syncStatus = .offline
        }
        markLocalMutationAndScheduleAutoPush()
        return true
    }

    // MARK: - Optional Server Sync (SyncService)

    private func storedPendingLocalChanges(for profileId: String) -> Bool {
        let normalized = StorageKey.normalizedSyncProfileId(profileId)
        let key = StorageKey.pendingPushKey(for: normalized)
        if defaults.object(forKey: key) != nil {
            return defaults.bool(forKey: key)
        }
        return normalized == "default" ? defaults.bool(forKey: StorageKey.hasPendingLocalChanges) : false
    }

    private func storedPendingReplacePush(for profileId: String) -> Bool {
        let normalized = StorageKey.normalizedSyncProfileId(profileId)
        let key = StorageKey.pendingReplaceKey(for: normalized)
        if defaults.object(forKey: key) != nil {
            return defaults.bool(forKey: key)
        }
        return normalized == "default" ? defaults.bool(forKey: StorageKey.pendingReplacePush) : false
    }

    private func storedLastSyncedAt(for profileId: String) -> String? {
        let normalized = StorageKey.normalizedSyncProfileId(profileId)
        let key = StorageKey.lastSyncedAtKey(for: normalized)
        let raw: String?
        if defaults.object(forKey: key) != nil {
            raw = defaults.string(forKey: key)
        } else {
            raw = normalized == "default" ? defaults.string(forKey: StorageKey.lastSyncedAt) : nil
        }
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }

    private func setPendingLocalChanges(_ value: Bool, for profileId: String) {
        let normalized = StorageKey.normalizedSyncProfileId(profileId)
        defaults.set(value, forKey: StorageKey.pendingPushKey(for: normalized))
        if StorageKey.normalizedSyncProfileId(activeProfileId) == normalized {
            hasPendingLocalChanges = value
        }
    }

    private func setPendingReplacePush(_ value: Bool, for profileId: String) {
        let normalized = StorageKey.normalizedSyncProfileId(profileId)
        defaults.set(value, forKey: StorageKey.pendingReplaceKey(for: normalized))
        if StorageKey.normalizedSyncProfileId(activeProfileId) == normalized {
            pendingReplacePush = value
        }
    }

    private func setLastSyncedAt(_ value: String?, for profileId: String) {
        let normalized = StorageKey.normalizedSyncProfileId(profileId)
        let key = StorageKey.lastSyncedAtKey(for: normalized)
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        let clean = (trimmed?.isEmpty == false) ? trimmed : nil
        if let clean = clean {
            defaults.set(clean, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
            if normalized == "default" {
                defaults.removeObject(forKey: StorageKey.lastSyncedAt)
            }
        }
        if StorageKey.normalizedSyncProfileId(activeProfileId) == normalized {
            lastSyncedAt = clean
        }
    }

    private func loadSyncFlags(for profileId: String) {
        hasPendingLocalChanges = storedPendingLocalChanges(for: profileId)
        pendingReplacePush = storedPendingReplacePush(for: profileId)
        lastSyncedAt = storedLastSyncedAt(for: profileId)
    }

    private func mutationVersion(for profileId: String) -> Int {
        mutationVersionByProfile[StorageKey.normalizedSyncProfileId(profileId)] ?? 0
    }

    private func bumpMutationVersion(for profileId: String) {
        let key = StorageKey.normalizedSyncProfileId(profileId)
        mutationVersionByProfile[key] = (mutationVersionByProfile[key] ?? 0) &+ 1
    }

    private func replaceVersion(for profileId: String) -> Int {
        replaceVersionByProfile[StorageKey.normalizedSyncProfileId(profileId)] ?? 0
    }

    private func bumpReplaceVersion(for profileId: String) {
        let key = StorageKey.normalizedSyncProfileId(profileId)
        replaceVersionByProfile[key] = (replaceVersionByProfile[key] ?? 0) &+ 1
    }

    private func pushSeq(for profileId: String) -> Int {
        (pushSeqByProfile[StorageKey.normalizedSyncProfileId(profileId)] ?? 0) &+ serverConfigSeq
    }

    @discardableResult
    private func bumpPushSeq(for profileId: String) -> Int {
        let key = StorageKey.normalizedSyncProfileId(profileId)
        pushSeqByProfile[key] = (pushSeqByProfile[key] ?? 0) &+ 1
        return pushSeq(for: profileId)
    }

    private func activateProfileSyncState(for profileId: String) {
        autoPushTask?.cancel()
        autoPushTask = nil
        activeProfileId = profileId
        defaults.set(profileId, forKey: StorageKey.activeProfileId)
        loadSyncFlags(for: profileId)
        lastSyncError = nil
        let hasServer = !aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        syncStatus = (hasServer && lastSyncedAt != nil) ? .synced : .offline
    }

    func syncFlagsForTesting(profileId: String) -> (hasPendingLocalChanges: Bool, pendingReplacePush: Bool, lastSyncedAt: String?) {
        (
            hasPendingLocalChanges: storedPendingLocalChanges(for: profileId),
            pendingReplacePush: storedPendingReplacePush(for: profileId),
            lastSyncedAt: storedLastSyncedAt(for: profileId)
        )
    }

    var activeSyncFlagsForTesting: (hasPendingLocalChanges: Bool, pendingReplacePush: Bool) {
        (hasPendingLocalChanges: hasPendingLocalChanges, pendingReplacePush: pendingReplacePush)
    }

    private func markLocalMutationAndScheduleAutoPush(replace: Bool = false) {
        guard !isHydrating else { return }
        let targetProfileId = activeProfileId
        bumpMutationVersion(for: targetProfileId)
        setPendingLocalChanges(true, for: targetProfileId)
        if replace {
            bumpReplaceVersion(for: targetProfileId)
            bumpPushSeq(for: targetProfileId)
            setPendingReplacePush(true, for: targetProfileId)
        }
        let trimmed = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, autoSyncEnabled else {
            if replace && syncStatus == .syncing {
                syncStatus = .offline
            }
            return
        }
        autoPushTask?.cancel()
        autoPushTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled, let self = self, self.activeProfileId == targetProfileId else { return }
            guard self.hasPendingLocalChanges || self.pendingReplacePush else { return }
            guard self.pendingReplacePush
                || !self.isEffectivelyEmptyLocalState()
                || self.storedLastSyncedAt(for: targetProfileId) != nil else {
                return
            }
            _ = await self.pushToServer(replace: self.pendingReplacePush)
        }
    }

    public func updateHealthResult(_ result: BackendHealthResult?) {
        lastHealthResult = result
    }

    public func applySyncedCurriculum(_ bundle: CurriculumBundle, sourceOverride: String? = nil) {
        syncedCurriculum = bundle
        curriculumSource = sourceOverride ?? bundle.source ?? "mongodb"
        curriculumUpdatedAt = bundle.updatedAt.isEmpty ? nil : bundle.updatedAt
        if let encoded = try? JSONEncoder().encode(bundle) {
            defaults.set(encoded, forKey: StorageKey.cachedCurriculum)
        }
        let currentTrackMatches = curriculumGrammarPoints.first(where: { $0.id == selectedGrammarId })?.track == activeTrack
        if !currentTrackMatches {
            selectedGrammarId = defaultGrammarId(for: activeTrack)
        }
    }

    private func isEffectivelyEmptyLocalState() -> Bool {
        let hasCustomQuizzes = customQuizzes.values.contains(where: { !$0.isEmpty })
        return isFreshStart
            && xpEarned == 0
            && reviewsCompletedToday == 0
            && streakDays == 0
            && savedGrammarIds.isEmpty
            && grammarProgress.isEmpty
            && completedStages.isEmpty
            && customFlashcards.isEmpty
            && customNews.isEmpty
            && !hasCustomQuizzes
            && customQuizSets.isEmpty
            && readNewsIds.isEmpty
            && quizAttempts.isEmpty
            && practicedChars.isEmpty
            && practicedCharDetails.isEmpty
            && listeningProgress.isEmpty
            && studyHistory.isEmpty
            && dailyCheckins.isEmpty
    }

    private func hasRemoteProgressData(_ remote: ProgressBackupPayload) -> Bool {
        let hasCustomQuizzes = remote.customQuizzes.values.contains(where: { !$0.isEmpty })
        return !(remote.isFreshStart ?? true)
            || remote.xpEarned > 0
            || remote.reviewsCompletedToday > 0
            || remote.streakDays > 0
            || !remote.savedGrammarIds.isEmpty
            || !remote.grammarProgress.isEmpty
            || !(remote.completedStages ?? [:]).isEmpty
            || !remote.customFlashcards.isEmpty
            || !remote.customNews.isEmpty
            || hasCustomQuizzes
            || !(remote.customQuizSets ?? []).isEmpty
            || !remote.readNewsIds.isEmpty
            || !remote.quizAttempts.isEmpty
            || !remote.practicedChars.isEmpty
            || !remote.practicedCharDetails.isEmpty
            || !remote.listeningProgress.isEmpty
            || !remote.studyHistory.isEmpty
            || !remote.dailyCheckins.isEmpty
    }

    @MainActor
    @discardableResult
    public func checkBackendHealth() async -> Bool {
        let targetURL = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let result = await SyncService.checkHealth(serverURL: targetURL)
        guard aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines) == targetURL else {
            return false
        }
        lastHealthResult = result
        if result.ok && result.db != "disconnected" {
            syncStatus = .synced
            lastSyncError = nil
            return true
        } else if result.ok && result.db == "disconnected" {
            syncStatus = .offline
            lastSyncError = result.errorMessage ?? "MongoDB disconnected on server."
            return false
        } else {
            syncStatus = .offline
            lastSyncError = result.errorMessage
            return false
        }
    }

    @MainActor
    @discardableResult
    public func fetchCurriculumFromServer() async -> Bool {
        let trimmed = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return false
        }
        let token = apiAuthToken
        isSyncingCurriculum = true
        defer { isSyncingCurriculum = false }
        let res = await SyncService.fetchCurriculum(serverURL: trimmed, authToken: token)
        guard aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines) == trimmed else {
            return false
        }
        if res.ok, let bundle = res.bundle {
            applySyncedCurriculum(bundle)
            return true
        }
        if let err = res.errorMessage, !err.isEmpty {
            lastSyncError = err
        }
        return false
    }

    @MainActor
    @discardableResult
    public func pushToServer(replace: Bool = false) async -> Bool {
        let trimmed = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            syncStatus = .offline
            lastSyncError = "Server URL not configured."
            return false
        }
        let targetProfileId = activeProfileId
        let shouldReplace = replace || storedPendingReplacePush(for: targetProfileId)
        let baseUpdatedAt = shouldReplace ? nil : storedLastSyncedAt(for: targetProfileId)
        if !shouldReplace && isEffectivelyEmptyLocalState() && baseUpdatedAt == nil {
            syncStatus = .offline
            lastSyncError = "Local profile is empty. Sync or pull from server first."
            return false
        }
        guard let payload = try? database.exportBackup(profileId: targetProfileId) else {
            syncStatus = .offline
            return false
        }
        let versionBeforePush = mutationVersion(for: targetProfileId)
        let replaceVersionBeforePush = replaceVersion(for: targetProfileId)
        let requestSeq = bumpPushSeq(for: targetProfileId)
        syncStatus = .syncing
        let res = await SyncService.pushBackup(
            serverURL: trimmed,
            profileId: targetProfileId,
            payload: payload,
            authToken: apiAuthToken,
            replace: shouldReplace,
            baseUpdatedAt: baseUpdatedAt
        )
        guard pushSeq(for: targetProfileId) == requestSeq else {
            return res.ok
        }
        let sameProfile = activeProfileId == targetProfileId
        if res.ok {
            bumpPushSeq(for: targetProfileId)
            let stamp = res.importedBootstrap?.updatedAt ?? SRSEngine.formatISO8601(Date())
            let mutationUnchanged = mutationVersion(for: targetProfileId) == versionBeforePush
            let replaceUnchanged = replaceVersion(for: targetProfileId) == replaceVersionBeforePush
            let hasServer = !aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if shouldReplace {
                if replaceUnchanged {
                    setPendingReplacePush(false, for: targetProfileId)
                    setLastSyncedAt(stamp, for: targetProfileId)
                }
                setPendingLocalChanges(!mutationUnchanged, for: targetProfileId)
                if sameProfile {
                    syncStatus = (mutationUnchanged || (hasServer && lastSyncedAt != nil)) ? .synced : .offline
                    lastSyncError = nil
                }
                return true
            }
            if sameProfile && mutationUnchanged {
                var didApplyServerSnapshot = true
                if let bootstrap = res.importedBootstrap {
                    if let snap = try? database.importBackup(profileId: targetProfileId, payload: bootstrap) {
                        applySnapshot(snap)
                    } else {
                        didApplyServerSnapshot = false
                    }
                }
                if didApplyServerSnapshot {
                    setPendingLocalChanges(false, for: targetProfileId)
                    setPendingReplacePush(false, for: targetProfileId)
                    setLastSyncedAt(stamp, for: targetProfileId)
                    syncStatus = .synced
                    lastSyncError = nil
                } else {
                    setPendingLocalChanges(true, for: targetProfileId)
                    syncStatus = .offline
                    lastSyncError = "Failed to save synced backup locally."
                    return false
                }
            } else {
                // Keep prior lastSyncedAt so the next push does not send a base timestamp from an unapplied server merge.
                setPendingLocalChanges(true, for: targetProfileId)
                if sameProfile {
                    syncStatus = (hasServer && lastSyncedAt != nil) ? .synced : .offline
                    lastSyncError = nil
                }
            }
            return true
        } else {
            if shouldReplace {
                setPendingReplacePush(true, for: targetProfileId)
            }
            setPendingLocalChanges(true, for: targetProfileId)
            if sameProfile {
                syncStatus = .offline
                lastSyncError = res.errorMessage
            }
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
        let targetProfileId = activeProfileId
        let seqBeforePull = pushSeq(for: targetProfileId)
        syncStatus = .syncing
        let res = await SyncService.pullBootstrap(serverURL: trimmed, profileId: targetProfileId, authToken: apiAuthToken)
        guard activeProfileId == targetProfileId, pushSeq(for: targetProfileId) == seqBeforePull else {
            return false
        }
        if res.ok, let payload = res.payload,
           let snap = try? database.importBackup(profileId: targetProfileId, payload: payload) {
            autoPushTask?.cancel()
            autoPushTask = nil
            bumpMutationVersion(for: targetProfileId)
            bumpReplaceVersion(for: targetProfileId)
            bumpPushSeq(for: targetProfileId)
            applySnapshot(snap)
            setPendingLocalChanges(false, for: targetProfileId)
            setPendingReplacePush(false, for: targetProfileId)
            let stamp = payload.updatedAt ?? SRSEngine.formatISO8601(Date())
            setLastSyncedAt(stamp, for: targetProfileId)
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
        let trimmed = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            syncStatus = .offline
            lastSyncError = "Server URL not configured."
            return false
        }
        let targetProfileId = activeProfileId
        let seqBeforePull = pushSeq(for: targetProfileId)
        let token = apiAuthToken
        syncStatus = .syncing

        let health = await SyncService.checkHealth(serverURL: trimmed)
        guard activeProfileId == targetProfileId, pushSeq(for: targetProfileId) == seqBeforePull else {
            return false
        }
        lastHealthResult = health

        if health.ok {
            _ = await fetchCurriculumFromServer()
            guard activeProfileId == targetProfileId, pushSeq(for: targetProfileId) == seqBeforePull else {
                return false
            }
        }

        guard health.ok else {
            syncStatus = .offline
            lastSyncError = health.errorMessage
            return false
        }
        if health.db == "disconnected" {
            syncStatus = .offline
            lastSyncError = health.errorMessage ?? "MongoDB disconnected on server."
            return false
        }

        let pullRes = await SyncService.pullBootstrap(serverURL: trimmed, profileId: targetProfileId, authToken: token)
        guard activeProfileId == targetProfileId, pushSeq(for: targetProfileId) == seqBeforePull else {
            return false
        }
        guard pullRes.ok, let remote = pullRes.payload else {
            syncStatus = .offline
            lastSyncError = pullRes.errorMessage
            return false
        }

        let trimmedRemoteUpdated = remote.updatedAt?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasMatchingBase: Bool
        if let localSynced = lastSyncedAt, let remoteUpd = trimmedRemoteUpdated, !remoteUpd.isEmpty {
            hasMatchingBase = localSynced == remoteUpd
        } else {
            hasMatchingBase = false
        }
        let allowEmptyBaseDelete = hasPendingLocalChanges && hasMatchingBase

        let isRemoteNewer: Bool
        if let remoteUpdated = remote.updatedAt ?? (remote.exportedAt.isEmpty ? nil : remote.exportedAt),
           let localSynced = lastSyncedAt {
            if let rDate = SRSEngine.parseISO8601(remoteUpdated),
               let lDate = SRSEngine.parseISO8601(localSynced) {
                isRemoteNewer = rDate > lDate
            } else {
                isRemoteNewer = remoteUpdated > localSynced
            }
        } else {
            isRemoteNewer = false
        }

        let shouldPullRemote: Bool
        if !pendingReplacePush && isEffectivelyEmptyLocalState() && !allowEmptyBaseDelete && hasRemoteProgressData(remote) {
            shouldPullRemote = true
        } else if lastSyncedAt == nil && !hasPendingLocalChanges && hasRemoteProgressData(remote) {
            shouldPullRemote = true
        } else if !hasPendingLocalChanges && isRemoteNewer {
            shouldPullRemote = true
        } else {
            shouldPullRemote = false
        }

        if shouldPullRemote {
            guard let snap = try? database.importBackup(profileId: targetProfileId, payload: remote) else {
                syncStatus = .offline
                lastSyncError = "Failed to save remote backup locally."
                return false
            }
            autoPushTask?.cancel()
            autoPushTask = nil
            bumpMutationVersion(for: targetProfileId)
            bumpReplaceVersion(for: targetProfileId)
            bumpPushSeq(for: targetProfileId)
            applySnapshot(snap)
            setPendingLocalChanges(false, for: targetProfileId)
            setPendingReplacePush(false, for: targetProfileId)
            let stamp = remote.updatedAt ?? SRSEngine.formatISO8601(Date())
            setLastSyncedAt(stamp, for: targetProfileId)
            syncStatus = .synced
            lastSyncError = nil
            return true
        }

        if !pendingReplacePush && ((isEffectivelyEmptyLocalState() && !allowEmptyBaseDelete) || (!hasPendingLocalChanges && lastSyncedAt != nil)) {
            if let remoteUpdated = trimmedRemoteUpdated, !remoteUpdated.isEmpty {
                setLastSyncedAt(remoteUpdated, for: targetProfileId)
            }
            syncStatus = .synced
            lastSyncError = nil
            return true
        }

        return await pushToServer(replace: pendingReplacePush)
    }

    @MainActor
    public func performLaunchSyncIfNeeded() async {
        guard !didRunLaunchSync else { return }
        didRunLaunchSync = true
        let trimmed = aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, autoSyncEnabled else { return }
        _ = await syncWithServer()
    }
}
