// Port of src/utils/gamificationEngine.ts
// Evidence: apps/Cat-learn/src/utils/gamificationEngine.ts, apps/Cat-learn/src/utils/gamificationEngine.test.ts

import Foundation

public struct StageCurriculumInput {
    public let grammarPoints: [GrammarPointItem]
    public let srsItemsByTrack: [TrackKey: [SRSPromptItem]]
    public let flashcardsByTrack: [TrackKey: [FlashcardItem]]
    public let quizzesByTrack: [TrackKey: TrackQuizzes]
    public let trackMeta: [TrackKey: TrackMeta]?

    public init(
        grammarPoints: [GrammarPointItem],
        srsItemsByTrack: [TrackKey: [SRSPromptItem]],
        flashcardsByTrack: [TrackKey: [FlashcardItem]],
        quizzesByTrack: [TrackKey: TrackQuizzes],
        trackMeta: [TrackKey: TrackMeta]? = nil
    ) {
        self.grammarPoints = grammarPoints
        self.srsItemsByTrack = srsItemsByTrack
        self.flashcardsByTrack = flashcardsByTrack
        self.quizzesByTrack = quizzesByTrack
        self.trackMeta = trackMeta
    }
}

public struct StageRewardInput: Equatable, Sendable {
    public let baseXp: Int
    public let correctCount: Int
    public let totalCount: Int
    public let maxCombo: Int
    public let heartsLeft: Int
    public let isFirstClear: Bool
    public let isBoss: Bool

    public init(
        baseXp: Int,
        correctCount: Int,
        totalCount: Int,
        maxCombo: Int,
        heartsLeft: Int,
        isFirstClear: Bool,
        isBoss: Bool
    ) {
        self.baseXp = baseXp
        self.correctCount = correctCount
        self.totalCount = totalCount
        self.maxCombo = maxCombo
        self.heartsLeft = heartsLeft
        self.isFirstClear = isFirstClear
        self.isBoss = isBoss
    }
}

public struct StreakStateInput: Equatable, Sendable {
    public let streakDays: Int
    public let longestStreak: Int
    public let xpToday: Int
    public let dailyXpGoal: Int
    public let lastStreakDate: String?
    public let streakFreezes: Int

    public init(
        streakDays: Int,
        longestStreak: Int,
        xpToday: Int,
        dailyXpGoal: Int,
        lastStreakDate: String?,
        streakFreezes: Int
    ) {
        self.streakDays = streakDays
        self.longestStreak = longestStreak
        self.xpToday = xpToday
        self.dailyXpGoal = dailyXpGoal
        self.lastStreakDate = lastStreakDate
        self.streakFreezes = streakFreezes
    }

    public init(from snapshot: StreakSnapshot) {
        self.streakDays = snapshot.streakDays
        self.longestStreak = snapshot.longestStreak
        self.xpToday = snapshot.xpToday
        self.dailyXpGoal = snapshot.dailyXpGoal
        self.lastStreakDate = snapshot.lastStreakDate
        self.streakFreezes = snapshot.streakFreezes
    }
}

public enum GamificationEngine {
    // Evidence: src/utils/gamificationEngine.ts constants (L62-92)
    public static let defaultDailyXpGoal: Int = 50
    public static let defaultStreakFreezes: Int = 2
    public static let stageDefaultHearts: Int = 5
    public static let stagePassAccuracyPct: Int = 60
    public static let xpPerLevel: Int = 150

    public static let sakuraLevelTitles: [String] = [
        "Sakura Seed",
        "Petal Reader",
        "Kana Walker",
        "Grammar Scholar",
        "Fluent Cat",
        "Sakura Master",
    ]

    public static let trackLangCodes: [TrackKey: String] = [
        .jlpt: "ja-JP",
        .toeic: "en-US",
        .hsk: "zh-CN",
        .topik: "ko-KR",
    ]

    private static let stageIcons: [String] = [
        "auto_stories",
        "translate",
        "forum",
        "edit_note",
        "psychology",
        "bolt",
        "local_florist",
    ]

    private static let cjkPunctChars: Set<Character> = Set("、。？！，.,!?…・")
    private static let jpSplitPunct: Set<Character> = Set(["、", "。", "？", "！", "，"])
    private static let jpParticles: Set<Character> = Set(["は", "が", "を", "に", "で", "へ", "と", "も", "の"])
    private static let jpCompoundPairs: Set<String> = Set([
        "には", "では", "ので", "のに", "とは", "にも", "でも", "のは",
        "への", "との", "での", "です", "でき",
    ])

    private static let zhMarkers: [[Character]] = [
        "越来越", "因为", "所以", "虽然", "但是", "不但", "而且", "除非",
        "否则", "由于", "因此", "既然", "无论", "以便", "宁可", "也不",
        "正在", "没有", "不是", "是", "有", "把", "比", "了", "得", "吗", "都", "就",
    ].map { Array($0) }

    private static let fallbackDistractorsByTrack: [TrackKey: [String]] = [
        .jlpt: ["は", "ている", "ましょう", "ために", "かもしれない", "わけにはいかない", "おかげで"],
        .toeic: ["is", "at", "download", "reviewed", "In spite of", "supposed", "Notwithstanding"],
        .hsk: ["是", "吗", "有", "了", "比", "正在", "把"],
        .topik: ["는", "어요", "고 싶어요", "뿐만 아니라", "바람에", "면 돼요", "수록"],
    ]

    private static let fallbackMeaningsByTrack: [TrackKey: [String]] = [
        .jlpt: [
            "Topic marker particle",
            "Ongoing action or state",
            "Polite invitation or suggestion",
            "Expresses necessity or obligation",
        ],
        .toeic: [
            "Core subject-verb agreement",
            "Time preposition rule",
            "Modal verb construction",
            "Formal business contrast clause",
        ],
        .hsk: [
            "Equative noun sentence pattern",
            "Yes/No question particle",
            "Action completion aspect marker",
            "Correlative conjunction structure",
        ],
        .topik: [
            "Topic and subject particles",
            "Polite present tense ending",
            "Expressing desire or intention",
            "Cause and contrast connector",
        ],
    ]

    // MARK: - Deterministic Hashing & Shuffling

    private static func hashString(_ input: String) -> UInt32 {
        var h: UInt32 = 2166136261
        for unit in input.utf16 {
            h ^= UInt32(unit)
            h = h &* 16777619
        }
        return h
    }

    private static func nextSeededFloat(_ state: inout UInt32) -> Double {
        state = state &* 1664525 &+ 1013904223
        return Double(state) / 4294967296.0
    }

    public static func deterministicShuffle<T>(_ items: [T], seed: String) -> [T] {
        var copy = items
        guard copy.count > 1 else { return copy }
        let hashed = hashString(seed)
        var state: UInt32 = hashed == 0 ? 1 : hashed
        var i = copy.count - 1
        while i > 0 {
            let j = Int(floor(nextSeededFloat(&state) * Double(i + 1)))
            if j != i {
                copy.swapAt(i, j)
            }
            i -= 1
        }
        return copy
    }

    private static func deterministicShuffleNonIdentity<T: Equatable>(_ items: [T], seed: String) -> [T] {
        guard items.count > 1 else { return items }
        let shuffled = deterministicShuffle(items, seed: seed)
        if items.allSatisfy({ $0 == items[0] }) {
            return shuffled
        }
        if shuffled == items {
            return Array(shuffled.dropFirst()) + [shuffled[0]]
        }
        return shuffled
    }

