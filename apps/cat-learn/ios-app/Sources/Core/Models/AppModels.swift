// Port of src/types.ts, src/context/AppContext.tsx, src/utils/srsEngine.ts, src/db/types.ts
// Evidence: apps/Cat-learn/src/types.ts, apps/Cat-learn/src/context/AppContext.tsx, apps/Cat-learn/src/db/types.ts

import Foundation

public enum TrackKey: String, Codable, CaseIterable, Identifiable, Sendable {
    case jlpt
    case toeic
    case hsk
    case topik

    public var id: String { rawValue }
}

public enum RouteId: String, Codable, CaseIterable, Identifiable, Sendable {
    case review
    case stats
    case profile
    case settings
    case srsSession = "srs-session"
    case flashcards
    case tests
    case dailyNews = "daily-news"
    case kanjiVocab = "kanji-vocab"
    case listening
    case aiStudio = "ai-studio"
    case grammarList = "grammar-list"
    case grammarPoint = "grammar-point"
    case saved
    case notifications

    public var id: String { rawValue }

    // Evidence: src/context/AppContext.tsx PRIMARY_TAB_ROUTES (L57)
    public var isPrimaryTab: Bool {
        switch self {
        case .review, .stats, .profile, .settings:
            return true
        default:
            return false
        }
    }

    // Evidence: src/App.tsx BOTTOM_NAV_ROUTES (L21-27)
    public var showsBottomNav: Bool {
        switch self {
        case .review, .stats, .profile, .settings, .grammarPoint:
            return true
        default:
            return false
        }
    }

    // Evidence: src/context/AppContext.tsx ROUTE_TITLES (L59-75)
    public var routeTitle: String {
        switch self {
        case .review: return "Review"
        case .stats: return "Stats"
        case .profile: return "Profile"
        case .settings: return "Settings"
        case .srsSession: return "SRS Session"
        case .flashcards: return "Flashcards"
        case .tests: return "Tests"
        case .dailyNews: return "Daily News"
        case .kanjiVocab: return "Writing"
        case .listening: return "Listening"
        case .aiStudio: return "AI Tutor"
        case .grammarList: return "Deck"
        case .grammarPoint: return "Grammar"
        case .saved: return "Saved"
        case .notifications: return "Inbox"
        }
    }
}

public enum NavDirection: String, Codable, Sendable {
    case push
    case pop
    case tab
}

public enum SyncStatus: String, Codable, Equatable, Sendable {
    case loading
    case synced
    case syncing
    case offline
}

public enum VoicePreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case keiko
    case kenji
    case haruka

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .keiko: return "Keiko"
        case .kenji: return "Kenji"
        case .haruka: return "Haruka"
        }
    }

    public var detailedLabel: String {
        switch self {
        case .keiko: return "Keiko (Natural Female · Built-in)"
        case .kenji: return "Kenji (Calm Male · Built-in)"
        case .haruka: return "Haruka (Slow Clear · Built-in)"
        }
    }
}

public enum SRSRating: String, Codable, CaseIterable, Sendable {
    case again = "Again"
    case hard = "Hard"
    case good = "Good"
    case easy = "Easy"
}

public enum SRSMultiplier: String, Codable, CaseIterable, Identifiable, Sendable {
    case slow = "0.75x"
    case standard = "1.0x"
    case fast = "1.25x"
    case rapid = "1.5x"

    public var id: String { rawValue }

    public var numericValue: Double {
        switch self {
        case .slow: return 0.75
        case .standard: return 1.0
        case .fast: return 1.25
        case .rapid: return 1.5
        }
    }

    public var badgeLabel: String {
        self == .standard ? "Standard (1.0x)" : rawValue
    }
}

public enum TranslationLang: String, Codable, CaseIterable, Identifiable, Sendable {
    case english = "English"
    case vietnamese = "Vietnamese"
    case japanese = "Japanese"

    public var id: String { rawValue }
}

public enum FlashcardSourceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case deck
    case saved
    case custom

    public var id: String { rawValue }
}

public enum HapticStyle: String, Sendable {
    case selection
    case light
    case medium
    case success
    case warning
    case error
}

public enum GrammarStatus: String, Codable, Equatable, Sendable {
    case pending
    case mastered
}

public struct TrackMeta: Equatable, Sendable {
    public let key: TrackKey
    public let shortName: String
    public let nativeLabel: String
    public let levelBadge: String
    public let themeName: String
    public let swatchHex: String
    public let langCode: String
    public let reviewSubtitle: String
    public let pendingHeading: String
    // Deprecated hardcoded demo metrics — use AppStore.trackStats instead.
    public let pendingCount: Int
    public let masteredCount: Int
    public let deckTitle: String
    public let deckLearnedSummary: String
    public let deckPct: String
    public let newsCardSub: String
    public let kvTitle: String
    public let kvSub: String
    public let kvBadge: String
    public let kvTabLabel: String
    public let listenCardSub: String
    public let statsPathLabel: String
    public let statsPathTitle: String
    public let statsLearned: String
    public let statsPassed: String
    public let statsPending: String
    public let dailyTestTitle: String
    public let dailyTestDesc: String
    public let srsSessionTitle: String
    public let srsInputLabel: String
    public let aiTrackName: String
    public let aiLevels: [String]
    public let aiDefaultLevel: String
    public let aiPromptChips: [String]

