// Port of src/views/StatsView.tsx
// Evidence: apps/Cat-learn/src/views/StatsView.tsx

import SwiftUI

public struct StatsView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    private var meta: TrackMeta { store.currentTrackMeta }
    private var stats: TrackStatsSummary { store.trackStats }

    private var trackGrammar: [GrammarPointItem] {
        store.grammarPoints.filter {
            $0.track == store.activeTrack && store.isGrammarUnlocked($0)
        }
    }

    private var isFreshEmpty: Bool {
        store.isFreshStart && stats.totalReviews == 0
    }

    private var breakdown: RetentionBreakdown {
        RetentionBreakdown(
            retentionPct: stats.retentionPct,
            masteredPct: stats.masteredPct,
            learningPct: stats.learningPct,
            newPct: stats.newPct,
            masteredCount: stats.masteredCount,
            pendingCount: stats.pendingCount,
            totalReviews: stats.totalReviews
        )
    }

    private var totalTrackChars: Int {
        let raw = store.curriculumKanjiVocab(for: store.activeTrack).chars
        let unlocked = raw.filter { store.isLevelUnlocked(track: store.activeTrack, itemLevel: $0.level) }
        return unlocked.isEmpty ? raw.count : unlocked.count
    }

    private var trackPracticedCount: Int {
        let prefix = "\(store.activeTrack.rawValue):"
        return store.practicedChars.filter { $0.hasPrefix(prefix) }.count
    }

    private var trackQuizAttempts: [QuizAttempt] {
        store.quizAttempts.filter { $0.track == store.activeTrack }
    }

    private var avgQuizPct: Int? {
        guard !trackQuizAttempts.isEmpty else { return nil }
        let sum = trackQuizAttempts.reduce(0) { $0 + $1.pct }
        return Int((Double(sum) / Double(trackQuizAttempts.count)).rounded())
    }

    private var trackListening: [ListeningProgress] {
        store.listeningProgress.filter { $0.track == store.activeTrack }
    }

    private var listeningPassedCount: Int {
        trackListening.filter(\.comprehensionPassed).count
    }

    private var bestShadowScore: Int {
        trackListening.reduce(0) { max($0, $1.bestShadowScore) }
    }

    private var activeWeekDays: Int {
        store.weeklyCheckins.filter { $0 }.count
    }

    private var trackHistoryCount: Int {
        store.studyHistory.filter { $0.track == store.activeTrack }.count
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                TrackSwitcherView(store: store, palette: palette)
                pathMasteryCard
                statTilesRow
                activityBreakdownSection
                donutSection
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            MainAppBarView(title: "Stats", store: store, palette: palette)
        }
    }

    private var pathMasteryCard: some View {
        let levels = TrackRoadmap.getTrackLevels(store.activeTrack)
        let lvl = store.currentTrackLevel
        let idx = max(0, TrackRoadmap.getLevelIndex(store.activeTrack, level: lvl))

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(meta.shortName) · \(lvl) (Level \(idx + 1)/\(levels.count))")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.primary)
                    Text(meta.statsPathTitle)
                        .font(CatFont.headlineMd)
                        .foregroundColor(palette.ink)
                    Text("\(store.xpToday)/\(store.dailyXpGoal) XP today · \(store.xpEarned) total XP · \(store.totalStarsEarned(for: store.activeTrack))★")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    Button {
                        store.navigate(to: .srsSession)
                    } label: {
                        Text("Review SRS")
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onPrimarySoft)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(palette.primarySoft))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        store.navigate(to: .roadmap)
                    } label: {
                        Text("Roadmap")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.onSurface2)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(palette.surface2))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }

            HStack(spacing: 8) {
                Text("\(stats.masteredCount) of \(stats.totalCount) grammar points mastered")
                    .font(CatFont.titleMd)
                    .monospacedDigit()
                    .foregroundColor(palette.ink)
                Spacer()
                Text("\(stats.masteredPct)%")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(palette.primarySoft))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))

            HStack(spacing: 8) {
                tilePair(label: "Stages Cleared", value: "\(store.completedStageCount(for: store.activeTrack))", valueColor: palette.primary)
                tilePair(label: "Stars", value: "\(store.totalStarsEarned(for: store.activeTrack))★", valueColor: palette.ink)
                tilePair(label: "Due Now", value: "\(stats.dueCount)", valueColor: palette.onSurface2)
            }

            if isFreshEmpty && store.completedStageCount(for: store.activeTrack) == 0 {
                VStack(alignment: .leading, spacing: 10) {
                    Text("No study data recorded yet. Start your first stage or load sample local data to preview stats.")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)

                    HStack(spacing: 8) {
                        Button {
                            store.navigate(to: .roadmap)
                        } label: {
                            Text("Start Stage 1")
                                .font(CatFont.labelMd)
                                .foregroundColor(palette.onPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(palette.primary))
                        }
                        .buttonStyle(PressScaleButtonStyle())

                        Button {
                            if store.loadLocalSampleData() {
                                store.showToast("Loaded local sample study data")
                            }
                        } label: {
                            Text("Load Sample Data")
                                .font(CatFont.labelMd)
                                .foregroundColor(palette.onPrimarySoft)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(palette.primarySoft))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
            }
        }
        .catCard(palette: palette)
    }

    private func tilePair(label: String, value: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(CatFont.labelSm).foregroundColor(palette.ink2)
            Text(value).font(CatFont.headlineSm).monospacedDigit().foregroundColor(valueColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
    }

    private var statTilesRow: some View {
        let rank = store.xpLevelInfo
        return HStack(alignment: .top, spacing: 8) {
            metricTile(
                title: "Daily XP",
                value: "\(store.xpToday)/\(store.dailyXpGoal)",
                delta: "\(store.dailyXpProgressPct)% goal",
                deltaColor: palette.primary,
                cap: "Lv.\(rank.level) \(rank.title)"
            )
            metricTile(
                title: "Streak",
                value: "\(store.streakDays)d",
                delta: "Best \(store.longestStreak)d · \(store.streakFreezes)❄",
                deltaColor: palette.success,
                cap: "\(activeWeekDays)/7 this week"
            )
            metricTile(
                title: "Retention",
                value: String(format: "%.1f%%", stats.retentionPct),
                delta: "\(stats.totalReviews) reviews",
                deltaColor: palette.success,
                cap: "\(store.completedStageCount(for: store.activeTrack)) stages cleared"
            )
        }
    }

    private func metricTile(
        title: String,
        value: String,
        delta: String,
        deltaColor: Color,
        cap: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
                .lineLimit(1)
            Text(value)
                .font(CatFont.headlineMd)
                .monospacedDigit()
                .foregroundColor(palette.ink)
            Text(delta)
                .font(CatFont.labelSm)
                .monospacedDigit()
                .foregroundColor(deltaColor)
                .lineLimit(2)
            Text(cap)
                .font(CatFont.bodySm)
                .foregroundColor(palette.ink2)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
        .catCard(palette: palette, cornerRadius: 18, padding: 12)
    }

    private var activityBreakdownSection: some View {
        let stagesCleared = store.completedStageCount(for: store.activeTrack)
        let starsEarned = store.totalStarsEarned(for: store.activeTrack)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Activity Breakdown")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Text("\(trackHistoryCount) \(meta.shortName) logs")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.ink2)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                activityCard(
                    title: "Roadmap Stages",
                    value: "\(stagesCleared) \(stagesCleared == 1 ? "stage" : "stages")",
                    subtitle: "\(starsEarned)★ earned",
                    target: .roadmap
                )
                activityCard(
                    title: "Quizzes",
                    value: "\(trackQuizAttempts.count) \(trackQuizAttempts.count == 1 ? "attempt" : "attempts")",
                    subtitle: avgQuizPct.map { "Avg score \($0)%" } ?? "No attempts yet",
                    target: .tests
                )
                activityCard(
                    title: "Daily News",
                    value: "\(store.readNewsIds.count) \(store.readNewsIds.count == 1 ? "article" : "articles") read",
                    subtitle: "Graded reading",
                    target: .dailyNews
                )
                activityCard(
                    title: "Listening",
                    value: "\(listeningPassedCount) passed",
                    subtitle: bestShadowScore > 0 ? "Best shadow \(bestShadowScore)%" : "No shadowing yet",
                    target: .listening
                )
                activityCard(
                    title: "Writing",
                    value: "\(trackPracticedCount)/\(totalTrackChars) practiced",
                    subtitle: "\(meta.kvBadge) stroke pad",
                    target: .kanjiVocab
                )
            }
        }
        .catCard(palette: palette)
    }

    private func activityCard(title: String, value: String, subtitle: String, target: RouteId) -> some View {
        Button {
            store.navigate(to: target)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)
                Text(value)
                    .font(CatFont.titleMd)
                    .monospacedDigit()
                    .foregroundColor(palette.ink)
                    .lineLimit(1)
                Text(subtitle)
                    .font(CatFont.bodySm)
                    .monospacedDigit()
                    .foregroundColor(palette.ink2)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var donutSection: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Retention by SRS Stage")
                        .font(CatFont.headlineSm)
                        .foregroundColor(palette.ink)
                    Text("Live \(meta.levelBadge) breakdown")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                }
                Spacer()
                Text("\(stats.masteredPct)% mastered")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.onSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.secondary))
            }

            DonutChartView(breakdown: breakdown, palette: palette)
                .padding(.vertical, 6)

            Text("\(stats.totalReviews) total deck reviews logged")
                .font(CatFont.bodySm)
                .foregroundColor(stats.totalReviews == 0 ? palette.ink2 : palette.success)

            VStack(spacing: 10) {
                legendRow(color: palette.primary, label: "Mastered Stages 6–10", pct: stats.masteredPct)
                legendRow(color: palette.secondary, label: "Learning Stages 2–5", pct: stats.learningPct)
                legendRow(color: palette.tertiary, label: "New Stage 1", pct: stats.newPct)
            }
            .padding(.top, 10)
            .overlay(Rectangle().fill(palette.line).frame(height: 1), alignment: .top)
        }
        .catCard(palette: palette)
    }

    private func legendRow(color: Color, label: String, pct: Int) -> some View {
        HStack {
            HStack(spacing: 8) {
                Circle().fill(color).frame(width: 12, height: 12)
                Text(label).font(CatFont.bodyMd).foregroundColor(palette.ink)
            }
            Spacer()
            Text("\(pct)%")
                .font(CatFont.labelMd)
                .monospacedDigit()
                .foregroundColor(palette.ink2)
        }
    }
}