    // MARK: - Language & Word-Bank Tokenization

    public static func isSpaceDelimitedLang(_ langCode: String) -> Bool {
        let lower = langCode.lowercased()
        return !lower.hasPrefix("ja") && !lower.hasPrefix("zh")
    }

    public static func joinWordBankTokens(_ tokens: [String], langCode: String) -> String {
        isSpaceDelimitedLang(langCode) ? tokens.joined(separator: " ") : tokens.joined()
    }

    public static func slugifyStageLevel(track: TrackKey, level: String) -> String {
        let normalized = TrackRoadmap.normalizeTrackLevel(track, level: level).lowercased()
        var slug = ""
        var prevDash = false
        for scalar in normalized.unicodeScalars {
            let isAlnum = (scalar.value >= 97 && scalar.value <= 122) || (scalar.value >= 48 && scalar.value <= 57)
            if isAlnum {
                slug.unicodeScalars.append(scalar)
                prevDash = false
            } else if !prevDash {
                slug.append("-")
                prevDash = true
            }
        }
        while slug.hasPrefix("-") { slug.removeFirst() }
        while slug.hasSuffix("-") { slug.removeLast() }
        let prefix = "\(track.rawValue)-"
        if slug.hasPrefix(prefix) {
            return String(slug.dropFirst(prefix.count))
        }
        return slug
    }

    private enum ScriptKind {
        case kanji
        case hiragana
        case other
    }

    private static func charScriptKind(_ ch: Character) -> ScriptKind {
        guard let scalar = ch.unicodeScalars.first else { return .other }
        let v = scalar.value
        if (v >= 0x4E00 && v <= 0x9FFF) || (v >= 0x3400 && v <= 0x4DBF) {
            return .kanji
        }
        if v >= 0x3040 && v <= 0x309F {
            return .hiragana
        }
        return .other
    }

    private static func isAllCjkPunct(_ str: String) -> Bool {
        guard !str.isEmpty else { return false }
        return str.allSatisfy { cjkPunctChars.contains($0) }
    }

    private static func segmentJapaneseSentence(_ clean: String) -> [String] {
        let chars = Array(clean)
        var chunks: [String] = []
        var buf: [Character] = []

        for i in 0..<chars.count {
            let ch = chars[i]
            let next: Character? = (i + 1 < chars.count) ? chars[i + 1] : nil

            if buf.count >= 2 &&
                charScriptKind(ch) == .kanji &&
                i > 0 &&
                charScriptKind(chars[i - 1]) == .hiragana {
                chunks.append(String(buf))
                buf = []
            }

            buf.append(ch)

            if jpSplitPunct.contains(ch) {
                chunks.append(String(buf))
                buf = []
                continue
            }

            if jpParticles.contains(ch) && buf.count >= 2 {
                if let nextCh = next {
                    let pair = String([ch, nextCh])
                    if !jpSplitPunct.contains(nextCh) && !jpCompoundPairs.contains(pair) {
                        chunks.append(String(buf))
                        buf = []
                    }
                }
            }
        }
        if !buf.isEmpty {
            chunks.append(String(buf))
        }
        return chunks
    }

    private static func segmentChineseSentence(_ clean: String) -> [String] {
        let chars = Array(clean)
        var chunks: [String] = []
        var buf: [Character] = []
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if jpSplitPunct.contains(ch) {
                buf.append(ch)
                chunks.append(String(buf))
                buf = []
                i += 1
                continue
            }

            var matchedMarker: [Character]? = nil
            for marker in zhMarkers {
                if i + marker.count <= chars.count {
                    var matches = true
                    for k in 0..<marker.count {
                        if chars[i + k] != marker[k] {
                            matches = false
                            break
                        }
                    }
                    if matches {
                        matchedMarker = marker
                        break
                    }
                }
            }

            if let marker = matchedMarker {
                if !buf.isEmpty {
                    chunks.append(String(buf))
                    buf = []
                }
                chunks.append(String(marker))
                i += marker.count
            } else {
                buf.append(ch)
                i += 1
            }
        }