    public init(
        key: TrackKey,
        shortName: String,
        nativeLabel: String,
        levelBadge: String,
        themeName: String,
        swatchHex: String,
        langCode: String,
        reviewSubtitle: String,
        pendingHeading: String,
        pendingCount: Int = 0,
        masteredCount: Int = 0,
        deckTitle: String,
        deckLearnedSummary: String = "",
        deckPct: String = "0.0%",
        newsCardSub: String,
        kvTitle: String,
        kvSub: String,
        kvBadge: String,
        kvTabLabel: String,
        listenCardSub: String,
        statsPathLabel: String,
        statsPathTitle: String,
        statsLearned: String = "",
        statsPassed: String = "0",
        statsPending: String = "0",
        dailyTestTitle: String,
        dailyTestDesc: String,
        srsSessionTitle: String,
        srsInputLabel: String,
        aiTrackName: String,
        aiLevels: [String],
        aiDefaultLevel: String,
        aiPromptChips: [String]
    ) {
        self.key = key
        self.shortName = shortName
        self.nativeLabel = nativeLabel
        self.levelBadge = levelBadge
        self.themeName = themeName
        self.swatchHex = swatchHex
        self.langCode = langCode
        self.reviewSubtitle = reviewSubtitle
        self.pendingHeading = pendingHeading
        self.pendingCount = pendingCount
        self.masteredCount = masteredCount
        self.deckTitle = deckTitle
        self.deckLearnedSummary = deckLearnedSummary
        self.deckPct = deckPct
        self.newsCardSub = newsCardSub
        self.kvTitle = kvTitle
        self.kvSub = kvSub
        self.kvBadge = kvBadge
        self.kvTabLabel = kvTabLabel
        self.listenCardSub = listenCardSub
        self.statsPathLabel = statsPathLabel
        self.statsPathTitle = statsPathTitle
        self.statsLearned = statsLearned
        self.statsPassed = statsPassed
        self.statsPending = statsPending
        self.dailyTestTitle = dailyTestTitle
        self.dailyTestDesc = dailyTestDesc
        self.srsSessionTitle = srsSessionTitle
        self.srsInputLabel = srsInputLabel
        self.aiTrackName = aiTrackName
        self.aiLevels = aiLevels
        self.aiDefaultLevel = aiDefaultLevel
        self.aiPromptChips = aiPromptChips
    }
}

public struct GrammarPointItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let track: TrackKey
    public let title: String
    public let badge: String
    public let level: String
    public let pos: String
    public var srsStage: String
    public var srsStageNum: Int
    public var score: Int
    public var status: GrammarStatus
    public let nuance: String
    public let formality: String
    public let usage: String
    public let construction: String
    public let examples: [String]
    public let meaningShort: String
    public var reviewsCount: Int
    public var correctCount: Int?
    public var dueAt: String?
    public var retention: String

    public init(
        id: String,
        track: TrackKey,
        title: String,
        badge: String,
        level: String,
        pos: String,
        srsStage: String,
        srsStageNum: Int,
        score: Int,
        status: GrammarStatus,
        nuance: String,
        formality: String,
        usage: String,
        construction: String,
        examples: [String],
        meaningShort: String,
        reviewsCount: Int,
        correctCount: Int? = nil,
        dueAt: String? = nil,
        retention: String
    ) {
        self.id = id
        self.track = track
        self.title = title
        self.badge = badge
        self.level = level
        self.pos = pos
        self.srsStage = srsStage
        self.srsStageNum = srsStageNum
        self.score = score
        self.status = status
        self.nuance = nuance
        self.formality = formality
        self.usage = usage
        self.construction = construction
        self.examples = examples
        self.meaningShort = meaningShort
        self.reviewsCount = reviewsCount
        self.correctCount = correctCount
        self.dueAt = dueAt
        self.retention = retention
    }
}

public struct FlashcardItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let track: TrackKey
    public let lang: String
    public let stage: String
    public let pattern: String
    public let pos: String
    public let meaning: String
    public let nuance: String
    public let jp: String
    public let en: String
    public var isCustom: Bool?
    public var srsStageNum: Int?
    public var reviewsCount: Int?
    public var correctCount: Int?
    public var lastReviewedAt: String?
    public var dueAt: String?

    public init(
        id: String,
        track: TrackKey,
        lang: String,
        stage: String,
        pattern: String,
        pos: String,
        meaning: String,
        nuance: String,
        jp: String,
        en: String,
        isCustom: Bool? = nil,
        srsStageNum: Int? = nil,
        reviewsCount: Int? = nil,
        correctCount: Int? = nil,
        lastReviewedAt: String? = nil,
        dueAt: String? = nil
    ) {
        self.id = id
        self.track = track
        self.lang = lang
        self.stage = stage
        self.pattern = pattern
        self.pos = pos
        self.meaning = meaning
        self.nuance = nuance
        self.jp = jp
        self.en = en
        self.isCustom = isCustom
        self.srsStageNum = srsStageNum
        self.reviewsCount = reviewsCount
        self.correctCount = correctCount
        self.lastReviewedAt = lastReviewedAt
        self.dueAt = dueAt
    }
}

