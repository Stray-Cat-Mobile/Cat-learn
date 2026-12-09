// Port of src/types.ts, src/context/AppContext.tsx, src/utils/srsEngine.ts
// Evidence: apps/Cat-learn/src/types.ts, apps/Cat-learn/src/context/AppContext.tsx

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

    // Evidence: src/context/AppContext.tsx PRIMARY_TAB_ROUTES (L34)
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

    // Evidence: src/context/AppContext.tsx ROUTE_TITLES (L36-52)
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
        isCustom: Bool? = nil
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
}

public struct TrackQuizzes: Equatable, Sendable {
    public let daily: [QuizQuestion]
    public let mini: [QuizQuestion]
}

public struct NewsDictWord: Codable, Equatable, Hashable, Sendable {
    public let word: String
    public let reading: String
    public let meaning: String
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
}

public struct CharPracticeItem: Identifiable, Codable, Equatable, Sendable {
    public var id: String { ch }
    public let ch: String
    public let meaning: String
    public let readings: String
    public let speak: String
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
}

public struct ChatMessage: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let sender: String
    public let text: String
    public let isUser: Bool
}

public struct GrammarProgressEntry: Codable, Equatable, Sendable {
    public let srsStageNum: Int
    public let srsStage: String
    public let score: Int
    public let status: GrammarStatus
    public let reviewsCount: Int
    public let correctCount: Int
    public let lastReviewedAt: String
    public let nextDueLabel: String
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

public struct LearnerLevelInfo: Equatable, Sendable {
    public let level: Int
    public let xpIntoLevel: Int
    public let xpForNextLevel: Int
    public let progressPct: Int
}

public struct ProgressBackupPayload: Codable, Equatable, Sendable {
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
    public let practicedChars: [String]
    public let studyHistory: [StudyHistoryEntry]
}
