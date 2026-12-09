// Port of src/utils/srsEngine.ts
// Evidence: apps/Cat-learn/src/utils/srsEngine.ts, apps/Cat-learn/src/utils/srsEngine.test.ts

import Foundation

public enum SRSEngine {
    // Evidence: src/utils/srsEngine.ts BASE_INTERVAL_HOURS (L45-50)
    private static let baseHoursAgain: Double = 1.0 / 6.0 // 10m
    private static let baseHoursHard: Double = 12.0       // 12h
    private static let baseHoursGood: Double = 48.0       // 2d
    private static let baseHoursEasy: Double = 120.0      // 5d

    // Port of formatIntervalHours (src/utils/srsEngine.ts L52-62)
    public static func formatIntervalHours(_ hours: Double) -> String {
        if hours < 1.0 {
            let mins = max(1, Int((hours * 60.0).rounded()))
            return "\(mins)m"
        }
        if hours < 24.0 {
            return "\(Int(hours.rounded()))h"
        }
        let days = max(1.0, ((hours / 24.0) * 10.0).rounded() / 10.0)
        if days.truncatingRemainder(dividingBy: 1.0) == 0.0 {
            return "\(Int(days))d"
        }
        return String(format: "%.1fd", days)
    }

    // Port of getIntervalLabels (src/utils/srsEngine.ts L64-77)
    public static func getIntervalLabels(
        stageNum: Int,
        multiplier: SRSMultiplier
    ) -> [SRSRating: String] {
        let mult = multiplier.numericValue
        let stageFactor = max(1.0, 1.0 + Double(max(1, stageNum) - 4) * 0.25)

        return [
            .again: formatIntervalHours(baseHoursAgain),
            .hard: formatIntervalHours(baseHoursHard * mult),
            .good: formatIntervalHours(baseHoursGood * mult * stageFactor),
            .easy: formatIntervalHours(baseHoursEasy * mult * stageFactor),
        ]
    }

    // Port of applySrsReview (src/utils/srsEngine.ts L79-123)
    public static func applySRSReview(
        srsStageNum: Int,
        score: Int,
        reviewsCount: Int,
        rating: SRSRating,
        multiplier: SRSMultiplier,
        nowIso: String? = nil
    ) -> GrammarProgressEntry {
        let labels = getIntervalLabels(stageNum: srsStageNum, multiplier: multiplier)
        var nextStageNum = srsStageNum
        var nextScore = score
        var correctDelta = 0

        switch rating {
        case .again:
            nextStageNum = max(1, srsStageNum - 1)
            nextScore = max(25, score - 15)
        case .hard:
            nextStageNum = min(10, srsStageNum)
            nextScore = min(100, score + 4)
            correctDelta = 1
        case .good:
            nextStageNum = min(10, srsStageNum + 1)
            nextScore = min(100, score + 10)
            correctDelta = 1
        case .easy:
            nextStageNum = min(10, srsStageNum + 2)
            nextScore = min(100, score + 16)
            correctDelta = 1
        }

        let status: GrammarStatus = nextStageNum >= 6 ? .mastered : .pending
        let srsStage = nextStageNum >= 6 ? "Master" : "SRS Stage \(nextStageNum)"
        let timestamp = nowIso ?? ISO8601DateFormatter().string(from: Date())

        return GrammarProgressEntry(
            srsStageNum: nextStageNum,
            srsStage: srsStage,
            score: nextScore,
            status: status,
            reviewsCount: reviewsCount + 1,
            correctCount: correctDelta,
            lastReviewedAt: timestamp,
            nextDueLabel: labels[rating] ?? "2d"
        )
    }

    // Port of mergeGrammarWithProgress (src/utils/srsEngine.ts L125-139)
    public static func mergeGrammarWithProgress(
        _ base: GrammarPointItem,
        override entry: GrammarProgressEntry?
    ) -> GrammarPointItem {
        guard let entry = entry else { return base }
        var copy = base
        copy.srsStageNum = entry.srsStageNum
        copy.srsStage = entry.srsStage
        copy.score = entry.score
        copy.status = entry.status
        copy.reviewsCount = entry.reviewsCount
        let clamped = min(100, max(50, entry.score))
        copy.retention = String(format: "%.1f%%", Double(clamped))
        return copy
    }

    // Port of calculateRetentionBreakdown (src/utils/srsEngine.ts L141-189)
    public static func calculateRetentionBreakdown(_ items: [GrammarPointItem]) -> RetentionBreakdown {
        if items.isEmpty {
            return RetentionBreakdown(
                retentionPct: 84.5,
                masteredPct: 55,
                learningPct: 21,
                newPct: 10,
                masteredCount: 0,
                pendingCount: 0,
                totalReviews: 0
            )
        }

        var mastered = 0
        var learning = 0
        var stageNew = 0
        var scoreSum = 0
        var totalReviews = 0

        for item in items {
            scoreSum += item.score
            totalReviews += item.reviewsCount
            if item.srsStageNum >= 6 || item.status == .mastered {
                mastered += 1
            } else if item.srsStageNum >= 2 {
                learning += 1
            } else {
                stageNew += 1
            }
        }

        let total = Double(items.count)
        let masteredPct = Int(((Double(mastered) / total) * 100.0).rounded())
        let learningPct = Int(((Double(learning) / total) * 100.0).rounded())
        let rawNewPct = max(0, 100 - masteredPct - learningPct)
        let retentionPct = (((Double(scoreSum) / total) * 10.0).rounded()) / 10.0

        return RetentionBreakdown(
            retentionPct: retentionPct,
            masteredPct: masteredPct,
            learningPct: learningPct,
            newPct: stageNew > 0 ? max(1, rawNewPct) : rawNewPct,
            masteredCount: mastered,
            pendingCount: items.count - mastered,
            totalReviews: totalReviews
        )
    }

    // Port of evaluatePronunciationMatch (src/utils/srsEngine.ts L191-219)
    public static func evaluatePronunciationMatch(expected: String, heard: String) -> Int {
        let stripSet = CharacterSet.whitespacesAndNewlines
            .union(CharacterSet(charactersIn: "「」『』.,!?。、！？'\"()（）-"))

        func clean(_ input: String) -> [Character] {
            let lowered = input.lowercased()
            return lowered.unicodeScalars
                .filter { !stripSet.contains($0) }
                .map { Character($0) }
        }

        let charsA = clean(expected)
        let charsB = clean(heard)
        if charsA.isEmpty || charsB.isEmpty {
            return 0
        }
        if charsA == charsB {
            return 99
        }

        var counts: [Character: Int] = [:]
        for ch in charsA {
            counts[ch, default: 0] += 1
        }
        var shared = 0
        for ch in charsB {
            if let c = counts[ch], c > 0 {
                shared += 1
                counts[ch] = c - 1
            }
        }
        let dice = Double(2 * shared) / Double(charsA.count + charsB.count)
        let pct = Int((dice * 100.0).rounded())
        return max(35, min(99, pct))
    }

    // Port of calculateLearnerLevel (src/utils/srsEngine.ts L221-237)
    public static func calculateLearnerLevel(xp: Int) -> LearnerLevelInfo {
        let safeXP = max(0, xp)
        let perLevel = 200
        let level = (safeXP / perLevel) + 1
        let xpIntoLevel = safeXP % perLevel
        let progressPct = Int(((Double(xpIntoLevel) / Double(perLevel)) * 100.0).rounded())
        return LearnerLevelInfo(
            level: level,
            xpIntoLevel: xpIntoLevel,
            xpForNextLevel: perLevel,
            progressPct: progressPct
        )
    }
}