public struct FlashcardProgressEntry: Codable, Equatable, Sendable {
    public let srsStageNum: Int
    public let reviewsCount: Int
    public let correctCount: Int
    public let lastReviewedAt: String
    public let dueAt: String
    public let nextDueLabel: String

    public init(
        srsStageNum: Int,
        reviewsCount: Int,
        correctCount: Int,
        lastReviewedAt: String,
        dueAt: String,
        nextDueLabel: String
    ) {
        self.srsStageNum = srsStageNum
        self.reviewsCount = reviewsCount
        self.correctCount = correctCount
        self.lastReviewedAt = lastReviewedAt
        self.dueAt = dueAt
        self.nextDueLabel = nextDueLabel
    }
}

public struct SRSPromptItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let grammarId: String
    public let stage: String
    public let before: String
    public let blank: String
    public let after: String
    public let en: String
    public let hint: String
    public let speech: String

    public init(
        id: String,
        grammarId: String,
        stage: String,
        before: String,
        blank: String,
        after: String,
        en: String,
        hint: String,
        speech: String
    ) {
        self.id = id
        self.grammarId = grammarId
        self.stage = stage
        self.before = before
        self.blank = blank
        self.after = after
        self.en = en
        self.hint = hint
        self.speech = speech
    }
}

public struct QuizQuestion: Identifiable, Codable, Equatable, Sendable {
    public var id: String { "\(cat)-\(prompt)-\(answer)" }
    public let cat: String
    public let prompt: String
    public let en: String
    public let options: [String]
    public let answer: Int

    enum CodingKeys: String, CodingKey {
        case cat, prompt, en, options, answer
    }

    public init(cat: String, prompt: String, en: String, options: [String], answer: Int) {
        self.cat = cat
        self.prompt = prompt
        self.en = en
        self.options = options
        self.answer = answer
    }
}

public struct SectionQuizzes: Equatable, Sendable {
    public let verbs: [QuizQuestion]
    public let particles: [QuizQuestion]
    public let nuance: [QuizQuestion]

    public init(
        verbs: [QuizQuestion] = [],
        particles: [QuizQuestion] = [],
        nuance: [QuizQuestion] = []
    ) {
        self.verbs = verbs
        self.particles = particles
        self.nuance = nuance
    }
}

public struct TrackQuizzes: Equatable, Sendable {
    public let daily: [QuizQuestion]
    public let mini: [QuizQuestion]
    public let sectionQuizzes: SectionQuizzes

    public init(
        daily: [QuizQuestion],
        mini: [QuizQuestion],
        sectionQuizzes: SectionQuizzes = SectionQuizzes()
    ) {
        self.daily = daily
        self.mini = mini
        self.sectionQuizzes = sectionQuizzes
    }
}

public struct CustomQuizSet: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let track: TrackKey
    public let title: String
    public let questions: [QuizQuestion]
    public let createdAt: String

    public init(id: String, track: TrackKey, title: String, questions: [QuizQuestion], createdAt: String) {
        self.id = id
        self.track = track
        self.title = title
        self.questions = questions
        self.createdAt = createdAt
    }
}

public struct QuizAttempt: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let track: TrackKey
    public let quizKey: String
    public let title: String
    public let score: Int
    public let total: Int
    public let pct: Int
    public let durationSec: Int
    public let completedAt: String

    public init(
        id: String,
        track: TrackKey,
        quizKey: String,
        title: String,
        score: Int,
        total: Int,
        pct: Int,
        durationSec: Int,
        completedAt: String
    ) {
        self.id = id
        self.track = track
        self.quizKey = quizKey
        self.title = title
        self.score = score
        self.total = total
        self.pct = pct
        self.durationSec = durationSec
        self.completedAt = completedAt
    }
}

public struct QuizBestScore: Codable, Equatable, Sendable {
    public var bestPct: Int
    public var bestScore: Int
    public var total: Int
    public var attempts: Int

    public init(bestPct: Int, bestScore: Int, total: Int, attempts: Int) {
        self.bestPct = bestPct
        self.bestScore = bestScore
        self.total = total
        self.attempts = attempts
    }
}

public struct NewsDictWord: Codable, Equatable, Hashable, Sendable {
    public let word: String
    public let reading: String
    public let meaning: String

    public init(word: String, reading: String, meaning: String) {
        self.word = word
        self.reading = reading
        self.meaning = meaning
    }
}

public struct NewsSegment: Identifiable, Codable, Equatable, Hashable, Sendable {
    public var id: String { "\(text)-\(ruby ?? "")-\(grammarId ?? "")-\(dictWord?.word ?? "")" }
    public let text: String
    public let ruby: String?
    public let dictWord: NewsDictWord?
    public let grammarId: String?

    enum CodingKeys: String, CodingKey {
        case text, ruby, dictWord, grammarId
    }

    public init(text: String, ruby: String? = nil, dictWord: NewsDictWord? = nil, grammarId: String? = nil) {
        self.text = text
        self.ruby = ruby
        self.dictWord = dictWord
        self.grammarId = grammarId
    }
}

