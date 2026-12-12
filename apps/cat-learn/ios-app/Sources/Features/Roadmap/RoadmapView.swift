// Port of src/views/RoadmapView.tsx
// Evidence: apps/Cat-learn/src/views/RoadmapView.tsx, apps/Cat-learn/src/utils/levelRoadmap.ts

import SwiftUI

public struct RoadmapView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var expandedLevels: Set<String> = []

    private var activeLevels: [String] {
        TrackRoadmap.getTrackLevels(store.activeTrack)
    }

    private var currentLevel: String {
        store.currentTrackLevel
    }

    private var currentLevelIdx: Int {
        max(0, TrackRoadmap.getLevelIndex(store.activeTrack, level: currentLevel))
    }

    private var nextLevel: String? {
        TrackRoadmap.getNextLevel(store.activeTrack, currentLevel: currentLevel)
    }

    private var trackGrammar: [GrammarPointItem] {
        store.grammarPoints.filter { $0.track == store.activeTrack }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                allLanguagesOverviewSection
                activeTrackControlCard
                levelTimelineSection
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            MainAppBarView(title: "Roadmap", store: store, palette: palette)
        }
        .onAppear {
            syncExpandedDefault()
        }
        .onChange(of: store.activeTrack) { _ in
            syncExpandedDefault()
        }
        .onChange(of: store.currentLevelByTrack) { _ in
            syncExpandedDefault()
        }
    }

    private func syncExpandedDefault() {
        expandedLevels.insert(currentLevel)
    }

    // MARK: - 4-Language Overview Cards

    private var allLanguagesOverviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("All 4 Languages")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Text("Tap to switch")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(TrackKey.allCases) { track in
                    languageOverviewCard(for: track)
                }
            }
        }
    }

    private func languageOverviewCard(for track: TrackKey) -> some View {
        let meta = store.trackMeta(for: track)
        let isActive = store.activeTrack == track
        let levels = TrackRoadmap.getTrackLevels(track)
        let lvl = store.currentLevel(for: track)
        let idx = max(0, TrackRoadmap.getLevelIndex(track, level: lvl))
        let unlockedCount = idx + 1
        let stats = store.stats(for: track)

        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                store.setActiveTrack(track)
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hex: meta.swatchHex))
                        .frame(width: 10, height: 10)
                    Text(meta.shortName)
                        .font(CatFont.titleMd)
                        .foregroundColor(palette.ink)
                    Spacer()
                    if isActive {
                        Text("Active")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(palette.onPrimary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(palette.primary))
                    }
                }

                Text(lvl)
                    .font(CatFont.labelMd)
                    .foregroundColor(isActive ? palette.primary : palette.ink)
                    .lineLimit(1)

                HStack {
                    Text("\(unlockedCount)/\(levels.count) levels")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink2)
                    Spacer()
                    Text("\(stats.masteredPct)%")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.primary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .catCard(
                palette: palette,
                cornerRadius: 18,
                padding: 12,
                borderColor: isActive ? palette.primary : palette.line,
                backgroundColor: isActive ? palette.primarySoft.opacity(0.28) : palette.surface
            )
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    // MARK: - Active Track Controls

    private var activeTrackControlCard: some View {
        let meta = store.currentTrackMeta
        let stats = store.trackStats
        let unlockedLevels = currentLevelIdx + 1

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(meta.nativeLabel)
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.primary)
                    Text("\(currentLevel) · Level \(unlockedLevels) of \(activeLevels.count)")
                        .font(CatFont.headlineSm)
                        .foregroundColor(palette.ink)
                }
                Spacer()
                Menu {
                    ForEach(activeLevels, id: \.self) { level in
                        Button {
                            store.setLevel(level, for: store.activeTrack)
                            store.showToast("Set \(meta.shortName) level to \(level)")
                        } label: {
                            if level == currentLevel {
                                Label(level, systemImage: "checkmark")
                            } else {
                                Text(level)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Set Level")
                            .font(CatFont.labelSm)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(palette.primarySoft))
                }
            }

            Text(TrackRoadmap.description(for: store.activeTrack, level: currentLevel))
                .font(CatFont.bodySm)
                .foregroundColor(palette.ink2)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Unlocked Mastery (\(stats.masteredCount)/\(stats.totalCount) points)")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink2)
                    Spacer()
                    Text("\(stats.masteredPct)%")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.primary)
                }
                ProgressBarView(
                    progress: Double(stats.masteredPct) / 100.0,
                    palette: palette,
                    trackColor: palette.surface2,
                    height: 8
                )
            }

            HStack(spacing: 8) {
                Button {
                    store.navigate(to: .srsSession)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12))
                        Text("Study \(currentLevel)")
                            .font(CatFont.labelMd)
                    }
                    .foregroundColor(palette.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())

                if let next = nextLevel {
                    Button {
                        if let advanced = store.advanceLevel(for: store.activeTrack) {
                            store.showToast("Advanced to \(advanced)!")
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 13))
                            Text("Advance → \(next)")
                                .font(CatFont.labelSm)
                                .lineLimit(1)
                        }
                        .foregroundColor(palette.onSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(palette.secondary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
        .catCard(palette: palette)
    }

    // MARK: - Vertical Level Timeline

    private var levelTimelineSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("\(store.currentTrackMeta.shortName) Progression Path")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Text("\(currentLevelIdx + 1)/\(activeLevels.count) unlocked")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.ink2)
            }

            VStack(spacing: 12) {
                ForEach(Array(activeLevels.enumerated()), id: \.element) { idx, level in
                    levelTimelineCard(idx: idx, level: level)
                }
            }
        }
    }

    private func levelTimelineCard(idx: Int, level: String) -> some View {
        let isCompleted = idx < currentLevelIdx
        let isCurrent = idx == currentLevelIdx
        let isLocked = idx > currentLevelIdx
        let isExpanded = expandedLevels.contains(level)

        let levelItems = trackGrammar.filter {
            TrackRoadmap.normalizeTrackLevel(store.activeTrack, level: $0.level) == level
        }
        let masteredCount = levelItems.filter { $0.status == .mastered || $0.srsStageNum >= 6 }.count
        let progressFrac = levelItems.isEmpty ? 0.0 : Double(masteredCount) / Double(levelItems.count)

        let badgeText: String = isCompleted ? "Completed" : (isCurrent ? "Current" : "Locked")
        let badgeBg: Color = isCompleted ? palette.success : (isCurrent ? palette.primary : palette.surface2)
        let badgeFg: Color = isCompleted ? palette.onSuccess : (isCurrent ? palette.onPrimary : palette.ink2)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isCompleted ? palette.success : (isCurrent ? palette.primary : palette.surface2))
                        .frame(width: 32, height: 32)
                    if isCompleted {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(palette.onSuccess)
                    } else if isLocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(palette.ink2)
                    } else {
                        Text("\(idx + 1)")
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onPrimary)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(level)
                            .font(CatFont.titleMd)
                            .foregroundColor(isLocked ? palette.ink2 : palette.ink)
                        Text(badgeText)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(badgeFg)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(badgeBg))
                    }
                    Text("\(levelItems.count) grammar points · \(masteredCount) mastered")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink2)
                }

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        if isExpanded {
                            expandedLevels.remove(level)
                        } else {
                            expandedLevels.insert(level)
                        }
                    }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(palette.ink2)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Toggle \(level) lessons")
            }

            Text(TrackRoadmap.description(for: store.activeTrack, level: level))
                .font(CatFont.bodySm)
                .foregroundColor(palette.ink2)

            ProgressBarView(
                progress: progressFrac,
                palette: palette,
                trackColor: palette.surface2,
                height: 6
            )

            if !isLocked {
                HStack(spacing: 8) {
                    Button {
                        store.navigate(to: .srsSession)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "rectangle.stack.fill")
                                .font(.system(size: 11))
                            Text("Start SRS")
                                .font(CatFont.labelSm)
                        }
                        .foregroundColor(palette.onPrimarySoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(palette.primarySoft))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        store.flashcardSourceMode = .deck
                        store.navigate(to: .flashcards)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "rectangle.on.rectangle")
                                .font(.system(size: 11))
                            Text("Flashcards")
                                .font(CatFont.labelSm)
                        }
                        .foregroundColor(palette.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(palette.surface2))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Spacer()

                    if isCurrent, let next = nextLevel {
                        Button {
                            if let advanced = store.advanceLevel(for: store.activeTrack) {
                                store.showToast("Unlocked \(advanced)!")
                            }
                        } label: {
                            Text("Next: \(next)")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(palette.secondary))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11))
                        .foregroundColor(palette.ink2)
                    Text("Locked — advance to \(level) to unlock lessons and quizzes")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                }
                .padding(.vertical, 2)
            }

            if isExpanded && !levelItems.isEmpty {
                VStack(spacing: 6) {
                    ForEach(levelItems) { gp in
                        if isLocked {
                            HStack(spacing: 10) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(palette.ink2)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(gp.title)
                                        .font(CatFont.titleMd)
                                        .foregroundColor(palette.ink2)
                                    Text(gp.meaningShort)
                                        .font(CatFont.bodySm)
                                        .foregroundColor(palette.ink2.opacity(0.8))
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text("Locked")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(palette.ink2)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(palette.surface2))
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.surface2.opacity(0.6)))
                        } else {
                            Button {
                                store.navigate(to: .grammarPoint, grammarId: gp.id)
                            } label: {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(gp.title)
                                            .font(CatFont.titleMd)
                                            .foregroundColor(palette.ink)
                                        Text(gp.meaningShort)
                                            .font(CatFont.bodySm)
                                            .foregroundColor(palette.ink2)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text(gp.status == .mastered ? "Master" : gp.srsStage)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(gp.status == .mastered ? palette.onSuccess : palette.onPrimarySoft)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(gp.status == .mastered ? palette.success : palette.primarySoft))
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(palette.ink2)
                                }
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.surface2))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .opacity(isLocked ? 0.78 : 1.0)
        .catCard(
            palette: palette,
            cornerRadius: 20,
            padding: 14,
            borderColor: isCurrent ? palette.primary : palette.line
        )
    }
}
