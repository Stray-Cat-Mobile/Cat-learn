// Port of src/utils/srsEngine.ts
// Evidence: apps/Cat-learn/src/utils/srsEngine.ts, apps/Cat-learn/src/utils/srsEngine.test.ts

import Foundation

public enum SRSEngine {
    // Evidence: src/utils/srsEngine.ts BASE_INTERVAL_HOURS (L55-60)
    private static let baseHoursAgain: Double = 1.0 / 6.0 // 10m
    private static let baseHoursHard: Double = 12.0       // 12h
    private static let baseHoursGood: Double = 48.0       // 2d
    private static let baseHoursEasy: Double = 120.0      // 5d

    public static func formatISO8601(_ date: Date) -> String {
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fmt.string(from: date)
    }

    public static func parseISO8601(_ string: String?) -> Date? {
        guard let raw = string?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        let frac = ISO8601DateFormatter()
        frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = frac.date(from: raw) {
            return d
        }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: raw)
    }

    // Port of formatIntervalHours (src/utils/srsEngine.ts L62-72)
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

    // Port of getIntervalHours (src/utils/srsEngine.ts L74-87)
    public static func getIntervalHours(
        stageNum: Int,
        multiplier: SRSMultiplier
    ) -> [SRSRating: Double] {
        let mult = multiplier.numericValue
        let stageFactor = max(1.0, 1.0 + Double(max(1, stageNum) - 4) * 0.25)

        return [
            .again: baseHoursAgain,
            .hard: baseHoursHard * mult,
            .good: baseHoursGood * mult * stageFactor,
            .easy: baseHoursEasy * mult * stageFactor,
        ]
    }

    // Port of getIntervalLabels (src/utils/srsEngine.ts L89-100)
    public static func getIntervalLabels(
        stageNum: Int,
        multiplier: SRSMultiplier
    ) -> [SRSRating: String] {
        let hours = getIntervalHours(stageNum: stageNum, multiplier: multiplier)
        return [
            .again: formatIntervalHours(hours[.again] ?? baseHoursAgain),
            .hard: formatIntervalHours(hours[.hard] ?? baseHoursHard),
            .good: formatIntervalHours(hours[.good] ?? baseHoursGood),
            .easy: formatIntervalHours(hours[.easy] ?? baseHoursEasy),
        ]
    }

    private static func computeDueAtIso(nowIso: String, intervalHours: Double) -> String {
        let baseDate = parseISO8601(nowIso) ?? Date()
        let deltaSeconds = (intervalHours * 3600.0).rounded()
        return formatISO8601(baseDate.addingTimeInterval(deltaSeconds))
    }

    public static func estimateDueAtIso(
        lastReviewedAt: String,
        stageNum: Int,
        multiplier: SRSMultiplier
    ) -> String {
        let preStage = max(1, stageNum - 1)
        let intervalHours = getIntervalHours(stageNum: preStage, multiplier: multiplier)[.good] ?? baseHoursGood
        return computeDueAtIso(nowIso: lastReviewedAt, intervalHours: intervalHours)
    }

    private static func advanceStageAndScore(
        currentStageNum: Int,
        currentScore: Int,
        rating: SRSRating
    ) -> (nextStageNum: Int, nextScore: Int, correctDelta: Int) {
        switch rating {
        case .again:
            return (
                max(1, currentStageNum - 1),
                max(25, currentScore - 15),
                0
            )
        case .hard:
            return (
                min(10, currentStageNum),
                min(100, currentScore + 4),
                1
            )
        case .good:
            return (
                min(10, currentStageNum + 1),
                min(100, currentScore + 10),
                1
            )
        case .easy:
            return (
                min(10, currentStageNum + 2),
                min(100, currentScore + 16),
                1
            )
        }
    }

    // Port of applySrsReview (src/utils/srsEngine.ts L141-175)
    public static func applySRSReview(
        srsStageNum: Int,
        score: Int,
        reviewsCount: Int,
        correctCount: Int = 0,
        rating: SRSRating,
        multiplier: SRSMultiplier,
        nowIso: String? = nil
    ) -> GrammarProgressEntry {
        let hoursMap = getIntervalHours(stageNum: srsStageNum, multiplier: multiplier)
        let intervalHours = hoursMap[rating] ?? baseHoursGood
        let nextDueLabel = formatIntervalHours(intervalHours)
        let timestamp = nowIso ?? formatISO8601(Date())
        let dueAt = computeDueAtIso(nowIso: timestamp, intervalHours: intervalHours)
        let advanced = advanceStageAndScore(
            currentStageNum: srsStageNum,
            currentScore: score,
            rating: rating
        )

        let status: GrammarStatus = advanced.nextStageNum >= 6 ? .mastered : .pending
        let srsStage = advanced.nextStageNum >= 6 ? "Master" : "SRS Stage \(advanced.nextStageNum)"
        let prevCorrect = max(0, correctCount)

        return GrammarProgressEntry(
            srsStageNum: advanced.nextStageNum,
            srsStage: srsStage,
            score: advanced.nextScore,
            status: status,
            reviewsCount: max(0, reviewsCount) + 1,
            correctCount: prevCorrect + advanced.correctDelta,
            lastReviewedAt: timestamp,
            dueAt: dueAt,
            nextDueLabel: nextDueLabel
        )
    }

    // Port of applyFlashcardSrsReview (src/utils/srsEngine.ts L177-200)
    public static func applyFlashcardSRSReview(
        srsStageNum: Int?,
        reviewsCount: Int?,
        correctCount: Int?,
        rating: SRSRating,
        multiplier: SRSMultiplier,
        nowIso: String? = nil
    ) -> FlashcardProgressEntry {
        let stageNum = max(1, srsStageNum ?? 1)
        let hoursMap = getIntervalHours(stageNum: stageNum, multiplier: multiplier)
        let intervalHours = hoursMap[rating] ?? baseHoursGood
        let timestamp = nowIso ?? formatISO8601(Date())
        let advanced = advanceStageAndScore(
            currentStageNum: stageNum,
            currentScore: 0,
            rating: rating
        )

        return FlashcardProgressEntry(
            srsStageNum: advanced.nextStageNum,
            reviewsCount: max(0, reviewsCount ?? 0) + 1,
            correctCount: max(0, correctCount ?? 0) + advanced.correctDelta,
            lastReviewedAt: timestamp,
            dueAt: computeDueAtIso(nowIso: timestamp, intervalHours: intervalHours),
            nextDueLabel: formatIntervalHours(intervalHours)
        )
    }

    // Port of isItemDue (src/utils/srsEngine.ts L202-213)
    public static func isItemDue(
        dueAt: String?,
        now: Date = Date(),
        vacationMode: Bool = false
    ) -> Bool {
        if vacationMode { return false }
        guard let dueAt = dueAt, !dueAt.isEmpty else { return true }
        guard let dueDate = parseISO8601(dueAt) else { return true }
        return dueDate <= now
    }

    public static func isItemDue(
        dueAt: String?,
        nowIso: String,
        vacationMode: Bool = false
    ) -> Bool {
        let nowDate = parseISO8601(nowIso) ?? Date()
        return isItemDue(dueAt: dueAt, now: nowDate, vacationMode: vacationMode)
    }

    // Port of getDueGrammarItems (src/utils/srsEngine.ts L215-230)
    public static func getDueGrammarItems(
        _ items: [GrammarPointItem],
        progress: [String: GrammarProgressEntry] = [:],
        now: Date = Date(),
        vacationMode: Bool = false,
        includeUnstartedPending: Bool = true
    ) -> [GrammarPointItem] {
        if vacationMode { return [] }
        return items.filter { item in
            let entry = progress[item.id]
            if entry == nil && !includeUnstartedPending {
                return false
            }
            let dueAt = entry?.dueAt ?? item.dueAt
            if let dueAt = dueAt, !dueAt.isEmpty {
                return isItemDue(dueAt: dueAt, now: now, vacationMode: vacationMode)
            }
            return item.status != .mastered
        }
    }

    // Port of mergeGrammarWithProgress (src/utils/srsEngine.ts L232-257)
    public static func mergeGrammarWithProgress(
        _ base: GrammarPointItem,
        override entry: GrammarProgressEntry?
    ) -> GrammarPointItem {
        guard let entry = entry else { return base }
        var copy = base
        copy.srsStageNum = entry.srsStageNum
        copy.srsStage = entry.srsStage
        let clampedScore = min(100, max(0, entry.score))
        copy.score = clampedScore
        copy.status = entry.status
        copy.reviewsCount = entry.reviewsCount
        copy.correctCount = entry.correctCount
        copy.dueAt = entry.dueAt
        let retentionPct: Double
        if entry.reviewsCount > 0 {
            let ratio = Double(max(0, entry.correctCount)) / Double(entry.reviewsCount)
            retentionPct = min(100.0, max(0.0, (ratio * 1000.0).rounded() / 10.0))
        } else {
            retentionPct = Double(clampedScore)
        }
        copy.retention = String(format: "%.1f%%", retentionPct)
        return copy
    }

    // Port of calculateRetentionBreakdown (src/utils/srsEngine.ts L259-327)
    public static func calculateRetentionBreakdown(_ items: [GrammarPointItem]) -> RetentionBreakdown {
        if items.isEmpty {
            return RetentionBreakdown(
                retentionPct: 0.0,
                masteredPct: 0,
                learningPct: 0,
                newPct: 0,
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
        var reviewedCount = 0
        var reviewedWithCorrectCount = 0
        var sumCorrect = 0
        var sumReviewed = 0

        for item in items {
            scoreSum += item.score
            totalReviews += item.reviewsCount
            if item.reviewsCount > 0 {
                reviewedCount += 1
                if let cc = item.correctCount {
                    reviewedWithCorrectCount += 1
                    sumCorrect += max(0, cc)
                    sumReviewed += item.reviewsCount
                }
            }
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

        let retentionPct: Double
        if reviewedCount > 0 {
            if reviewedWithCorrectCount == reviewedCount && sumReviewed > 0 {
                let ratio = Double(sumCorrect) / Double(sumReviewed)
                retentionPct = min(100.0, max(0.0, (ratio * 1000.0).rounded() / 10.0))
            } else {
                retentionPct = min(100.0, max(0.0, ((Double(scoreSum) / total) * 10.0).rounded() / 10.0))
            }
        } else {
            retentionPct = 0.0
        }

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

    // Port of evaluatePronunciationMatch (src/utils/srsEngine.ts L329-357)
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

    // Port of calculateLearnerLevel (src/utils/srsEngine.ts L359-375)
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
