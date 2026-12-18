// Port of src/views/RoadmapView.tsx
// Evidence: apps/Cat-learn/src/views/RoadmapView.tsx, apps/Cat-learn/src/utils/levelRoadmap.ts, apps/Cat-learn/src/utils/gamificationEngine.ts

import SwiftUI

public struct RoadmapView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var expandedLevels: Set<String> = []
    @State private var pulseCurrentNode: Bool = false

    private static let sCurveOffsets: [CGFloat] = [0, 46, 66, 36, -18, -56, -42, 6]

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

    private var activeStageGroups: [LevelStageGroup] {
        store.stageGroups(for: store.activeTrack)
    }

    private var nextPlayableInCurrentLevel: LessonStage? {
        let stages = store.stages(for: store.activeTrack, level: currentLevel)
        return GamificationEngine.findNextPlayableStage(
            levelStages: stages,
            completedStages: store.completedStages,
            currentTrackLevel: currentLevel
        )
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                gamificationHudBar
                allLanguagesOverviewSection
                activeTrackControlCard
                duolingoStagePathSection
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            MainAppBarView(title: "Roadmap", store: store, palette: palette)
        }
        .onAppear {
            syncExpandedDefault()
            withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: true)) {
                pulseCurrentNode = true
            }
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

    // MARK: - Top Streak / Daily XP / Sakura Rank HUD Bar

    private var gamificationHudBar: some View {
        let rank = store.xpLevelInfo
        let dailyPct = Double(store.dailyXpProgressPct) / 100.0

        return VStack(spacing: 10) {
            HStack(spacing: 8) {
                // Streak + Freezes Pill
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(store.streakDays > 0 ? Color(hex: "#F97316") : palette.ink2)
                    Text("\(store.streakDays)d")
                        .font(CatFont.labelLg)
                        .monospacedDigit()
                        .foregroundColor(palette.ink)
                    if store.streakFreezes > 0 {
                        HStack(spacing: 2) {
                            Image(systemName: "snowflake")
                                .font(.system(size: 10, weight: .bold))
                            Text("\(store.streakFreezes)")
                                .font(.system(size: 10, weight: .bold))
                                .monospacedDigit()
                        }
                        .foregroundColor(Color(hex: "#0284C7"))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color(hex: "#0284C7").opacity(0.14)))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(palette.surface2))

                // Daily XP Pill
                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color(hex: "#EAB308"))
                    Text("\(store.xpToday)/\(store.dailyXpGoal) XP")
                        .font(CatFont.labelMd)
                        .monospacedDigit()
                        .foregroundColor(palette.ink)
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(palette.surface2))

                Spacer(minLength: 2)

                // Sakura Rank Level Pill
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(palette.primary)
                    Text("Lv.\(rank.level) · \(rank.title)")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.onPrimarySoft)
                        .lineLimit(1)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Capsule().fill(palette.primarySoft))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(store.xpToday >= store.dailyXpGoal ? "Daily XP Goal Complete!" : "Daily XP Quest")
                        .font(CatFont.labelSm)
                        .foregroundColor(store.xpToday >= store.dailyXpGoal ? palette.success : palette.ink2)
                    Spacer()
                    Text("\(store.totalStarsEarned(for: store.activeTrack))★ · \(store.completedStageCount(for: store.activeTrack)) stages")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.primary)
                }
                ProgressBarView(
                    progress: dailyPct,
                    palette: palette,
                    trackColor: palette.surface2,
                    height: 7
                )
            }
        }
        .catCard(palette: palette, cornerRadius: 20, padding: 12)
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
        let clearedStages = store.completedStageCount(for: track)
        let stars = store.totalStarsEarned(for: track)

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
                    Text("\(unlockedCount)/\(levels.count) lvls")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink2)
                    Spacer()
                    Text(clearedStages > 0 ? "\(stars)★" : "Start")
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
        let unlockedLevels = currentLevelIdx + 1
        let currentStages = store.stages(for: store.activeTrack, level: currentLevel)
        let clearedInCurrent = currentStages.filter { (store.completedStages[$0.id]?.stars ?? 0) >= 1 }.count
        let stagePct = currentStages.isEmpty ? 0 : Int(((Double(clearedInCurrent) / Double(currentStages.count)) * 100.0).rounded())

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(meta.nativeLabel)
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.primary)
                    Text("\(currentLevel) · Unit \(unlockedLevels) of \(activeLevels.count)")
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
                    Text("Unit Stages Cleared (\(clearedInCurrent)/\(currentStages.count))")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink2)
                    Spacer()
                    Text("\(stagePct)%")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.primary)
                }
                ProgressBarView(
                    progress: Double(stagePct) / 100.0,
                    palette: palette,
                    trackColor: palette.surface2,
                    height: 8
                )
            }

            HStack(spacing: 8) {
                if let playable = nextPlayableInCurrentLevel {
                    Button {
                        store.startStagePractice(playable.id)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 12))
                            Text(playable.isBoss ? "Challenge Boss" : "Play Stage \(playable.order)")
                                .font(CatFont.labelMd)
                        }
                        .foregroundColor(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }

                Button {
                    store.navigate(to: .srsSession)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.system(size: 12))
                        Text("SRS")
                            .font(CatFont.labelSm)
                    }
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(palette.primarySoft))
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
                            Text(next)
                                .font(CatFont.labelSm)
                                .lineLimit(1)
                        }
                        .foregroundColor(palette.onSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(palette.secondary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
        .catCard(palette: palette)
    }

    // MARK: - Duolingo Winding S-Curve Stage Path

    private var duolingoStagePathSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(store.currentTrackMeta.shortName) Learning Path")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Text("\(currentLevelIdx + 1)/\(activeLevels.count) units unlocked")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.ink2)
            }

            VStack(spacing: 14) {
                ForEach(Array(activeStageGroups.enumerated()), id: \.element.id) { idx, group in
                    levelWindingUnitCard(idx: idx, group: group)
                }
            }
        }
    }

    private func levelWindingUnitCard(idx: Int, group: LevelStageGroup) -> some View {
        let level = group.level
        let stages = group.stages
        let isCompletedLevel = idx < currentLevelIdx
        let isCurrent = idx == currentLevelIdx
        let isLocked = idx > currentLevelIdx
        let isExpanded = expandedLevels.contains(level)

        let clearedCount = stages.filter { (store.completedStages[$0.id]?.stars ?? 0) >= 1 }.count
        let starsCount = stages.reduce(0) { acc, st in acc + (store.completedStages[st.id]?.stars ?? 0) }
        let maxStars = stages.count * 3
        let nextStageId = GamificationEngine.findNextPlayableStage(
            levelStages: stages,
            completedStages: store.completedStages,
            currentTrackLevel: currentLevel
        )?.id

        let badgeText = isCompletedLevel ? "Completed" : (isCurrent ? "Current Unit" : "Locked")
        let badgeBg: Color = isCompletedLevel ? palette.success : (isCurrent ? palette.primary : palette.surface2)
        let badgeFg: Color = isCompletedLevel ? palette.onSuccess : (isCurrent ? palette.onPrimary : palette.ink2)

        return VStack(alignment: .leading, spacing: 14) {
            // Unit Banner Header
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isCompletedLevel ? palette.success : (isCurrent ? palette.primary : palette.surface2))
                        .frame(width: 36, height: 36)
                    if isCompletedLevel {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(palette.onSuccess)
                    } else if isLocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(palette.ink2)
                    } else {
                        Text("\(idx + 1)")
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.onPrimary)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(level)
                            .font(CatFont.titleLg)
                            .foregroundColor(isLocked ? palette.ink2 : palette.ink)
                        Text(badgeText)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(badgeFg)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(badgeBg))
                    }
                    Text("\(clearedCount)/\(stages.count) stages · \(starsCount)/\(maxStars)★")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink2)
                }

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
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
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Toggle \(level) stages")
            }

            ProgressBarView(
                progress: stages.isEmpty ? 0 : Double(clearedCount) / Double(stages.count),
                palette: palette,
                trackColor: palette.surface2,
                height: 6
            )

            if isExpanded && !stages.isEmpty {
                // Winding S-Curve Path of Tactile Circular Stage Nodes
                VStack(spacing: 0) {
                    ForEach(Array(stages.enumerated()), id: \.element.id) { sIdx, stage in
                        let offset = Self.sCurveOffsets[sIdx % Self.sCurveOffsets.count]
                        let unlocked = store.isStageUnlocked(stage, in: stages)
                        let record = store.completedStages[stage.id]
                        let isCompleted = (record?.stars ?? 0) >= 1
                        let isCurrentTarget = unlocked && !isCompleted && (stage.id == nextStageId)

                        VStack(spacing: 0) {
                            if sIdx > 0 {
                                let prevOffset = Self.sCurveOffsets[(sIdx - 1) % Self.sCurveOffsets.count]
                                let midOffset = (prevOffset + offset) / 2.0
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(unlocked ? palette.primary.opacity(0.45) : palette.line)
                                    .frame(width: 5, height: 22)
                                    .offset(x: midOffset)
                                    .padding(.vertical, 2)
                            }

                            windingStageNode(
                                stage: stage,
                                unlocked: unlocked,
                                record: record,
                                isCurrentTarget: isCurrentTarget
                            )
                            .offset(x: offset)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 10)
            } else if isLocked {
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11))
                        .foregroundColor(palette.ink2)
                    Text("Clear the previous Boss Checkpoint or tap Set Level to unlock \(level).")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                }
            }
        }
        .opacity(isLocked ? 0.8 : 1.0)
        .catCard(
            palette: palette,
            cornerRadius: 22,
            padding: 14,
            borderColor: isCurrent ? palette.primary : palette.line
        )
    }

    private func windingStageNode(
        stage: LessonStage,
        unlocked: Bool,
        record: StageCompletionRecord?,
        isCurrentTarget: Bool
    ) -> some View {
        let stars = record?.stars ?? 0
        let isCompleted = stars >= 1
        let diameter: CGFloat = stage.isBoss ? 78 : 66

        let nodeFill: Color = {
            if !unlocked { return palette.surface2 }
            if stage.isBoss {
                return isCompleted ? Color(hex: "#D97706") : Color(hex: "#F59E0B")
            }
            if isCompleted { return palette.success }
            return palette.primary
        }()

        let lipColor: Color = {
            if !unlocked { return palette.line }
            if stage.isBoss { return Color(hex: "#B45309") }
            if isCompleted { return Color(hex: "#165B31") }
            return palette.inverse
        }()

        let iconFg: Color = {
            if !unlocked { return palette.ink2 }
            if stage.isBoss { return Color.white }
            return isCompleted ? palette.onSuccess : palette.onPrimary
        }()

        return VStack(spacing: 6) {
            if isCurrentTarget {
                Text(stage.isBoss ? "BOSS START" : "START")
                    .font(.system(size: 11, weight: .heavy))
                    .tracking(0.8)
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(stage.isBoss ? Color(hex: "#D97706") : palette.primary)
                            .shadow(color: palette.primary.opacity(0.35), radius: 6, x: 0, y: 2)
                    )
                    .scaleEffect(pulseCurrentNode ? 1.05 : 0.98)
            }

            Button {
                if unlocked {
                    store.startStagePractice(stage.id)
                } else {
                    store.haptic(.warning)
                    store.showToast("Clear the previous stage to unlock \"\(stage.title)\"")
                }
            } label: {
                ZStack {
                    if isCurrentTarget {
                        Circle()
                            .stroke(
                                (stage.isBoss ? Color(hex: "#F59E0B") : palette.primary).opacity(pulseCurrentNode ? 0.5 : 0.2),
                                lineWidth: 5
                            )
                            .frame(width: diameter + 14, height: diameter + 14)
                            .scaleEffect(pulseCurrentNode ? 1.06 : 0.96)
                    }

                    // Tactile 3D Duolingo bottom lip
                    Circle()
                        .fill(lipColor)
                        .frame(width: diameter, height: diameter)
                        .offset(y: 5)

                    // Main circular stage disc
                    Circle()
                        .fill(nodeFill)
                        .frame(width: diameter, height: diameter)
                        .overlay(
                            Circle()
                                .stroke(
                                    stage.isBoss && unlocked ? Color(hex: "#FEF3C7") : Color.white.opacity(unlocked ? 0.35 : 0.0),
                                    lineWidth: stage.isBoss ? 3 : 2
                                )
                        )

                    if !unlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: stage.isBoss ? 24 : 20, weight: .bold))
                            .foregroundColor(iconFg)
                    } else {
                        Image(systemName: stage.isBoss ? "trophy.fill" : (isCompleted ? "checkmark" : stage.sfSymbol))
                            .font(.system(size: stage.isBoss ? 28 : 22, weight: .bold))
                            .foregroundColor(iconFg)
                    }
                }
                .padding(.bottom, 5)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("\(stage.title), \(unlocked ? (isCompleted ? "Completed \(stars) stars" : "Unlocked") : "Locked")")

            // 1–3 Star Rating Strip
            if unlocked {
                HStack(spacing: 3) {
                    ForEach(1...3, id: \.self) { starIdx in
                        Image(systemName: starIdx <= stars ? "star.fill" : "star")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(starIdx <= stars ? Color(hex: "#F59E0B") : palette.line)
                    }
                }
            }

            VStack(spacing: 2) {
                Text(stage.isBoss ? "Boss Checkpoint" : stage.title)
                    .font(CatFont.labelMd)
                    .foregroundColor(unlocked ? palette.ink : palette.ink2)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                if unlocked, let rec = record, rec.stars >= 1 {
                    Text("\(rec.bestAccuracy)% · +\(rec.xpEarned) XP")
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(palette.success)
                } else if unlocked {
                    Text("+\(stage.baseXp) XP")
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(palette.primary)
                } else {
                    Text("Locked")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(palette.ink2.opacity(0.8))
                }
            }
            .frame(maxWidth: 168)

            // Quick grammar guide link for regular unlocked stages
            if unlocked && !stage.isBoss, let firstGrammarId = stage.grammarIds.first {
                Button {
                    store.navigate(to: .grammarPoint, grammarId: firstGrammarId)
                } label: {
                    Text("Guide")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(palette.ink2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(.vertical, 4)
    }
}