        if !buf.isEmpty {
            chunks.append(String(buf))
        }
        return chunks
    }

    private static func chooseCjkSplitIndex(_ chars: [Character], isJapanese: Bool) -> Int {
        let hasTrailingPunct = chars.count > 2 && cjkPunctChars.contains(chars[chars.count - 1])
        let effectiveLen = hasTrailingPunct ? chars.count - 1 : chars.count
        let target: Int
        if effectiveLen <= 3 {
            target = (effectiveLen + 1) / 2
        } else {
            target = effectiveLen / 2
        }

        if isJapanese && effectiveLen >= 4 {
            var bestBoundary = -1
            var bestDist = Int.max
            for i in 1..<effectiveLen {
                if charScriptKind(chars[i - 1]) != charScriptKind(chars[i]) {
                    let dist = abs(i - target)
                    if dist < bestDist {
                        bestDist = dist
                        bestBoundary = i
                    }
                }
            }
            if bestBoundary > 0 && bestBoundary < chars.count {
                return bestBoundary
            }
        }

        return max(1, min(chars.count - 1, target))
    }

    private static func rebalanceCjkChunks(_ initialChunks: [String], isJapanese: Bool) -> [String] {
        var chunks = initialChunks.filter { !$0.isEmpty }
        guard !chunks.isEmpty else { return [] }

        var idx = chunks.count - 1
        while idx > 0 {
            if isAllCjkPunct(chunks[idx]) {
                chunks[idx - 1] += chunks[idx]
                chunks.remove(at: idx)
            }
            idx -= 1
        }

        while chunks.count > 7 {
            var bestIdx = 0
            var bestLen = Int.max
            for i in 0..<(chunks.count - 1) {
                let combined = chunks[i].count + chunks[i + 1].count
                if combined < bestLen {
                    bestLen = combined
                    bestIdx = i
                }
            }
            chunks[bestIdx] = chunks[bestIdx] + chunks[bestIdx + 1]
            chunks.remove(at: bestIdx + 1)
        }

        while chunks.count < 4 {
            var longestIdx = -1
            var longestLen = 1
            for i in 0..<chunks.count {
                let len = chunks[i].count
                if len > longestLen {
                    longestLen = len
                    longestIdx = i
                }
            }
            if longestIdx < 0 || longestLen < 2 { break }
            let chars = Array(chunks[longestIdx])
            let splitAt = chooseCjkSplitIndex(chars, isJapanese: isJapanese)
            let left = String(chars[0..<splitAt])
            let right = String(chars[splitAt..<chars.count])
            chunks.replaceSubrange(longestIdx...longestIdx, with: [left, right])
        }

        return chunks
    }

    public static func tokenizeSentenceForWordBank(_ sentence: String, langCode: String) -> [String] {
        let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if isSpaceDelimitedLang(langCode) {
            let words = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            if words.count <= 7 {
                return words
            }
            let target = words.count >= 13 ? 7 : 6
            var chunks: [String] = []
            var start = 0
            for i in 0..<target {
                let remainingWords = words.count - start
                let remainingBuckets = target - i
                let take = (remainingWords + remainingBuckets - 1) / remainingBuckets
                let end = min(words.count, start + take)
                chunks.append(words[start..<end].joined(separator: " "))
                start = end
            }
            return chunks
        }

        let chars = Array(trimmed)
        if chars.count <= 4 {
            return chars.map { String($0) }
        }

        let isJapanese = langCode.lowercased().hasPrefix("ja")
        let initial = isJapanese
            ? segmentJapaneseSentence(trimmed)
            : segmentChineseSentence(trimmed)
        return rebalanceCjkChunks(initial, isJapanese: isJapanese)
    }

    // MARK: - Stage Generation & Sequential Unlocking

    public static func buildStagesForLevel(
        track: TrackKey,
        level: String,
        grammarPoints: [GrammarPointItem]
    ) -> [LessonStage] {
        let normalizedLevel = TrackRoadmap.normalizeTrackLevel(track, level: level)
        var seenIds = Set<String>()
        let levelGrammar = grammarPoints.filter { g in
            guard g.track == track else { return false }
            guard TrackRoadmap.normalizeTrackLevel(track, level: g.level) == normalizedLevel else { return false }
            guard !seenIds.contains(g.id) else { return false }
            seenIds.insert(g.id)
            return true
        }

        if levelGrammar.isEmpty { return [] }

        var stages: [LessonStage] = levelGrammar.enumerated().map { idx, g in
            LessonStage(
                id: "stage-\(g.id)",
                track: track,
                level: normalizedLevel,
                order: idx + 1,
                title: g.title,
                subtitle: extractCleanMeaning(g),
                grammarIds: [g.id],
                isBoss: false,
                baseXp: 25,
                icon: stageIcons[idx % stageIcons.count]
            )
        }

        let slug = slugifyStageLevel(track: track, level: normalizedLevel)
        stages.append(
            LessonStage(
                id: "stage-boss-\(track.rawValue)-\(slug)",
                track: track,
                level: normalizedLevel,
                order: levelGrammar.count + 1,
                title: "\(normalizedLevel) Boss Checkpoint",
                subtitle: "Master all \(levelGrammar.count) patterns to unlock the next milestone",
                grammarIds: levelGrammar.map(\.id),
                isBoss: true,
                baseXp: 50,
                icon: "emoji_events"
            )
        )

        return stages
    }

    public static func buildAllStagesForTrack(
        track: TrackKey,
        grammarPoints: [GrammarPointItem]
    ) -> [LevelStageGroup] {
        let levels = TrackRoadmap.getTrackLevels(track)
        return levels.map { level in
            LevelStageGroup(
                track: track,
                level: level,
                stages: buildStagesForLevel(track: track, level: level, grammarPoints: grammarPoints)
            )
        }
    }

    public static func findStageById(
        _ stageId: String,
        grammarPoints: [GrammarPointItem]
    ) -> LessonStage? {
        for track in TrackKey.allCases {
            let groups = buildAllStagesForTrack(track: track, grammarPoints: grammarPoints)
            for group in groups {
                if let found = group.stages.first(where: { $0.id == stageId }) {
                    return found
                }
            }
        }
        return nil
    }

    public static func isStageUnlocked(
        stage: LessonStage,
        levelStages: [LessonStage],
        completedStages: [String: StageCompletionRecord],
        currentTrackLevel: String
    ) -> Bool {
        if !TrackRoadmap.isLevelUnlocked(track: stage.track, itemLevel: stage.level, currentLevel: currentTrackLevel) {
            return false
        }
        if stage.order <= 1 {
            return true
        }
        if (completedStages[stage.id]?.stars ?? 0) >= 1 {
            return true
        }

        let ordered = levelStages.sorted { $0.order < $1.order }
        let directPrev = ordered.first { $0.order == stage.order - 1 }
        let fallbackPrev = ordered.filter { $0.order < stage.order }.last
        guard let prevStage = directPrev ?? fallbackPrev else {
            return true
        }
        return (completedStages[prevStage.id]?.stars ?? 0) >= 1
    }

    public static func findNextPlayableStage(
        levelStages: [LessonStage],
        completedStages: [String: StageCompletionRecord],
        currentTrackLevel: String
    ) -> LessonStage? {
        let ordered = levelStages.sorted { $0.order < $1.order }
        for stage in ordered {
            let unlocked = isStageUnlocked(
                stage: stage,
                levelStages: ordered,
                completedStages: completedStages,
                currentTrackLevel: currentTrackLevel
            )
            let completed = (completedStages[stage.id]?.stars ?? 0) >= 1
            if unlocked && !completed {
                return stage
            }
        }
        return ordered.first { stage in
            isStageUnlocked(
                stage: stage,
                levelStages: ordered,
                completedStages: completedStages,
                currentTrackLevel: currentTrackLevel
            )
        }
    }

    // MARK: - Exercise Generation

    private static func extractCleanMeaning(_ grammar: GrammarPointItem) -> String {
        let short = grammar.meaningShort
            .components(separatedBy: " · ")
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !short.isEmpty { return short }
        let nuance = grammar.nuance.trimmingCharacters(in: .whitespacesAndNewlines)
        if !nuance.isEmpty { return nuance }
        return grammar.title
    }

    private static func extractCorePattern(_ title: String) -> String {
        var cleaned = stripParentheticals(title)
        let markers = CharacterSet(charactersIn: "～~…・")
        cleaned = String(cleaned.unicodeScalars.filter { !markers.contains($0) })
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("-") {
            cleaned = String(cleaned.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let trailingPunct = CharacterSet(charactersIn: "？?！!。.")
        while let last = cleaned.unicodeScalars.last, trailingPunct.contains(last) {
            cleaned.unicodeScalars.removeLast()
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? title.trimmingCharacters(in: .whitespacesAndNewlines) : cleaned
    }

    private static func stripParentheticals(_ input: String) -> String {
        var result = ""
        var depth = 0
        for ch in input {
            if ch == "(" {
                depth += 1
            } else if ch == ")" {
                if depth > 0 { depth -= 1 }
            } else if depth == 0 {
                result.append(ch)
            }
        }
        return result
    }

    private static func buildGrammarExplanation(_ grammar: GrammarPointItem) -> String {
        let meaning = extractCleanMeaning(grammar)
        let usage = grammar.usage.trimmingCharacters(in: .whitespacesAndNewlines)
        let nuance = grammar.nuance.trimmingCharacters(in: .whitespacesAndNewlines)
        let detail = usage.isEmpty ? nuance : usage
        if !detail.isEmpty && detail.lowercased() != meaning.lowercased() {
            return "\(grammar.title): \(meaning). \(detail)"
        }
        return "\(grammar.title): \(meaning)."
    }

    private static func collectFourOptions(
        correct: String,
        candidates: [String],
        fallbacks: [String],
        seed: String
    ) -> [String] {
        var unique: [String] = [correct]
        var seen = Set<String>([correct.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()])

        func tryAdd(_ pool: [String]) {
            for raw in pool {
                let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if cleaned.isEmpty { continue }
                let key = cleaned.lowercased()
                if seen.contains(key) { continue }
                seen.insert(key)
                unique.append(cleaned)
                if unique.count >= 4 { break }
            }
        }

        tryAdd(deterministicShuffle(candidates, seed: "\(seed)-cand"))
        if unique.count < 4 {
            tryAdd(fallbacks)
        }
        return deterministicShuffle(unique, seed: "\(seed)-opts")
    }

    private static func splitQuizPromptBlank(_ prompt: String) -> [String] {
        let pattern = "（[\\s\u{3000}]+）|_{3,}"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return [prompt]
        }
        let nsPrompt = prompt as NSString
        let range = NSRange(location: 0, length: nsPrompt.length)
        let matches = regex.matches(in: prompt, options: [], range: range)
        if matches.isEmpty {
            return [prompt]
        }
        var parts: [String] = []
        var cursor = 0
        for match in matches {
            let segment = nsPrompt.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            parts.append(segment)
            cursor = match.range.location + match.range.length
        }
        let tail = nsPrompt.substring(from: cursor)
        parts.append(tail)
        return parts
    }

    private static func findSynthesizedBlank(
        grammar: GrammarPointItem,
        preferSecondExample: Bool
    ) -> (before: String, blank: String, after: String, fullSentence: String, acceptedAnswers: [String]) {
        let examples = grammar.examples.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let orderedExamples: [String]
        if preferSecondExample && examples.count > 1 {
            orderedExamples = [examples[1], examples[0]] + Array(examples.dropFirst(2))
        } else {
            orderedExamples = examples
        }

        let core = extractCorePattern(grammar.title)

        for ex in orderedExamples {
            if core == "かわからない", let range = ex.range(of: "かどうかわからない") {
                return (
                    String(ex[..<range.lowerBound]),
                    "かどうかわからない",
                    String(ex[range.upperBound...]),
                    ex,
                    ["かどうかわからない", "かわからない"]
                )
            }

            if !core.isEmpty, let range = ex.range(of: core) {
                return (
                    String(ex[..<range.lowerBound]),
                    core,
                    String(ex[range.upperBound...]),
                    ex,
                    [core]
                )
            }

            if !core.isEmpty, let range = ex.range(of: core, options: .caseInsensitive) {
                let exactMatch = String(ex[range])
                return (
                    String(ex[..<range.lowerBound]),
                    exactMatch,
                    String(ex[range.upperBound...]),
                    ex,
                    [exactMatch, core]
                )
            }
        }

        let fallbackSentence = orderedExamples.first ?? grammar.title
        return ("", core, "", fallbackSentence, [core, grammar.title])
    }

    private static let subtitleTrailingPunct = CharacterSet(charactersIn: ".?!。？！")

    private static func normalizeSubtitleCheck(_ raw: String) -> String {
        let collapsed = raw.precomposedStringWithCompatibilityMapping
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{2018}", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        return collapsed
            .trimmingCharacters(in: subtitleTrailingPunct)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func safeSrsSubtitle(
        _ en: String,
        fullSentence: String,
        speech: String?,
        track: TrackKey,
        blank: String?,
        fallback: String
    ) -> String {
        let trimmed = en.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fallback }
        let normEn = normalizeSubtitleCheck(trimmed)
        guard !normEn.isEmpty else { return fallback }
        if normEn == normalizeSubtitleCheck(fullSentence) {
            return fallback
        }
        if let speech = speech, !speech.isEmpty, normEn == normalizeSubtitleCheck(speech) {
            return fallback
        }
        if track == .toeic, let blank = blank, !blank.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let range = NSRange(normEn.startIndex..<normEn.endIndex, in: normEn)
            for part in blank.split(separator: "/") {
                let normPart = normalizeSubtitleCheck(String(part))
                guard !normPart.isEmpty else { continue }
                let pattern = "(?<![a-z0-9])\(NSRegularExpression.escapedPattern(for: normPart))(?![a-z0-9])"
                if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                   regex.firstMatch(in: normEn, options: [], range: range) != nil {
                    return fallback
                }
            }
        }
        return trimmed
    }

    private static func selectSentenceForWordBank(
        grammar: GrammarPointItem,
        matchingSrs: [SRSPromptItem],
        matchingFlashcards: [FlashcardItem],
        langCode: String
    ) -> (sentence: String, translationCue: String) {
        var candidates: [(sentence: String, cue: String)] = []
        var seen = Set<String>()

        func pushCandidate(_ rawSentence: String?, cue: String) {
            guard let raw = rawSentence else { return }
            let trimmed: String
            if isSpaceDelimitedLang(langCode) {
                trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    .split(whereSeparator: { $0.isWhitespace })
                    .joined(separator: " ")
            } else {
                trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard !trimmed.isEmpty, !seen.contains(trimmed) else { return }
            seen.insert(trimmed)
            candidates.append((trimmed, cue))
        }

        let defaultCue = "\(grammar.title) — \(extractCleanMeaning(grammar))"

        for srs in matchingSrs {
            let full = "\(srs.before)\(srs.blank)\(srs.after)"
            let speech = srs.speech.isEmpty ? full : srs.speech
            let cue = safeSrsSubtitle(srs.en, fullSentence: full, speech: srs.speech, track: grammar.track, blank: nil, fallback: defaultCue)
            pushCandidate(speech, cue: cue)
        }
        for fc in matchingFlashcards {
            let cue = safeSrsSubtitle(fc.en, fullSentence: fc.jp, speech: fc.jp, track: grammar.track, blank: nil, fallback: defaultCue)
            pushCandidate(fc.jp, cue: cue)
        }
        for ex in grammar.examples {
            let exTrim = ex.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchedSrs = matchingSrs.first { $0.speech.trimmingCharacters(in: .whitespacesAndNewlines) == exTrim }
            let matchedFc = matchingFlashcards.first { $0.jp.trimmingCharacters(in: .whitespacesAndNewlines) == exTrim }
            let rawCue = matchedSrs?.en ?? matchedFc?.en ?? ""
            let cue = safeSrsSubtitle(rawCue, fullSentence: ex, speech: matchedSrs?.speech, track: grammar.track, blank: nil, fallback: defaultCue)
            pushCandidate(ex, cue: cue)
        }

        guard let firstCandidate = candidates.first else {
            return (grammar.title, defaultCue)
        }

        if isSpaceDelimitedLang(langCode) {
            if let ideal = candidates.first(where: {
                let count = $0.sentence.split(separator: " ").count
                return count >= 4 && count <= 10
            }) {
                return (ideal.sentence, ideal.cue)
            }
            if let atLeastFour = candidates.first(where: { $0.sentence.split(separator: " ").count >= 4 }) {
                return (atLeastFour.sentence, atLeastFour.cue)
            }
            return (firstCandidate.sentence, firstCandidate.cue)
        }

        if let idealCjk = candidates.first(where: { $0.sentence.count >= 8 && $0.sentence.count <= 24 }) {
            return (idealCjk.sentence, idealCjk.cue)
        }
        if let decentCjk = candidates.first(where: { $0.sentence.count >= 6 }) {
            return (decentCjk.sentence, decentCjk.cue)
        }
        return (firstCandidate.sentence, firstCandidate.cue)
    }

    private static func buildMeaningChoiceExercise(
        id: String,
        grammar: GrammarPointItem,
        trackGrammar: [GrammarPointItem],
        langCode: String
    ) -> StageExercise {
        let correct = extractCleanMeaning(grammar)
        let sameLevel = trackGrammar
            .filter { $0.id != grammar.id && $0.level == grammar.level }
            .map { extractCleanMeaning($0) }
        let otherLevel = trackGrammar
            .filter { $0.id != grammar.id && $0.level != grammar.level }
            .map { extractCleanMeaning($0) }

        let options = collectFourOptions(
            correct: correct,
            candidates: sameLevel + otherLevel,
            fallbacks: fallbackMeaningsByTrack[grammar.track] ?? [],
            seed: id
        )

        return StageExercise(
            id: id,
            kind: .meaningChoice,
            grammarId: grammar.id,
            prompt: "What does \"\(grammar.title)\" mean?",
            subtitle: grammar.construction.isEmpty ? grammar.pos : grammar.construction,
            targetSpeech: grammar.examples.first ?? grammar.title,
            langCode: langCode,
            options: options,
            correctAnswer: correct,
            explanation: buildGrammarExplanation(grammar),
            hint: grammar.pos.isEmpty ? grammar.construction : grammar.pos
        )
    }

    private static func quizMatchesGrammar(_ quiz: QuizQuestion, _ grammar: GrammarPointItem) -> Bool {
        guard quiz.answer >= 0 && quiz.answer < quiz.options.count else { return false }
        let ans = quiz.options[quiz.answer].trimmingCharacters(in: .whitespacesAndNewlines)
        let core = extractCorePattern(grammar.title).trimmingCharacters(in: .whitespacesAndNewlines)
        return !ans.isEmpty && !core.isEmpty && (ans.contains(core) || core.contains(ans))
    }

    private static func buildFillBlankExercise(
        id: String,
        grammar: GrammarPointItem,
        trackGrammar: [GrammarPointItem],
        trackSrs: [SRSPromptItem],
        trackQuizzes: [QuizQuestion],
        langCode: String
    ) -> StageExercise {
        let matchedSrs = trackSrs.first { $0.grammarId == grammar.id }
        var blankDistractors: [String] = []
        for s in trackSrs {
            let trimmed = s.blank.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.grammarId != grammar.id && !trimmed.isEmpty {
                blankDistractors.append(trimmed)
            }
        }
        for g in trackGrammar where g.id != grammar.id {
            blankDistractors.append(extractCorePattern(g.title))
        }

        if let srs = matchedSrs {
            let options = collectFourOptions(
                correct: srs.blank,
                candidates: blankDistractors,
                fallbacks: fallbackDistractorsByTrack[grammar.track] ?? [],
                seed: id
            )
            let full = "\(srs.before)\(srs.blank)\(srs.after)"
            let speech = srs.speech.isEmpty ? full : srs.speech
            return StageExercise(
                id: id,
                kind: .fillBlank,
                grammarId: grammar.id,
                prompt: "Choose the best pattern to complete the sentence",
                subtitle: safeSrsSubtitle(
                    srs.en,
                    fullSentence: full,
                    speech: srs.speech,
                    track: grammar.track,
                    blank: srs.blank,
                    fallback: extractCleanMeaning(grammar)
                ),
                sentenceBefore: srs.before,
                sentenceAfter: srs.after,
                targetSpeech: speech,
                langCode: langCode,
                options: options,
                correctAnswer: srs.blank,
                explanation: buildGrammarExplanation(grammar),
                hint: srs.hint.isEmpty ? grammar.construction : srs.hint
            )
        }

        let grammarLevel = TrackRoadmap.normalizeTrackLevel(grammar.track, level: grammar.level)
        let matchedQuiz = trackQuizzes.first { q in
            guard let qLvl = q.level, !qLvl.isEmpty else { return false }
            return TrackRoadmap.normalizeTrackLevel(grammar.track, level: qLvl) == grammarLevel
                && quizMatchesGrammar(q, grammar)
        }

        if let quiz = matchedQuiz, quiz.answer >= 0, quiz.answer < quiz.options.count {
            let parts = splitQuizPromptBlank(quiz.prompt)
            let sentenceBefore = parts.count >= 2 ? parts[0] : ""
            let sentenceAfter = parts.count >= 2 ? parts.dropFirst().joined() : ""
            if parts.count >= 2
                && (!sentenceBefore.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || !sentenceAfter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                let correctAnswer = quiz.options[quiz.answer]
                let options = collectFourOptions(
                    correct: correctAnswer,
                    candidates: quiz.options,
                    fallbacks: fallbackDistractorsByTrack[grammar.track] ?? [],
                    seed: id
                )
                return StageExercise(
                    id: id,
                    kind: .fillBlank,
                    grammarId: grammar.id,
                    prompt: "Choose the best pattern to complete the sentence",
                    subtitle: quiz.en,
                    sentenceBefore: sentenceBefore,
                    sentenceAfter: sentenceAfter,
                    targetSpeech: "\(sentenceBefore)\(correctAnswer)\(sentenceAfter)",
                    langCode: langCode,
                    options: options,
                    correctAnswer: correctAnswer,
                    explanation: buildGrammarExplanation(grammar),
                    hint: grammar.construction.isEmpty ? grammar.pos : grammar.construction
                )
            }
        }

        let synth = findSynthesizedBlank(grammar: grammar, preferSecondExample: false)
        let options = collectFourOptions(
            correct: synth.blank,
            candidates: blankDistractors,
            fallbacks: fallbackDistractorsByTrack[grammar.track] ?? [],
            seed: id
        )

        return StageExercise(
            id: id,
            kind: .fillBlank,
            grammarId: grammar.id,
            prompt: "Choose the best pattern to complete the sentence",
            subtitle: extractCleanMeaning(grammar),
            sentenceBefore: synth.before,
            sentenceAfter: synth.after,
            targetSpeech: synth.fullSentence,
            langCode: langCode,
            options: options,
            correctAnswer: synth.blank,
            explanation: buildGrammarExplanation(grammar),
            hint: grammar.construction.isEmpty ? grammar.pos : grammar.construction
        )
    }

    private static func buildListenMatchExercise(
        id: String,
        grammar: GrammarPointItem,
        trackGrammar: [GrammarPointItem],
        trackSrs: [SRSPromptItem],
        trackFlashcards: [FlashcardItem],
        langCode: String
    ) -> StageExercise {
        let matchedSrs = trackSrs.first { $0.grammarId == grammar.id }
        let matchedFc = trackFlashcards.first { $0.pattern == grammar.title }

        let speechCandidates = [
            matchedSrs?.speech.trimmingCharacters(in: .whitespacesAndNewlines),
            matchedFc?.jp.trimmingCharacters(in: .whitespacesAndNewlines),
            grammar.examples.first?.trimmingCharacters(in: .whitespacesAndNewlines),
            grammar.title,
        ]
        let speech = speechCandidates.compactMap { $0 }.first { !$0.isEmpty } ?? grammar.title

        let transCandidates = [
            matchedSrs?.en.trimmingCharacters(in: .whitespacesAndNewlines),
            matchedFc?.en.trimmingCharacters(in: .whitespacesAndNewlines),
        ]
        let translation = transCandidates.compactMap { $0 }.first { !$0.isEmpty } ?? ""

        let useMeaningMode = grammar.track != .toeic
            && !translation.isEmpty
            && translation.lowercased() != speech.lowercased()

        if useMeaningMode {
            var meaningPool: [String] = []
            for s in trackSrs {
                let en = s.en.trimmingCharacters(in: .whitespacesAndNewlines)
                if s.grammarId != grammar.id && !en.isEmpty {
                    meaningPool.append(en)
                }
            }
            for f in trackFlashcards {
                let en = f.en.trimmingCharacters(in: .whitespacesAndNewlines)
                if f.pattern != grammar.title && !en.isEmpty {
                    meaningPool.append(en)
                }
            }
            let options = collectFourOptions(
                correct: translation,
                candidates: meaningPool,
                fallbacks: fallbackMeaningsByTrack[grammar.track] ?? [],
                seed: id
            )
            return StageExercise(
                id: id,
                kind: .listenMatch,
                grammarId: grammar.id,
                prompt: "Listen carefully and choose the matching meaning",
                subtitle: "Tap the speaker to replay normal or slow speed",
                targetSpeech: speech,
                langCode: langCode,
                options: options,
                correctAnswer: translation,
                explanation: "\(speech) — \(translation). \(buildGrammarExplanation(grammar))",
                hint: "Focus on the pattern \"\(grammar.title)\"."
            )
        }

        var sentencePool: [String] = []
        for s in trackSrs {
            let sp = s.speech.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.grammarId != grammar.id && !sp.isEmpty {
                sentencePool.append(sp)
            }
        }
        for g in trackGrammar {
            let ex = g.examples.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if g.id != grammar.id && !ex.isEmpty {
                sentencePool.append(ex)
            }
        }

        let options = collectFourOptions(
            correct: speech,
            candidates: sentencePool,
            fallbacks: trackGrammar.map { $0.examples.first ?? $0.title },
            seed: id
        )

        return StageExercise(
            id: id,
            kind: .listenMatch,
            grammarId: grammar.id,
            prompt: "Listen carefully and choose the sentence you hear",
            subtitle: "Tap the speaker to replay normal or slow speed",
            targetSpeech: speech,
            langCode: langCode,
            options: options,
            correctAnswer: speech,
            explanation: buildGrammarExplanation(grammar),
            hint: "Listen for \"\(grammar.title)\"."
        )
    }

    private static func buildSentenceBuildExercise(
        id: String,
        grammar: GrammarPointItem,
        trackSrs: [SRSPromptItem],
        trackFlashcards: [FlashcardItem],
        langCode: String
    ) -> StageExercise {
        let matchingSrs = trackSrs.filter { $0.grammarId == grammar.id }
        let matchingFc = trackFlashcards.filter { $0.pattern == grammar.title }
        let selected = selectSentenceForWordBank(
            grammar: grammar,
            matchingSrs: matchingSrs,
            matchingFlashcards: matchingFc,
            langCode: langCode
        )

        let orderedTokens = tokenizeSentenceForWordBank(selected.sentence, langCode: langCode)
        let wordBank = deterministicShuffleNonIdentity(orderedTokens, seed: id)

        return StageExercise(
            id: id,
            kind: .sentenceBuild,
            grammarId: grammar.id,
            prompt: "Build the sentence in the right order",
            subtitle: selected.translationCue,
            targetSpeech: selected.sentence,
            langCode: langCode,
            wordBank: wordBank,
            correctAnswer: selected.sentence,
            explanation: buildGrammarExplanation(grammar),
            hint: grammar.construction.isEmpty ? grammar.pos : grammar.construction
        )
    }

    private static func buildTypeAnswerExercise(
        id: String,
        grammar: GrammarPointItem,
        trackSrs: [SRSPromptItem],
        langCode: String
    ) -> StageExercise {
        if let srs = trackSrs.first(where: { $0.grammarId == grammar.id }) {
            let trimmedBlank = srs.blank.trimmingCharacters(in: .whitespacesAndNewlines)
            var accepted: [String] = [trimmedBlank]
            var seen = Set<String>([trimmedBlank])
            for part in srs.blank.split(separator: "/") {
                let t = String(part).trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty && !seen.contains(t) {
                    seen.insert(t)
                    accepted.append(t)
                }
            }
            let full = "\(srs.before)\(srs.blank)\(srs.after)"
            let speech = srs.speech.isEmpty ? full : srs.speech
            return StageExercise(
                id: id,
                kind: .typeAnswer,
                grammarId: grammar.id,
                prompt: "Type the missing grammar pattern",
                subtitle: safeSrsSubtitle(
                    srs.en,
                    fullSentence: full,
                    speech: srs.speech,
                    track: grammar.track,
                    blank: srs.blank,
                    fallback: extractCleanMeaning(grammar)
                ),
                sentenceBefore: srs.before,
                sentenceAfter: srs.after,
                targetSpeech: speech,
                langCode: langCode,
                correctAnswer: trimmedBlank,
                acceptedAnswers: accepted,
                explanation: buildGrammarExplanation(grammar),
                hint: srs.hint.isEmpty ? grammar.construction : srs.hint
            )
        }

        let synth = findSynthesizedBlank(grammar: grammar, preferSecondExample: true)
        var dedupedAccepted: [String] = []
        var seen = Set<String>()
        for a in synth.acceptedAnswers where !a.isEmpty {
            if !seen.contains(a) {
                seen.insert(a)
                dedupedAccepted.append(a)
            }
        }
        return StageExercise(
            id: id,
            kind: .typeAnswer,
            grammarId: grammar.id,
            prompt: "Type the missing grammar pattern",
            subtitle: extractCleanMeaning(grammar),
            sentenceBefore: synth.before,
            sentenceAfter: synth.after,
            targetSpeech: synth.fullSentence,
            langCode: langCode,
            correctAnswer: synth.blank,
            acceptedAnswers: dedupedAccepted,
            explanation: buildGrammarExplanation(grammar),
            hint: grammar.construction.isEmpty ? grammar.pos : grammar.construction
        )
    }

    private static func buildQuizFillBlankExercise(
        id: String,
        quiz: QuizQuestion,
        fallbackGrammar: GrammarPointItem,
        langCode: String
    ) -> StageExercise? {
        guard quiz.answer >= 0 && quiz.answer < quiz.options.count else { return nil }
        let correctAnswer = quiz.options[quiz.answer].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !correctAnswer.isEmpty else { return nil }

        let parts = splitQuizPromptBlank(quiz.prompt)
        guard parts.count >= 2 else { return nil }
        let sentenceBefore = parts[0]
        let sentenceAfter = parts.dropFirst().joined()
        guard !sentenceBefore.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !sentenceAfter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        let options = collectFourOptions(
            correct: correctAnswer,
            candidates: quiz.options,
            fallbacks: fallbackDistractorsByTrack[fallbackGrammar.track] ?? [],
            seed: id
        )

        return StageExercise(
            id: id,
            kind: .fillBlank,
            grammarId: fallbackGrammar.id,
            prompt: "Boss Checkpoint: Complete the sentence",
            subtitle: quiz.en,
            sentenceBefore: sentenceBefore,
            sentenceAfter: sentenceAfter,
            targetSpeech: "\(sentenceBefore)\(correctAnswer)\(sentenceAfter)",
            langCode: langCode,
            options: options,
            correctAnswer: correctAnswer,
            explanation: "\(quiz.cat): \"\(correctAnswer)\" completes \"\(quiz.en)\".",
            hint: quiz.cat
        )
    }

    public static func buildExercisesForStage(
        stage: LessonStage,
        curriculum: StageCurriculumInput
    ) -> [StageExercise] {
        let track = stage.track
        let langCode = curriculum.trackMeta?[track]?.langCode ?? trackLangCodes[track] ?? "ja-JP"

        let trackGrammar = curriculum.grammarPoints.filter { $0.track == track }
        let trackSrs = curriculum.srsItemsByTrack[track] ?? []
        let trackFlashcards = curriculum.flashcardsByTrack[track] ?? []
        let trackQuizBucket = curriculum.quizzesByTrack[track]
        let trackQuizzes = (trackQuizBucket?.daily ?? []) + (trackQuizBucket?.mini ?? [])

        let stageGrammar = stage.grammarIds.compactMap { gid in
            trackGrammar.first { $0.id == gid }
        }

        let fallbackGrammar: [GrammarPointItem]
        if !stageGrammar.isEmpty {
            fallbackGrammar = stageGrammar
        } else {
            let targetNorm = TrackRoadmap.normalizeTrackLevel(track, level: stage.level)
            fallbackGrammar = trackGrammar.filter {
                TrackRoadmap.normalizeTrackLevel(track, level: $0.level) == targetNorm
            }
        }

        guard !fallbackGrammar.isEmpty else { return [] }

        if !stage.isBoss {
            let target = fallbackGrammar[0]
            return [
                buildMeaningChoiceExercise(id: "\(stage.id)-ex-1", grammar: target, trackGrammar: trackGrammar, langCode: langCode),
                buildFillBlankExercise(id: "\(stage.id)-ex-2", grammar: target, trackGrammar: trackGrammar, trackSrs: trackSrs, trackQuizzes: trackQuizzes, langCode: langCode),
                buildListenMatchExercise(id: "\(stage.id)-ex-3", grammar: target, trackGrammar: trackGrammar, trackSrs: trackSrs, trackFlashcards: trackFlashcards, langCode: langCode),
                buildSentenceBuildExercise(id: "\(stage.id)-ex-4", grammar: target, trackSrs: trackSrs, trackFlashcards: trackFlashcards, langCode: langCode),
                buildTypeAnswerExercise(id: "\(stage.id)-ex-5", grammar: target, trackSrs: trackSrs, langCode: langCode),
            ]
        }

        // Boss Checkpoint: 6 mixed exercises covering all grammar points in the level
        func pickGrammar(_ idx: Int) -> GrammarPointItem {
            fallbackGrammar[idx % fallbackGrammar.count]
        }

        let stageNormLevel = TrackRoadmap.normalizeTrackLevel(track, level: stage.level)
        let levelQuizzes = trackQuizzes.filter { q in
            guard let qLvl = q.level, !qLvl.isEmpty else { return false }
            return TrackRoadmap.normalizeTrackLevel(track, level: qLvl) == stageNormLevel
        }

        var exercises: [StageExercise] = [
            buildMeaningChoiceExercise(id: "\(stage.id)-ex-1", grammar: pickGrammar(0), trackGrammar: trackGrammar, langCode: langCode),
            buildFillBlankExercise(id: "\(stage.id)-ex-2", grammar: pickGrammar(1), trackGrammar: trackGrammar, trackSrs: trackSrs, trackQuizzes: trackQuizzes, langCode: langCode),
            buildListenMatchExercise(id: "\(stage.id)-ex-3", grammar: pickGrammar(2), trackGrammar: trackGrammar, trackSrs: trackSrs, trackFlashcards: trackFlashcards, langCode: langCode),
            buildSentenceBuildExercise(id: "\(stage.id)-ex-4", grammar: pickGrammar(3), trackSrs: trackSrs, trackFlashcards: trackFlashcards, langCode: langCode),
        ]

        let ex5Id = "\(stage.id)-ex-5"
        let ex5Target = pickGrammar(4)
        var bossQuiz: StageExercise? = nil
        for q in levelQuizzes {
            guard quizMatchesGrammar(q, ex5Target) else { continue }
            if let candidate = buildQuizFillBlankExercise(id: ex5Id, quiz: q, fallbackGrammar: ex5Target, langCode: langCode) {
                bossQuiz = candidate
                break
            }
        }
        if bossQuiz == nil {
            for q in levelQuizzes {
                guard let matchedGrammar = fallbackGrammar.first(where: { quizMatchesGrammar(q, $0) }) else { continue }
                if let candidate = buildQuizFillBlankExercise(id: ex5Id, quiz: q, fallbackGrammar: matchedGrammar, langCode: langCode) {
                    bossQuiz = candidate
                    break
                }
            }
        }

        exercises.append(
            bossQuiz ?? buildMeaningChoiceExercise(id: ex5Id, grammar: ex5Target, trackGrammar: trackGrammar, langCode: langCode)
        )

        exercises.append(
            buildTypeAnswerExercise(
                id: "\(stage.id)-ex-6",
                grammar: pickGrammar(fallbackGrammar.count - 1),
                trackSrs: trackSrs,
                langCode: langCode
            )
        )

        return exercises
    }

    // MARK: - Answer Checking & Reward Math

    private static func normalizeAnswerForCompare(_ raw: String, stripGrammarMarkers: Bool) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        if stripGrammarMarkers {
            let leadingSet = CharacterSet(charactersIn: "～〜~…・-")
            let trailingSet = CharacterSet(charactersIn: "～〜~…・-。.?？!！")
            while let first = text.unicodeScalars.first, leadingSet.contains(first) {
                text.unicodeScalars.removeFirst()
            }
            while let last = text.unicodeScalars.last, trailingSet.contains(last) {
                text.unicodeScalars.removeLast()
            }
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return text.precomposedStringWithCompatibilityMapping
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    public static func checkStageExerciseAnswer(
        exercise: StageExercise,
        userAnswer: String
    ) -> Bool {
        let trimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        if exercise.kind == .typeAnswer {
            let normUser = normalizeAnswerForCompare(trimmed, stripGrammarMarkers: true)
            guard !normUser.isEmpty else { return false }
            let accepted = [exercise.correctAnswer] + (exercise.acceptedAnswers ?? [])
            return accepted.contains { normalizeAnswerForCompare($0, stripGrammarMarkers: true) == normUser }
        }

        return normalizeAnswerForCompare(trimmed, stripGrammarMarkers: false)
            == normalizeAnswerForCompare(exercise.correctAnswer, stripGrammarMarkers: false)
    }

    public static func calculateStageReward(_ input: StageRewardInput) -> StageRewardResult {
        let safeTotal = max(1, input.totalCount)
        let safeCorrect = max(0, min(safeTotal, input.correctCount))
        let accuracyPct = Int(((Double(safeCorrect) / Double(safeTotal)) * 100.0).rounded())
        let heartsLeft = max(0, input.heartsLeft)
        let passed = accuracyPct >= stagePassAccuracyPct && heartsLeft > 0

        if !passed {
            return StageRewardResult(
                passed: false,
                accuracyPct: accuracyPct,
                stars: 0,
                baseXp: 0,
                comboBonus: 0,
                accuracyBonus: 0,
                firstClearBonus: 0,
                totalXp: 0
            )
        }

        let stars: Int
        if accuracyPct >= 95 {
            stars = 3
        } else if accuracyPct >= 80 {
            stars = 2
        } else {
            stars = 1
        }

        let baseXp = max(0, input.baseXp)
        let comboSteps = max(0, min(10, input.maxCombo - 1))
        let comboBonus = comboSteps * 3
        let accuracyBonus: Int
        if accuracyPct == 100 {
            accuracyBonus = 15
        } else if accuracyPct >= 80 {
            accuracyBonus = 8
        } else {
            accuracyBonus = 0
        }
        let firstClearBonus = input.isFirstClear ? (input.isBoss ? 30 : 15) : 0
        let totalXp = baseXp + comboBonus + accuracyBonus + firstClearBonus

        return StageRewardResult(
            passed: true,
            accuracyPct: accuracyPct,
            stars: stars,
            baseXp: baseXp,
            comboBonus: comboBonus,
            accuracyBonus: accuracyBonus,
            firstClearBonus: firstClearBonus,
            totalXp: totalXp
        )
    }

    // MARK: - Real Calendar Streak & XP Rank

    public static func getLocalDateIso(_ date: Date = Date()) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    private static func parseDateIsoToUtcDate(_ iso: String) -> Date? {
        let trimmed = iso.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: "-")
        guard parts.count == 3,
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]),
              month >= 1, month <= 12,
              day >= 1, day <= 31 else {
            return nil
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal.date(from: DateComponents(year: year, month: month, day: day))
    }

    public static func diffCalendarDays(from fromIso: String, to toIso: String) -> Int {
        guard let fromDate = parseDateIsoToUtcDate(fromIso),
              let toDate = parseDateIsoToUtcDate(toIso) else {
            return 0
        }
        let diffSec = toDate.timeIntervalSince(fromDate)
        return Int((diffSec / 86_400.0).rounded())
    }

    public static func reconcileStreakOnLaunch(
        state: StreakStateInput,
        todayIso: String = getLocalDateIso(),
        vacationMode: Bool = false
    ) -> StreakSnapshot {
        let dailyXpGoal = max(10, state.dailyXpGoal > 0 ? state.dailyXpGoal : defaultDailyXpGoal)
        let streakFreezes = max(0, state.streakFreezes)
        let baseStreak = max(0, state.streakDays)
        let longestStreak = max(baseStreak, max(0, state.longestStreak))
        let lastStreakDate: String? = state.lastStreakDate.flatMap { raw in
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.count >= 10 ? String(t.prefix(10)) : nil
        }

        guard let lastDate = lastStreakDate else {
            return StreakSnapshot(
                streakDays: baseStreak,
                longestStreak: longestStreak,
                xpToday: max(0, state.xpToday),
                dailyXpGoal: dailyXpGoal,
                lastStreakDate: nil,
                streakFreezes: streakFreezes,
                completedToday: false,
                streakExtendedToday: false,
                freezeUsed: false
            )
        }

        let gap = diffCalendarDays(from: lastDate, to: todayIso)

        if gap <= 0 {
            return StreakSnapshot(
                streakDays: baseStreak,
                longestStreak: longestStreak,
                xpToday: max(0, state.xpToday),
                dailyXpGoal: dailyXpGoal,
                lastStreakDate: lastDate,
                streakFreezes: streakFreezes,
                completedToday: baseStreak > 0,
                streakExtendedToday: false,
                freezeUsed: false
            )
        }

        if gap == 1 {
            return StreakSnapshot(
                streakDays: baseStreak,
                longestStreak: longestStreak,
                xpToday: 0,
                dailyXpGoal: dailyXpGoal,
                lastStreakDate: lastDate,
                streakFreezes: streakFreezes,
                completedToday: false,
                streakExtendedToday: false,
                freezeUsed: false
            )
        }

        if gap == 2 {
            let protectedStreak = (vacationMode || streakFreezes > 0) ? baseStreak : 0
            return StreakSnapshot(
                streakDays: protectedStreak,
                longestStreak: longestStreak,
                xpToday: 0,
                dailyXpGoal: dailyXpGoal,
                lastStreakDate: lastDate,
                streakFreezes: streakFreezes,
                completedToday: false,
                streakExtendedToday: false,
                freezeUsed: false
            )
        }

        return StreakSnapshot(
            streakDays: vacationMode ? baseStreak : 0,
            longestStreak: longestStreak,
            xpToday: 0,
            dailyXpGoal: dailyXpGoal,
            lastStreakDate: lastDate,
            streakFreezes: streakFreezes,
            completedToday: false,
            streakExtendedToday: false,
            freezeUsed: false
        )
    }

    public static func applyDailyActivity(
        state: StreakStateInput,
        gainedXp: Int,
        todayIso: String = getLocalDateIso(),
        vacationMode: Bool = false,
        countsAsActivity: Bool = false
    ) -> StreakUpdateResult {
        let safeGainedXp = max(0, gainedXp)
        let dailyXpGoal = max(10, state.dailyXpGoal > 0 ? state.dailyXpGoal : defaultDailyXpGoal)
        let baseStreak = max(0, state.streakDays)
        let baseLongest = max(baseStreak, max(0, state.longestStreak))
        var streakFreezes = max(0, state.streakFreezes)
        let lastStreakDate: String? = state.lastStreakDate.flatMap { raw in
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.count >= 10 ? String(t.prefix(10)) : nil
        }

        if safeGainedXp <= 0 && !countsAsActivity {
            let reconciled = reconcileStreakOnLaunch(state: state, todayIso: todayIso, vacationMode: vacationMode)
            return StreakUpdateResult(
                nextState: reconciled,
                streakExtendedToday: false,
                freezeUsed: false,
                dailyGoalJustReached: false
            )
        }

        let isSameDay: Bool
        if let lastDate = lastStreakDate {
            isSameDay = diffCalendarDays(from: lastDate, to: todayIso) <= 0
        } else {
            isSameDay = false
        }
        let prevXpToday = (lastStreakDate == nil || isSameDay) ? max(0, state.xpToday) : 0
        let nextXpToday = prevXpToday + safeGainedXp
        let dailyGoalJustReached = prevXpToday < dailyXpGoal && nextXpToday >= dailyXpGoal

        var nextStreakDays = baseStreak
        var streakExtendedToday = false
        var freezeUsed = false

        if lastStreakDate == nil {
            if baseStreak > 0 {
                nextStreakDays = baseStreak
                streakExtendedToday = false
            } else {
                nextStreakDays = 1
                streakExtendedToday = true
            }
        } else if baseStreak == 0 {
            nextStreakDays = 1
            streakExtendedToday = true
        } else if let lastDate = lastStreakDate {
            let gap = diffCalendarDays(from: lastDate, to: todayIso)
            if gap <= 0 {
                nextStreakDays = baseStreak
                streakExtendedToday = false
            } else if gap == 1 {
                nextStreakDays = baseStreak + 1
                streakExtendedToday = true
            } else if gap == 2 {
                if vacationMode {
                    nextStreakDays = baseStreak + 1
                    streakExtendedToday = true
                } else if streakFreezes > 0 {
                    streakFreezes -= 1
                    nextStreakDays = baseStreak + 1
                    streakExtendedToday = true
                    freezeUsed = true
                } else {
                    nextStreakDays = 1
                    streakExtendedToday = true
                }
            } else {
                if vacationMode {
                    nextStreakDays = baseStreak + 1
                    streakExtendedToday = true
                } else {
                    nextStreakDays = 1
                    streakExtendedToday = true
                }
            }
        }

        let nextLongestStreak = max(baseLongest, nextStreakDays)
        let nextLastStreakDate: String = {
            if let prev = lastStreakDate, diffCalendarDays(from: prev, to: todayIso) < 0 {
                return prev
            }
            return todayIso
        }()

        let nextState = StreakSnapshot(
            streakDays: nextStreakDays,
            longestStreak: nextLongestStreak,
            xpToday: nextXpToday,
            dailyXpGoal: dailyXpGoal,
            lastStreakDate: nextLastStreakDate,
            streakFreezes: streakFreezes,
            completedToday: true,
            streakExtendedToday: streakExtendedToday,
            freezeUsed: freezeUsed
        )

        return StreakUpdateResult(
            nextState: nextState,
            streakExtendedToday: streakExtendedToday,
            freezeUsed: freezeUsed,
            dailyGoalJustReached: dailyGoalJustReached
        )
    }

    public static func calculateXpLevelInfo(totalXp: Int) -> XPLevelInfo {
        let safeXp = max(0, totalXp)
        let level = (safeXp / xpPerLevel) + 1
        let xpIntoLevel = safeXp % xpPerLevel
        let titleIndex = min(sakuraLevelTitles.count - 1, max(0, level - 1))
        let progressPct = Int(((Double(xpIntoLevel) / Double(xpPerLevel)) * 100.0).rounded())

        return XPLevelInfo(
            level: level,
            title: sakuraLevelTitles[titleIndex],
            xpIntoLevel: xpIntoLevel,
            xpForNextLevel: xpPerLevel,
            progressPct: progressPct
        )
    }
}
