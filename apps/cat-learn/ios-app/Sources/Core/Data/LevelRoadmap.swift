// Port of src/utils/levelRoadmap.ts
// Evidence: apps/Cat-learn/src/utils/levelRoadmap.ts

import Foundation

public enum TrackRoadmap {
    public static let trackLevels: [TrackKey: [String]] = [
        .jlpt: ["JLPT N5", "JLPT N4", "JLPT N3", "JLPT N2", "JLPT N1"],
        .toeic: ["TOEIC 450", "TOEIC 600", "TOEIC 750", "TOEIC 900"],
        .hsk: ["HSK 1", "HSK 2", "HSK 3", "HSK 4", "HSK 5", "HSK 6"],
        .topik: ["TOPIK I (1-2)", "TOPIK II (3-4)", "TOPIK II (5-6)"],
    ]

    public static let defaultLevelByTrack: [TrackKey: String] = [
        .jlpt: "JLPT N5",
        .toeic: "TOEIC 450",
        .hsk: "HSK 1",
        .topik: "TOPIK I (1-2)",
    ]

    public static let levelDescriptions: [TrackKey: [String: String]] = [
        .jlpt: [
            "JLPT N5": "Core particles, basic verb & adjective conjugation, and everyday expressions.",
            "JLPT N4": "Conversational forms, potential, volitional, and giving/receiving verbs.",
            "JLPT N3": "Intermediate nuance, moral obligation, cause/effect, and natural dialogue.",
            "JLPT N2": "Formal written structures, news grammar, and business Japanese expressions.",
            "JLPT N1": "Advanced literary, academic, and nuanced native-level grammar patterns.",
        ],
        .toeic: [
            "TOEIC 450": "Essential workplace tenses, subject-verb agreement, and core office vocabulary.",
            "TOEIC 600": "Conditionals, relative clauses, passive voice, and everyday business emails.",
            "TOEIC 750": "Contrast connectors, modal obligations, Part 5 traps, and project reports.",
            "TOEIC 900": "Executive idioms, inversion, subjunctive mood, and complex contract language.",
        ],
        .hsk: [
            "HSK 1": "Basic SVO word order, 是/有, question particles, and foundational words.",
            "HSK 2": "Aspect markers 了/着/过, comparisons with 比, and daily routines.",
            "HSK 3": "Directional complements, basic 把 structures, and multi-clause narratives.",
            "HSK 4": "Correlative conjunctions, full 把 disposal sentences, and intermediate fluency.",
            "HSK 5": "Formal connectors, rhetorical patterns, and newspaper/essay comprehension.",
            "HSK 6": "Classical literary markers, compressed idioms, and near-native expression.",
        ],
        .topik: [
            "TOPIK I (1-2)": "Essential particles, polite -아/어요 endings, and basic daily connectors.",
            "TOPIK II (3-4)": "Intermediate cause/effect, addition connectors, and essay structures.",
            "TOPIK II (5-6)": "Advanced formal endings, academic discourse, and nuanced literary patterns.",
        ],
    ]

    private static let levelAliases: [TrackKey: [String: String]] = [
        .jlpt: [
            "n5": "JLPT N5",
            "jlpt n5": "JLPT N5",
            "n4": "JLPT N4",
            "jlpt n4": "JLPT N4",
            "n3": "JLPT N3",
            "jlpt n3": "JLPT N3",
            "n2": "JLPT N2",
            "jlpt n2": "JLPT N2",
            "n1": "JLPT N1",
            "jlpt n1": "JLPT N1",
        ],
        .toeic: [
            "450": "TOEIC 450",
            "toeic 450": "TOEIC 450",
            "600": "TOEIC 600",
            "toeic 600": "TOEIC 600",
            "750": "TOEIC 750",
            "toeic 750": "TOEIC 750",
            "900": "TOEIC 900",
            "toeic 900": "TOEIC 900",
        ],
        .hsk: [
            "1": "HSK 1",
            "hsk1": "HSK 1",
            "hsk 1": "HSK 1",
            "2": "HSK 2",
            "hsk2": "HSK 2",
            "hsk 2": "HSK 2",
            "3": "HSK 3",
            "hsk3": "HSK 3",
            "hsk 3": "HSK 3",
            "4": "HSK 4",
            "hsk4": "HSK 4",
            "hsk 4": "HSK 4",
            "5": "HSK 5",
            "hsk5": "HSK 5",
            "hsk 5": "HSK 5",
            "6": "HSK 6",
            "hsk6": "HSK 6",
            "hsk 6": "HSK 6",
        ],
        .topik: [
            "topik i": "TOPIK I (1-2)",
            "topik 1": "TOPIK I (1-2)",
            "topik 2": "TOPIK I (1-2)",
            "topik i (1-2)": "TOPIK I (1-2)",
            "topik ii": "TOPIK II (3-4)",
            "topik 3": "TOPIK II (3-4)",
            "topik 4": "TOPIK II (3-4)",
            "topik ii (3-4)": "TOPIK II (3-4)",
            "topik 5": "TOPIK II (5-6)",
            "topik 6": "TOPIK II (5-6)",
            "topik ii (5-6)": "TOPIK II (5-6)",
        ],
    ]

