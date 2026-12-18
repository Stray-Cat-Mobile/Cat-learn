// Port of src/views/ReviewView.tsx
// Evidence: apps/Cat-learn/src/views/ReviewView.tsx

import SwiftUI

private enum PendingFilter: String, CaseIterable {
    case all
    case due
    case focus
    case near

    var chipLabel: String {
        switch self {
        case .all: return "Filter"
        case .due: return "Due"
        case .focus: return "Focus"
        case .near: return "75%+"
        }
    }

    var title: String {
        switch self {
        case .all: return "All Pending Items"
        case .due: return "Due Now"
        case .focus: return "Needs Focus (Score < 75)"
        case .near: return "Near Mastery (Score 75+)"
        }
    }

    var subtitle: String {
        switch self {
        case .all: return "Show every pending grammar point"
        case .due: return "Prioritize items ready for SRS review"
        case .focus: return "Prioritize tricky patterns first"
        case .near: return "Quick wins close to Master stage"
        }
    }
}

public struct ReviewView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var filterOpen = false
    @State private var pendingFilter: PendingFilter = .all

    private var meta: TrackMeta { store.currentTrackMeta }
    private var stats: TrackStatsSummary { store.trackStats }

    private var trackGrammar: [GrammarPointItem] {
        store.grammarPoints.filter {
            $0.track == store.activeTrack && store.isGrammarUnlocked($0)
        }
    }

    private var dueIds: Set<String> {
        Set(store.dueGrammarPoints.map(\.id))
    }

    private var isFreshEmpty: Bool {
        store.isFreshStart && stats.dueCount == 0 && stats.totalReviews == 0
    }

    private var activePendingGrammar: [GrammarPointItem] {
        trackGrammar.filter { g in
            guard g.status == .pending else { return false }
            if store.isFreshStart {
                return store.grammarProgress[g.id] != nil
            }
            return true
        }
    }

    private var pendingItems: [GrammarPointItem] {
        let filtered = activePendingGrammar.filter { g in
            switch pendingFilter {
            case .all: return true
            case .due: return dueIds.contains(g.id)
            case .focus: return g.score < 75
            case .near: return g.score >= 75
            }
        }
        return Array(filtered.prefix(4))
    }

    private var masteredItems: [GrammarPointItem] {
        Array(trackGrammar.filter { $0.status == .mastered }.prefix(3))
    }

    private var nextDueLabel: String {
        if store.vacationMode { return "Paused" }
        if !store.dueGrammarPoints.isEmpty { return "Due now" }
        if isFreshEmpty { return "Not started" }

        let now = Date()
        var earliest: Date? = nil
        for item in trackGrammar {
            let dueIso = store.grammarProgress[item.id]?.dueAt ?? item.dueAt
            guard let dueDate = SRSEngine.parseISO8601(dueIso), dueDate > now else { continue }
            if earliest == nil || dueDate < earliest! {
                earliest = dueDate
            }
        }

        guard let nextDate = earliest else { return "Caught up" }
        let diffSec = nextDate.timeIntervalSince(now)
        let mins = max(1, Int((diffSec / 60.0).rounded()))
        if mins < 60 { return "in \(mins)m" }
        let hours = Int((diffSec / 3600.0).rounded())
        if hours < 24 { return "in \(hours)h" }
        let days = ((diffSec / 86400.0) * 10.0).rounded() / 10.0
        if days.truncatingRemainder(dividingBy: 1.0) == 0.0 {
            return "in \(Int(days))d"
        }
        return String(format: "in %.1fd", days)
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                TrackSwitcherView(store: store, palette: palette)
                streakXpHudStrip

                if store.vacationMode {
                    vacationBanner
                }

                roadmapBannerCard
                statusCard
                dailyPracticeSection
                pendingSection
                masteredSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            MainAppBarView(title: "Review", store: store, palette: palette)
        }
        .sheet(isPresented: $filterOpen) {
            filterSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    private var streakXpHudStrip: some View {
        let rank = store.xpLevelInfo
        return Button {
            store.navigate(to: .roadmap)
        } label: {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(store.streakDays > 0 ? Color(hex: "#F97316") : palette.ink2)
                    Text("\(store.streakDays)d")
                        .font(CatFont.labelMd)
                        .monospacedDigit()
                        .foregroundColor(palette.ink)
                    if store.streakFreezes > 0 {
                        Image(systemName: "snowflake")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Color(hex: "#0284C7"))
                        Text("\(store.streakFreezes)")
                            .font(.system(size: 10, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(Color(hex: "#0284C7"))
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Capsule().fill(palette.surface2))

                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Color(hex: "#EAB308"))
                    Text("\(store.xpToday)/\(store.dailyXpGoal) XP")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink)
                        .lineLimit(1)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Capsule().fill(palette.surface2))

                Spacer(minLength: 2)

                Text("Lv.\(rank.level) \(rank.title)")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.onPrimarySoft)
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.primarySoft))
            }
            .catCard(palette: palette, cornerRadius: 18, padding: 10)
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var roadmapBannerCard: some View {
        let levels = TrackRoadmap.getTrackLevels(store.activeTrack)
        let current = store.currentTrackLevel
        let idx = max(0, TrackRoadmap.getLevelIndex(store.activeTrack, level: current))
        let next = TrackRoadmap.getNextLevel(store.activeTrack, currentLevel: current)

        return Button {
            store.navigate(to: .roadmap)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(palette.primarySoft)
                        .frame(width: 40, height: 40)
                    Image(systemName: "map.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(palette.onPrimarySoft)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Level: \(current)")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                        Text("\(idx + 1)/\(levels.count)")
                            .font(CatFont.labelSm)
                            .monospacedDigit()
                            .foregroundColor(palette.onPrimarySoft)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(palette.primarySoft))
                    }
                    Text(next != nil ? "Next unlock: \(next!) · Tap to open Roadmap" : "Top level unlocked · View full Roadmap")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(palette.ink2)
            }
            .catCard(palette: palette, cornerRadius: 20, padding: 14)
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var vacationBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 18))
                .foregroundColor(palette.primary)
            Text("Vacation Mode is active — due reviews are paused and your \(store.streakDays)-day streak is protected.")
                .font(CatFont.bodySm)
                .foregroundColor(palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button {
                store.setVacationMode(false)
                store.showToast("Welcome back! Vacation Mode off")
            } label: {
                Text("Resume")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.primary))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(palette.primarySoft)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(palette.primary.opacity(0.4), lineWidth: 1)
                )
        )
    }

    private var statusCard: some View {
        let trackLangPart = meta.nativeLabel.split(separator: "·").last?.trimmingCharacters(in: .whitespaces) ?? meta.shortName
        let queueHeadline: String = {
            if store.vacationMode { return "Queue Paused" }
            if isFreshEmpty { return "0 Due Reviews" }
            if stats.dueCount > 0 {
                return "\(stats.dueCount) Due \(stats.dueCount == 1 ? "Review" : "Reviews")"
            }
            return "All Caught Up"
        }()

        let primaryButtonTitle: String = {
            if isFreshEmpty { return "Start First Lesson" }
            if stats.dueCount > 0 { return "Start Review" }
            return "Practice"
        }()

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Bunpro Daily Session")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        if store.vacationMode {
                            Text("Vacation")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onPrimarySoft)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(palette.primarySoft))
                        }
                    }
                    Text(queueHeadline)
                        .font(CatFont.headlineMd)
                        .foregroundColor(palette.ink)
                    Text("\(store.learnerName) · \(store.currentTrackLevel) (\(trackLangPart))")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 6) {
                    Button {
                        store.navigate(to: .srsSession)
                    } label: {
                        Text(primaryButtonTitle)
                            .font(CatFont.labelMd)
                            .lineLimit(1)
                            .foregroundColor(palette.onPrimarySoft)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(palette.primarySoft))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    if stats.dueCount == 0 && !store.isFreshStart {
                        Button {
                            store.navigate(to: .grammarList)
                        } label: {
                            Text("Browse Deck")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onSurface2)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    } else {
                        Button {
                            store.flashcardSourceMode = .deck
                            store.navigate(to: .flashcards)
                        } label: {
                            Text("Flashcards")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onSurface2)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Daily goal: \(store.reviewsCompletedToday) / \(stats.dailyGoalReviewsTarget) reviews")
                        .font(CatFont.titleMd)
                        .monospacedDigit()
                        .foregroundColor(palette.ink)
                    Spacer()
                    Text("\(stats.dailyGoalProgressPct)%")
                        .font(CatFont.labelMd)
                        .monospacedDigit()
                        .foregroundColor(palette.onSurface2)
                }

                ProgressBarView(
                    progress: Double(stats.dailyGoalProgressPct) / 100.0,
                    palette: palette
                )
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.surface2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(palette.line, lineWidth: 1)
                    )
            )

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                statMiniTile(label: "Streak", value: "\(store.streakDays) \(store.streakDays == 1 ? "day" : "days")")
                statMiniTile(label: "Mastered", value: "\(stats.masteredCount) / \(stats.totalCount)")
                statMiniTile(label: "Retention", value: String(format: "%.1f%%", stats.retentionPct))
                statMiniTile(label: "Next Due", value: nextDueLabel, valueColor: palette.primary)
            }

            if isFreshEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Ready to start offline in local SQLite — begin your first lesson or load sample study data.")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)

                    HStack(spacing: 8) {
                        Button {
                            store.navigate(to: .srsSession)
                        } label: {
                            Text("Start First Lesson")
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
                            Text("Load Sample Local Data")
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
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(palette.surface2)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(palette.line, lineWidth: 1)
                        )
                )
            }
        }
        .catCard(palette: palette)
    }

    private func statMiniTile(label: String, value: String, valueColor: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
            Text(value)
                .font(CatFont.headlineSm)
                .monospacedDigit()
                .foregroundColor(valueColor ?? palette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.surface2)
        )
    }

    private var dailyPracticeSection: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                practiceTile(
                    title: "Daily & Mini Tests",
                    subtitle: "Quizzes & section checks",
                    symbol: "checklist",
                    circleBg: palette.primarySoft,
                    circleFg: palette.onPrimarySoft
                ) {
                    store.navigate(to: .tests)
                }

                practiceTile(
                    title: "Daily News",
                    subtitle: meta.newsCardSub,
                    symbol: "newspaper",
                    circleBg: palette.secondary,
                    circleFg: palette.onSecondary
                ) {
                    store.navigate(to: .dailyNews)
                }

                practiceTile(
                    title: meta.kvTitle,
                    subtitle: meta.kvSub,
                    symbol: "pencil.and.outline",
                    circleBg: palette.tertiary,
                    circleFg: palette.onTertiary
                ) {
                    store.navigate(to: .kanjiVocab)
                }

                practiceTile(
                    title: "Listening",
                    subtitle: meta.listenCardSub,
                    symbol: "headphones",
                    circleBg: palette.surface2,
                    circleFg: palette.onSurface2
                ) {
                    store.navigate(to: .listening)
                }
            }

            Button {
                store.navigate(to: .aiStudio)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(palette.primary)
                            .frame(width: 40, height: 40)
                        Image(systemName: "sparkles")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(palette.onPrimary)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AI Tutor & Lesson Generator")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.onInverse)
                        Text("Ask AI & generate new lessons")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.onInverse.opacity(0.88))
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(palette.onInverse)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(palette.inverse)
                )
                .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
            }
            .buttonStyle(PressScaleButtonStyle())
        }
    }

    private func practiceTile(
        title: String,
        subtitle: String,
        symbol: String,
        circleBg: Color,
        circleFg: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(circleBg)
                        .frame(width: 40, height: 40)
                    Image(systemName: symbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(circleFg)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(CatFont.titleMd)
                        .foregroundColor(palette.ink)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .catCard(palette: palette)
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var pendingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(meta.pendingHeading)
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                    .lineLimit(1)
                Text("\(stats.pendingCount)")
                    .font(CatFont.labelMd)
                    .monospacedDigit()
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.primarySoft))

                Spacer()

                Button {
                    filterOpen = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 13, weight: .semibold))
                        Text(pendingFilter.chipLabel)
                            .font(CatFont.labelMd)
                    }
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.primarySoft))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            if pendingItems.isEmpty {
                if isFreshEmpty || (activePendingGrammar.isEmpty && store.isFreshStart) {
                    VStack(spacing: 10) {
                        Text("No pending grammar reviews yet. Start your first lesson or load local sample study data.")
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink2)
                            .multilineTextAlignment(.center)
                        HStack(spacing: 8) {
                            Button {
                                store.navigate(to: .srsSession)
                            } label: {
                                Text("Start First Lesson")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onPrimary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(palette.primary))
                            }
                            .buttonStyle(PressScaleButtonStyle())

                            Button {
                                if store.loadLocalSampleData() {
                                    store.showToast("Loaded local sample study data")
                                }
                            } label: {
                                Text("Load Sample Local Data")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onPrimarySoft)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(palette.primarySoft))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .catCard(palette: palette, cornerRadius: 18)
                } else if activePendingGrammar.isEmpty {
                    VStack(spacing: 10) {
                        Text("No pending grammar points in \(store.currentTrackLevel). Browse the full deck to review.")
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink2)
                            .multilineTextAlignment(.center)
                        Button {
                            store.navigate(to: .grammarList)
                        } label: {
                            Text("Browse Deck")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onPrimarySoft)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(palette.primarySoft))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                    .frame(maxWidth: .infinity)
                    .catCard(palette: palette, cornerRadius: 18)
                } else {
                    VStack(spacing: 10) {
                        Text("No pending items match this filter.")
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink2)
                        Button {
                            pendingFilter = .all
                        } label: {
                            Text("Show All Pending")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onPrimarySoft)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(palette.primarySoft))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .catCard(palette: palette, cornerRadius: 18)
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(pendingItems) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Button {
                                SpeechSynthesizerService.shared.speak(
                                    item.examples.first ?? item.title,
                                    lang: meta.langCode,
                                    preset: store.voicePreset
                                )
                                store.showToast("Playing: \(item.title)")
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .font(.system(size: 15))
                                    .foregroundColor(palette.onPrimarySoft)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(palette.primarySoft))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .accessibilityLabel("Listen to \(item.title)")

                            Button {
                                store.navigate(to: .grammarPoint, grammarId: item.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(item.title)
                                            .font(CatFont.titleLg)
                                            .foregroundColor(palette.ink)
                                            .lineLimit(1)
                                        if dueIds.contains(item.id) {
                                            Text("Due")
                                                .font(CatFont.labelSm)
                                                .foregroundColor(palette.onPrimary)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(palette.primary))
                                        }
                                        Spacer()
                                        Text("\(item.score)")
                                            .font(CatFont.labelMd)
                                            .monospacedDigit()
                                            .foregroundColor(scoreForeground(item.score))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(scoreBackground(item.score)))
                                    }
                                    Text(item.meaningShort)
                                        .font(CatFont.bodySm)
                                        .foregroundColor(palette.ink2)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .catCard(palette: palette, cornerRadius: 18)
                    }
                }
            }
        }
    }

    private func scoreBackground(_ score: Int) -> Color {
        if score >= 85 { return palette.secondary }
        if score >= 70 { return palette.primarySoft }
        return palette.surface2
    }

    private func scoreForeground(_ score: Int) -> Color {
        if score >= 85 { return palette.onSecondary }
        if score >= 70 { return palette.onPrimarySoft }
        return palette.onSurface2
    }

    private var masteredSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Recently Mastered Grammar")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                    .lineLimit(1)
                Text("\(stats.masteredCount)")
                    .font(CatFont.labelMd)
                    .monospacedDigit()
                    .foregroundColor(palette.onSurface2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.surface2))

                Spacer()

                Button {
                    store.navigate(to: .grammarList)
                } label: {
                    Text("View All")
                        .font(CatFont.labelMd)
                        .foregroundColor(palette.onPrimarySoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.primarySoft))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            if masteredItems.isEmpty {
                VStack(spacing: 8) {
                    Text("No mastered grammar points yet. Complete SRS reviews to reach Master stage!")
                        .font(CatFont.bodyMd)
                        .foregroundColor(palette.ink2)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .catCard(palette: palette, cornerRadius: 18)
            } else {
                VStack(spacing: 8) {
                    ForEach(masteredItems) { item in
                        Button {
                            store.navigate(to: .grammarPoint, grammarId: item.id)
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(palette.onSecondary)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(palette.secondary))

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(item.title)
                                            .font(CatFont.titleLg)
                                            .foregroundColor(palette.ink)
                                            .lineLimit(1)
                                        Spacer()
                                        Text("\(item.score)")
                                            .font(CatFont.labelMd)
                                            .monospacedDigit()
                                            .foregroundColor(palette.onSuccess)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(palette.success))
                                    }
                                    Text(item.meaningShort)
                                        .font(CatFont.bodySm)
                                        .foregroundColor(palette.ink2)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .catCard(palette: palette, cornerRadius: 18)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
        }
    }

    private var filterSheet: some View {
        NavigationStack {
            VStack(spacing: 12) {
                ForEach(PendingFilter.allCases, id: \.rawValue) { opt in
                    let active = pendingFilter == opt
                    Button {
                        pendingFilter = opt
                        filterOpen = false
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(opt.title)
                                    .font(CatFont.titleMd)
                                    .foregroundColor(palette.ink)
                                Text(opt.subtitle)
                                    .font(CatFont.bodySm)
                                    .foregroundColor(palette.ink2)
                            }
                            Spacer()
                            if active {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(palette.primary)
                            }
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(active ? palette.primarySoft : palette.surface2)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(active ? palette.primary : palette.line, lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }

                Button {
                    filterOpen = false
                    store.navigate(to: .grammarList)
                } label: {
                    Text("Browse Full \(meta.deckTitle)")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())
                .padding(.top, 4)

                Spacer()
            }
            .padding(16)
            .background(palette.surface.ignoresSafeArea())
            .navigationTitle("Filter Pending Queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        filterOpen = false
                    }
                }
            }
        }
    }
}