public struct NewsArticle: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let track: TrackKey
    public let lang: String
    public let badge: String
    public let date: String
    public let readTime: String
    public let titleSegments: [NewsSegment]
    public let paragraphs: [[NewsSegment]]
    public let translation: String
    public let speech: String
    public let grammarIds: [String]
    public var isCustom: Bool?

    enum CodingKeys: String, CodingKey {
        case id, track, lang, badge, date, readTime, titleSegments, paragraphs, translation, speech, grammarIds, isCustom
    }

    public init(
        id: String,
        track: TrackKey,
        lang: String,
        badge: String,
        date: String,
        readTime: String,
        titleSegments: [NewsSegment],
        paragraphs: [[NewsSegment]],
        translation: String,
        speech: String,
        grammarIds: [String],
        isCustom: Bool? = nil
    ) {
        self.id = id
        self.track = track
        self.lang = lang
        self.badge = badge
        self.date = date
        self.readTime = readTime
        self.titleSegments = titleSegments
        self.paragraphs = paragraphs
        self.translation = translation
        self.speech = speech
        self.grammarIds = grammarIds
        self.isCustom = isCustom
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        track = (try? c.decode(TrackKey.self, forKey: .track)) ?? .jlpt
        lang = (try? c.decode(String.self, forKey: .lang)) ?? "ja-JP"
        badge = (try? c.decode(String.self, forKey: .badge)) ?? "AI Read"
        date = (try? c.decode(String.self, forKey: .date)) ?? "Just now"
        readTime = (try? c.decode(String.self, forKey: .readTime)) ?? "2 min"
        titleSegments = (try? c.decode([NewsSegment].self, forKey: .titleSegments)) ?? []
        paragraphs = (try? c.decode([[NewsSegment]].self, forKey: .paragraphs)) ?? []
        translation = (try? c.decode(String.self, forKey: .translation)) ?? ""
        speech = (try? c.decode(String.self, forKey: .speech)) ?? ""
        grammarIds = (try? c.decode([String].self, forKey: .grammarIds)) ?? []
        isCustom = try c.decodeIfPresent(Bool.self, forKey: .isCustom)
    }
}

public struct CharPracticeItem: Identifiable, Codable, Equatable, Sendable {
    public var id: String { ch }
    public let ch: String
    public let meaning: String
    public let readings: String
    public let speak: String
}

public struct PracticedCharEntry: Identifiable, Codable, Equatable, Sendable {
    public var id: String { charKey }
    public let track: TrackKey
    public let charKey: String
    public let strokeCount: Int
    public let practicedAt: String

    enum CodingKeys: String, CodingKey {
        case track, charKey, strokeCount, practicedAt
    }

    public init(track: TrackKey, charKey: String, strokeCount: Int, practicedAt: String) {
        self.track = track
        self.charKey = charKey
        self.strokeCount = strokeCount
        self.practicedAt = practicedAt
    }
}

public struct VocabItem: Identifiable, Codable, Equatable, Sendable {
    public var id: String { raw }
    public let word: String
    public let sub: String
    public let speak: String
    public let raw: String
    public let reading: String
    public let meaning: String
}

public struct TrackKanjiVocab: Equatable, Sendable {
    public let chars: [CharPracticeItem]
    public let vocab: [VocabItem]
}

public struct ListeningOption: Identifiable, Codable, Equatable, Sendable {
    public var id: String { text }
    public let text: String
    public let ok: Bool
}

public struct ListeningExercise: Identifiable, Codable, Equatable, Sendable {
    public var id: String { badge }
    public let badge: String
    public let topic: String
    public let native: String
    public let trans: String
    public let speech: String
    public let q: String
    public let opts: [ListeningOption]
    public let shadow: String
}

public struct ListeningProgress: Identifiable, Codable, Equatable, Sendable {
    public var id: String { episodeId }
    public let track: TrackKey
    public let episodeId: String
    public var comprehensionPassed: Bool
    public var selectedAnswer: Int?
    public var bestShadowScore: Int
    public var attemptsCount: Int
    public var updatedAt: String

    enum CodingKeys: String, CodingKey {
        case track, episodeId, comprehensionPassed, selectedAnswer, bestShadowScore, attemptsCount, updatedAt
    }

    public init(
        track: TrackKey,
        episodeId: String,
        comprehensionPassed: Bool,
        selectedAnswer: Int? = nil,
        bestShadowScore: Int = 0,
        attemptsCount: Int = 1,
        updatedAt: String
    ) {
        self.track = track
        self.episodeId = episodeId
        self.comprehensionPassed = comprehensionPassed
        self.selectedAnswer = selectedAnswer
        self.bestShadowScore = bestShadowScore
        self.attemptsCount = attemptsCount
        self.updatedAt = updatedAt
    }
}

public struct DailyCheckin: Identifiable, Codable, Equatable, Sendable {
    public var id: String { dateIso }
    public let dateIso: String
    public var completedMinutes: Int
    public var reviewsCount: Int

    enum CodingKeys: String, CodingKey {
        case dateIso, completedMinutes, reviewsCount
    }

    public init(dateIso: String, completedMinutes: Int, reviewsCount: Int) {
        self.dateIso = dateIso
        self.completedMinutes = completedMinutes
        self.reviewsCount = reviewsCount
    }
}