    public static func resolveKnownLevel(track: TrackKey, level: String?) -> String? {
        guard let raw = level else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let levels = trackLevels[track] ?? trackLevels[.jlpt]!
        if levels.contains(trimmed) {
            return trimmed
        }
        let collapsed = trimmed.lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        if let alias = levelAliases[track]?[collapsed], levels.contains(alias) {
            return alias
        }
        return levels.first { $0.lowercased() == collapsed }
    }

    public static func getTrackLevels(_ track: TrackKey) -> [String] {
        trackLevels[track] ?? trackLevels[.jlpt]!
    }

    public static func normalizeTrackLevel(_ track: TrackKey, level: String?) -> String {
        resolveKnownLevel(track: track, level: level) ?? defaultLevelByTrack[track]!
    }

    public static func getLevelIndex(_ track: TrackKey, level: String?) -> Int {
        guard let resolved = resolveKnownLevel(track: track, level: level) else {
            return -1
        }
        let levels = trackLevels[track] ?? trackLevels[.jlpt]!
        return levels.firstIndex(of: resolved) ?? -1
    }

    public static func isLevelUnlocked(
        track: TrackKey,
        itemLevel: String?,
        currentLevel: String?
    ) -> Bool {
        guard let raw = itemLevel else { return true }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.lowercased() == "custom" {
            return true
        }
        let itemIdx = getLevelIndex(track, level: trimmed)
        if itemIdx < 0 {
            return true
        }
        let normalizedCurrent = normalizeTrackLevel(track, level: currentLevel)
        let currentIdx = getLevelIndex(track, level: normalizedCurrent)
        return itemIdx <= currentIdx
    }

    public static func getNextLevel(_ track: TrackKey, currentLevel: String?) -> String? {
        let levels = trackLevels[track] ?? trackLevels[.jlpt]!
        let normalized = normalizeTrackLevel(track, level: currentLevel)
        guard let idx = levels.firstIndex(of: normalized) else {
            return levels.first
        }
        let nextIdx = idx + 1
        guard nextIdx < levels.count else {
            return nil
        }
        return levels[nextIdx]
    }

    public static func normalizeLevelMap(_ raw: [TrackKey: String]?) -> [TrackKey: String] {
        [
            .jlpt: normalizeTrackLevel(.jlpt, level: raw?[.jlpt]),
            .toeic: normalizeTrackLevel(.toeic, level: raw?[.toeic]),
            .hsk: normalizeTrackLevel(.hsk, level: raw?[.hsk]),
            .topik: normalizeTrackLevel(.topik, level: raw?[.topik]),
        ]
    }

    public static func normalizeLevelMap(fromStringDict raw: [String: String]?) -> [TrackKey: String] {
        var typed: [TrackKey: String] = [:]
        if let raw = raw {
            for (k, v) in raw {
                if let track = TrackKey(rawValue: k) {
                    typed[track] = v
                }
            }
        }
        return normalizeLevelMap(typed)
    }

    public static func description(for track: TrackKey, level: String) -> String {
        let normalized = normalizeTrackLevel(track, level: level)
        return levelDescriptions[track]?[normalized] ?? ""
    }
}

public typealias TrackLevelHelper = TrackRoadmap
