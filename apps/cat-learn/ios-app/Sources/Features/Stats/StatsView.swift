// Port of src/views/StatsView.tsx
// Evidence: apps/Cat-learn/src/views/StatsView.tsx

import SwiftUI

public struct StatsView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    private var meta: TrackMeta { store.currentTrackMeta }

    private var trackGrammar: [GrammarPointItem] {
        store.grammarPoints.filter { $0.track == store.activeTrack }
    }

    private var breakdown: RetentionBreakdown {
        SRSEngine.calculateRetentionBreakdown(trackGrammar)
    }

    private var pendingNum: Int {
        if store.isFreshStart {
            return breakdown.pendingCount
        }
        let basePending = Int(meta.statsPending) ?? meta.pendingCount
        return max(0, basePending - max(0, store.reviewsCompletedToday - 18))
    }

    private var learnedLabel: String {
        store.isFreshStart
            ? "\(breakdown.masteredCount) of \(trackGrammar.count) grammar points learned"
            : meta.statsLearned
    }

    private var passedLabel: String {
        store.isFreshStart ? "\(breakdown.masteredCount)" : meta.statsPassed
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                TrackSwitcherView(store: store, palette: palette)
                pathMasteryCard
                statTilesRow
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(meta.statsPathLabel)
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.primary)
                    Text(meta.statsPathTitle)
                        .font(CatFont.headlineMd)
                        .foregroundColor(palette.ink)
                    Text("\(store.reviewsCompletedToday) reviews completed today · \(store.xpEarned) XP")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                }
                Spacer()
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
            }

            Text(learnedLabel)
                .font(CatFont.titleLg)
                .monospacedDigit()
                .foregroundColor(palette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))

            HStack(spacing: 8) {
                tilePair(label: "Passed", value: passedLabel, valueColor: palette.ink)
                tilePair(label: "Pending", value: "\(pendingNum)", valueColor: palette.onSurface2)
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
        HStack(alignment: .top, spacing: 8) {
            metricTile(
                title: "Reviews Due",
                value: "\(pendingNum)",
                delta: "\(store.reviewsCompletedToday) done today",
                deltaColor: palette.primary,
                cap: "of 250 daily cap"
            )
            metricTile(
                title: "Streak",
                value: "\(store.streakDays)d",
                delta: store.isFreshStart ? (store.streakDays == 0 ? "Start today!" : "Active streak") : "+1d vs last streak",
                deltaColor: palette.success,
                cap: "of 30d goal"
            )
            metricTile(
                title: "Retention Rate",
                value: String(format: "%.1f%%", breakdown.retentionPct),
                delta: store.isFreshStart ? "Fresh baseline" : "+2.1% vs last week",
                deltaColor: palette.success,
                cap: "of 85.0% target"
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
                Text(store.isFreshStart ? "\(breakdown.masteredPct)%" : "+2.1%")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.onSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.secondary))
            }

            DonutChartView(breakdown: breakdown, palette: palette)
                .padding(.vertical, 6)

            Text("\(breakdown.totalReviews) total deck reviews logged")
                .font(CatFont.bodySm)
                .foregroundColor(palette.success)

            VStack(spacing: 10) {
                legendRow(color: palette.primary, label: "Mastered Stages 6–10", pct: breakdown.masteredPct)
                legendRow(color: palette.secondary, label: "Learning Stages 2–5", pct: breakdown.learningPct)
                legendRow(color: palette.tertiary, label: "New Stage 1", pct: breakdown.newPct)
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