public struct ProfileSummary: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let learnerName: String
    public let activeTrack: TrackKey
    public let xpEarned: Int
    public let streakDays: Int
    public let isFreshStart: Bool

    public init(
        id: String,
        learnerName: String,
        activeTrack: TrackKey,
        xpEarned: Int,
        streakDays: Int,
        isFreshStart: Bool
    ) {
        self.id = id
        self.learnerName = learnerName
        self.activeTrack = activeTrack
        self.xpEarned = xpEarned
        self.streakDays = streakDays
        self.isFreshStart = isFreshStart
    }
}

public struct ProfileRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var learnerName: String
    public var activeTrack: TrackKey
    public var darkMode: Bool
    public var voicePreset: VoicePreset
    public var srsMultiplier: SRSMultiplier
    public var vacationMode: Bool
    public var hapticsEnabled: Bool
    public var translationLang: TranslationLang
    public var furiganaOn: Bool
    public var dailyGoalMinutes: Int
    public var xpEarned: Int
    public var streakDays: Int
    public var reviewsCompletedToday: Int
    public var lastActiveDate: String
    public var isFreshStart: Bool
    public var createdAt: String
    public var updatedAt: String

    public var summary: ProfileSummary {
        ProfileSummary(
            id: id,
            learnerName: learnerName,
            activeTrack: activeTrack,
            xpEarned: xpEarned,
            streakDays: streakDays,
            isFreshStart: isFreshStart
        )
    }

    public init(
        id: String,
        learnerName: String,
        activeTrack: TrackKey,
        darkMode: Bool,
        voicePreset: VoicePreset,
        srsMultiplier: SRSMultiplier,
        vacationMode: Bool,
        hapticsEnabled: Bool,
        translationLang: TranslationLang,
        furiganaOn: Bool,
        dailyGoalMinutes: Int,
        xpEarned: Int,
        streakDays: Int,
        reviewsCompletedToday: Int,
        lastActiveDate: String,
        isFreshStart: Bool,
        createdAt: String,
        updatedAt: String
    ) {
        self.id = id
        self.learnerName = learnerName
        self.activeTrack = activeTrack
        self.darkMode = darkMode
        self.voicePreset = voicePreset
        self.srsMultiplier = srsMultiplier
        self.vacationMode = vacationMode
        self.hapticsEnabled = hapticsEnabled
        self.translationLang = translationLang
        self.furiganaOn = furiganaOn
        self.dailyGoalMinutes = dailyGoalMinutes
        self.xpEarned = xpEarned
        self.streakDays = streakDays
        self.reviewsCompletedToday = reviewsCompletedToday
        self.lastActiveDate = lastActiveDate
        self.isFreshStart = isFreshStart
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public enum NotificationSection: String, Codable, Sendable {
    case today
    case earlier
}

public enum NotificationIconStyle: String, Codable, Sendable {
    case primarySoft
    case secondary
    case tertiary
    case surface2
}

public struct NotificationItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let section: NotificationSection
    public let sfSymbol: String
    public let iconStyle: NotificationIconStyle
    public let title: String
    public let body: String
    public let time: String
    public var unread: Bool
    public var targetRoute: RouteId?
    public var targetGrammarId: String?
    public var createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id, section, sfSymbol, iconStyle, title, body, time, unread, targetRoute, targetGrammarId, createdAt
        case icon, iconBgClass
    }

    public init(
        id: String,
        section: NotificationSection,
        sfSymbol: String,
        iconStyle: NotificationIconStyle,
        title: String,
        body: String,
        time: String,
        unread: Bool,
        targetRoute: RouteId? = nil,
        targetGrammarId: String? = nil,
        createdAt: String? = nil
    ) {
        self.id = id
        self.section = section
        self.sfSymbol = sfSymbol
        self.iconStyle = iconStyle
        self.title = title
        self.body = body
        self.time = time
        self.unread = unread
        self.targetRoute = targetRoute
        self.targetGrammarId = targetGrammarId
        self.createdAt = createdAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        section = (try? c.decode(NotificationSection.self, forKey: .section)) ?? .today
        title = try c.decode(String.self, forKey: .title)
        body = try c.decode(String.self, forKey: .body)
        time = (try? c.decode(String.self, forKey: .time)) ?? "Just now"
        unread = (try? c.decode(Bool.self, forKey: .unread)) ?? false
        targetRoute = try? c.decodeIfPresent(RouteId.self, forKey: .targetRoute)
        targetGrammarId = try? c.decodeIfPresent(String.self, forKey: .targetGrammarId)
        createdAt = try? c.decodeIfPresent(String.self, forKey: .createdAt)

        if let sym = try? c.decodeIfPresent(String.self, forKey: .sfSymbol), !sym.isEmpty {
            sfSymbol = sym
        } else {
            let webIcon = (try? c.decodeIfPresent(String.self, forKey: .icon)) ?? ""
            sfSymbol = Self.sfSymbol(fromWebIcon: webIcon)
        }

        if let style = try? c.decodeIfPresent(NotificationIconStyle.self, forKey: .iconStyle) {
            iconStyle = style
        } else {
            let webBg = (try? c.decodeIfPresent(String.self, forKey: .iconBgClass)) ?? ""
            iconStyle = Self.iconStyle(fromWebClass: webBg)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(section, forKey: .section)
        try c.encode(sfSymbol, forKey: .sfSymbol)
        try c.encode(iconStyle, forKey: .iconStyle)
        try c.encode(title, forKey: .title)
        try c.encode(body, forKey: .body)
        try c.encode(time, forKey: .time)
        try c.encode(unread, forKey: .unread)
        try c.encodeIfPresent(targetRoute, forKey: .targetRoute)
        try c.encodeIfPresent(targetGrammarId, forKey: .targetGrammarId)
        try c.encodeIfPresent(createdAt, forKey: .createdAt)
    }

    public static func sfSymbol(fromWebIcon webIcon: String) -> String {
        switch webIcon {
        case "local_fire_department": return "flame.fill"
        case "emoji_events": return "trophy.fill"
        case "waving_hand": return "hand.wave.fill"
        case "hearing": return "speaker.wave.2.fill"
        case "style": return "rectangle.stack.fill"
        default: return webIcon.contains(".") ? webIcon : "bell.fill"
        }
    }

    public static func iconStyle(fromWebClass cls: String) -> NotificationIconStyle {
        if cls.contains("secondary") { return .secondary }
        if cls.contains("tertiary") { return .tertiary }
        if cls.contains("surface") { return .surface2 }
        return .primarySoft
    }
}

public struct ChatMessage: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let sender: String
    public let text: String
    public let isUser: Bool
    public var track: TrackKey?
    public var createdAt: String?

    public init(
        id: String,
        sender: String,
        text: String,
        isUser: Bool,
        track: TrackKey? = nil,
        createdAt: String? = nil
    ) {
        self.id = id
        self.sender = sender
        self.text = text
        self.isUser = isUser
        self.track = track
        self.createdAt = createdAt
    }
}

public struct GrammarProgressEntry: Codable, Equatable, Sendable {
    public let srsStageNum: Int
    public let srsStage: String
    public let score: Int
    public let status: GrammarStatus
    public let reviewsCount: Int
    public let correctCount: Int
    public let lastReviewedAt: String
    public let dueAt: String?
    public let nextDueLabel: String

    public init(
        srsStageNum: Int,
        srsStage: String,
        score: Int,
        status: GrammarStatus,
        reviewsCount: Int,
        correctCount: Int,
        lastReviewedAt: String,
        dueAt: String? = nil,
        nextDueLabel: String
    ) {
        self.srsStageNum = srsStageNum
        self.srsStage = srsStage
        self.score = score
        self.status = status
        self.reviewsCount = reviewsCount
        self.correctCount = correctCount
        self.lastReviewedAt = lastReviewedAt
        self.dueAt = dueAt
        self.nextDueLabel = nextDueLabel
    }
}

public enum StudyHistoryKind: String, Codable, Sendable {
    case srs
    case flashcard
    case test
    case listening
    case writing
    case news
}

public struct StudyHistoryEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let grammarId: String?
    public let track: TrackKey
    public let title: String
    public let subtitle: String
    public let dateLabel: String
    public let xp: Int
    public let kind: StudyHistoryKind
    public var rating: SRSRating?
    public var correct: Bool?
    public var timestamp: String?

    public init(
        id: String,
        grammarId: String? = nil,
        track: TrackKey,
        title: String,
        subtitle: String,
        dateLabel: String,
        xp: Int,
        kind: StudyHistoryKind,
        rating: SRSRating? = nil,
        correct: Bool? = nil,
        timestamp: String? = nil
    ) {
        self.id = id
        self.grammarId = grammarId
        self.track = track
        self.title = title
        self.subtitle = subtitle
        self.dateLabel = dateLabel
        self.xp = xp
        self.kind = kind
        self.rating = rating
        self.correct = correct
        self.timestamp = timestamp
    }
}

public struct RetentionBreakdown: Equatable, Sendable {
    public let retentionPct: Double
    public let masteredPct: Int
    public let learningPct: Int
    public let newPct: Int
    public let masteredCount: Int
    public let pendingCount: Int
    public let totalReviews: Int
}

public struct TrackStatsSummary: Equatable, Sendable {
    public let totalCount: Int
    public let dueCount: Int
    public let pendingCount: Int
    public let masteredCount: Int
    public let learningCount: Int
    public let newCount: Int
    public let retentionPct: Double
    public let masteredPct: Int
    public let learningPct: Int
    public let newPct: Int
    public let totalReviews: Int
    public let dailyGoalReviewsTarget: Int
    public let dailyGoalProgressPct: Int
    public let weeklyActivityDays: Int

    public init(
        totalCount: Int,
        dueCount: Int,
        pendingCount: Int,
        masteredCount: Int,
        learningCount: Int,
        newCount: Int,
        retentionPct: Double,
        masteredPct: Int,
        learningPct: Int,
        newPct: Int,
        totalReviews: Int,
        dailyGoalReviewsTarget: Int,
        dailyGoalProgressPct: Int,
        weeklyActivityDays: Int
    ) {
        self.totalCount = totalCount
        self.dueCount = dueCount
        self.pendingCount = pendingCount
        self.masteredCount = masteredCount
        self.learningCount = learningCount
        self.newCount = newCount
        self.retentionPct = retentionPct
        self.masteredPct = masteredPct
        self.learningPct = learningPct
        self.newPct = newPct
        self.totalReviews = totalReviews
        self.dailyGoalReviewsTarget = dailyGoalReviewsTarget
        self.dailyGoalProgressPct = dailyGoalProgressPct
        self.weeklyActivityDays = weeklyActivityDays
    }
}

public struct LearnerLevelInfo: Equatable, Sendable {
    public let level: Int
    public let xpIntoLevel: Int
    public let xpForNextLevel: Int
    public let progressPct: Int
}

public struct ProgressBackupPayload: Codable, Equatable, Sendable {
    public let version: Int?
    public let exportedAt: String
    public let learnerName: String
    public let activeTrack: TrackKey
    public let xpEarned: Int
    public let reviewsCompletedToday: Int
    public let srsMultiplier: SRSMultiplier
    public let dailyGoalMinutes: Int
    public let savedGrammarIds: [String]
    public let grammarProgress: [String: GrammarProgressEntry]
    public let customFlashcards: [FlashcardItem]
    public let customNews: [NewsArticle]
    public let customQuizzes: [TrackKey: [QuizQuestion]]
    public let customQuizSets: [CustomQuizSet]?
    public let readNewsIds: [String]
    public let quizAttempts: [QuizAttempt]
    public let listeningProgress: [ListeningProgress]
    public let practicedChars: [String]
    public let practicedCharDetails: [PracticedCharEntry]
    public let studyHistory: [StudyHistoryEntry]
    public let dailyCheckins: [DailyCheckin]
    public let weeklyCheckins: [Bool]
    public let notifications: [NotificationItem]
    public let chatMessages: [ChatMessage]
    public let streakDays: Int
    public let isFreshStart: Bool?
    public let darkMode: Bool?
    public let voicePreset: VoicePreset?
    public let vacationMode: Bool?
    public let hapticsEnabled: Bool?
    public let translationLang: TranslationLang?
    public let furiganaOn: Bool?
    public let profile: ProfileRecord?

    enum CodingKeys: String, CodingKey {
        case version, exportedAt, learnerName, activeTrack, xpEarned, reviewsCompletedToday
        case srsMultiplier, dailyGoalMinutes, savedGrammarIds, grammarProgress, customFlashcards
        case customNews, customQuizzes, customQuizSets, readNewsIds, quizAttempts, listeningProgress
        case practicedChars, practicedCharDetails, studyHistory, dailyCheckins, weeklyCheckins
        case notifications, chatMessages, streakDays, isFreshStart, darkMode, voicePreset
        case vacationMode, hapticsEnabled, translationLang, furiganaOn, profile
    }

    public init(
        version: Int? = 2,
        exportedAt: String,
        learnerName: String,
        activeTrack: TrackKey,
        xpEarned: Int,
        reviewsCompletedToday: Int,
        srsMultiplier: SRSMultiplier,
        dailyGoalMinutes: Int,
        savedGrammarIds: [String],
        grammarProgress: [String: GrammarProgressEntry],
        customFlashcards: [FlashcardItem],
        customNews: [NewsArticle] = [],
        customQuizzes: [TrackKey: [QuizQuestion]] = [:],
        customQuizSets: [CustomQuizSet]? = nil,
        readNewsIds: [String] = [],
        quizAttempts: [QuizAttempt] = [],
        listeningProgress: [ListeningProgress] = [],
        practicedChars: [String] = [],
        practicedCharDetails: [PracticedCharEntry] = [],
        studyHistory: [StudyHistoryEntry] = [],
        dailyCheckins: [DailyCheckin] = [],
        weeklyCheckins: [Bool] = Array(repeating: false, count: 7),
        notifications: [NotificationItem] = [],
        chatMessages: [ChatMessage] = [],
        streakDays: Int = 0,
        isFreshStart: Bool? = nil,
        darkMode: Bool? = nil,
        voicePreset: VoicePreset? = nil,
        vacationMode: Bool? = nil,
        hapticsEnabled: Bool? = nil,
        translationLang: TranslationLang? = nil,
        furiganaOn: Bool? = nil,
        profile: ProfileRecord? = nil
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.learnerName = learnerName
        self.activeTrack = activeTrack
        self.xpEarned = xpEarned
        self.reviewsCompletedToday = reviewsCompletedToday
        self.srsMultiplier = srsMultiplier
        self.dailyGoalMinutes = dailyGoalMinutes
        self.savedGrammarIds = savedGrammarIds
        self.grammarProgress = grammarProgress
        self.customFlashcards = customFlashcards
        self.customNews = customNews
        self.customQuizzes = customQuizzes
        self.customQuizSets = customQuizSets
        self.readNewsIds = readNewsIds
        self.quizAttempts = quizAttempts
        self.listeningProgress = listeningProgress
        self.practicedChars = practicedChars
        self.practicedCharDetails = practicedCharDetails
        self.studyHistory = studyHistory
        self.dailyCheckins = dailyCheckins
        self.weeklyCheckins = weeklyCheckins
        self.notifications = notifications
        self.chatMessages = chatMessages
        self.streakDays = streakDays
        self.isFreshStart = isFreshStart
        self.darkMode = darkMode
        self.voicePreset = voicePreset
        self.vacationMode = vacationMode
        self.hapticsEnabled = hapticsEnabled
        self.translationLang = translationLang
        self.furiganaOn = furiganaOn
        self.profile = profile
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let nestedProfile = try? c.decodeIfPresent(ProfileRecord.self, forKey: .profile)
        profile = nestedProfile

        version = try? c.decodeIfPresent(Int.self, forKey: .version)
        exportedAt = (try? c.decodeIfPresent(String.self, forKey: .exportedAt)) ?? ""
        learnerName = (try? c.decodeIfPresent(String.self, forKey: .learnerName))
            ?? nestedProfile?.learnerName ?? "Kenji"
        activeTrack = (try? c.decodeIfPresent(TrackKey.self, forKey: .activeTrack))
            ?? nestedProfile?.activeTrack ?? .jlpt
        xpEarned = (try? c.decodeIfPresent(Int.self, forKey: .xpEarned))
            ?? nestedProfile?.xpEarned ?? 0
        reviewsCompletedToday = (try? c.decodeIfPresent(Int.self, forKey: .reviewsCompletedToday))
            ?? nestedProfile?.reviewsCompletedToday ?? 0
        srsMultiplier = (try? c.decodeIfPresent(SRSMultiplier.self, forKey: .srsMultiplier))
            ?? nestedProfile?.srsMultiplier ?? .standard
        dailyGoalMinutes = (try? c.decodeIfPresent(Int.self, forKey: .dailyGoalMinutes))
            ?? nestedProfile?.dailyGoalMinutes ?? 20
        savedGrammarIds = (try? c.decodeIfPresent([String].self, forKey: .savedGrammarIds)) ?? []
        grammarProgress = (try? c.decodeIfPresent([String: GrammarProgressEntry].self, forKey: .grammarProgress)) ?? [:]
        customFlashcards = (try? c.decodeIfPresent([FlashcardItem].self, forKey: .customFlashcards)) ?? []
        customNews = (try? c.decodeIfPresent([NewsArticle].self, forKey: .customNews)) ?? []

        if let typedQuizzes = try? c.decodeIfPresent([TrackKey: [QuizQuestion]].self, forKey: .customQuizzes) {
            customQuizzes = typedQuizzes
        } else if let strQuizzes = try? c.decodeIfPresent([String: [QuizQuestion]].self, forKey: .customQuizzes) {
            var mapped: [TrackKey: [QuizQuestion]] = [:]
            for (k, v) in strQuizzes {
                if let tk = TrackKey(rawValue: k) {
                    mapped[tk] = v
                }
            }
            customQuizzes = mapped
        } else {
            customQuizzes = [:]
        }

        customQuizSets = try? c.decodeIfPresent([CustomQuizSet].self, forKey: .customQuizSets)
        readNewsIds = (try? c.decodeIfPresent([String].self, forKey: .readNewsIds)) ?? []
        quizAttempts = (try? c.decodeIfPresent([QuizAttempt].self, forKey: .quizAttempts)) ?? []
        listeningProgress = (try? c.decodeIfPresent([ListeningProgress].self, forKey: .listeningProgress)) ?? []
        practicedChars = (try? c.decodeIfPresent([String].self, forKey: .practicedChars)) ?? []
        practicedCharDetails = (try? c.decodeIfPresent([PracticedCharEntry].self, forKey: .practicedCharDetails)) ?? []
        studyHistory = (try? c.decodeIfPresent([StudyHistoryEntry].self, forKey: .studyHistory)) ?? []
        dailyCheckins = (try? c.decodeIfPresent([DailyCheckin].self, forKey: .dailyCheckins)) ?? []
        let decodedWeekly = (try? c.decodeIfPresent([Bool].self, forKey: .weeklyCheckins)) ?? []
        weeklyCheckins = decodedWeekly.count == 7 ? decodedWeekly : Array(repeating: false, count: 7)
        notifications = (try? c.decodeIfPresent([NotificationItem].self, forKey: .notifications)) ?? []
        chatMessages = (try? c.decodeIfPresent([ChatMessage].self, forKey: .chatMessages)) ?? []
        streakDays = (try? c.decodeIfPresent(Int.self, forKey: .streakDays))
            ?? nestedProfile?.streakDays ?? 0
        isFreshStart = (try? c.decodeIfPresent(Bool.self, forKey: .isFreshStart)) ?? nestedProfile?.isFreshStart
        darkMode = (try? c.decodeIfPresent(Bool.self, forKey: .darkMode)) ?? nestedProfile?.darkMode
        voicePreset = (try? c.decodeIfPresent(VoicePreset.self, forKey: .voicePreset)) ?? nestedProfile?.voicePreset
        vacationMode = (try? c.decodeIfPresent(Bool.self, forKey: .vacationMode)) ?? nestedProfile?.vacationMode
        hapticsEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled)) ?? nestedProfile?.hapticsEnabled
        translationLang = (try? c.decodeIfPresent(TranslationLang.self, forKey: .translationLang)) ?? nestedProfile?.translationLang
        furiganaOn = (try? c.decodeIfPresent(Bool.self, forKey: .furiganaOn)) ?? nestedProfile?.furiganaOn
    }
}
