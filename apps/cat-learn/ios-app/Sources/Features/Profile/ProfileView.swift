// Port of src/views/ProfileView.tsx
// Evidence: apps/Cat-learn/src/views/ProfileView.tsx

import SwiftUI

private let dayLabels = ["M", "T", "W", "T", "F", "S", "S"]
private let goalOptions = [10, 20, 30, 45]

public struct ProfileView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var showAllMilestones: Bool = false
    @State private var editSheetOpen: Bool = false
    @State private var nameDraft: String = ""

    @State private var newProfileSheetOpen: Bool = false
    @State private var newProfileName: String = ""
    @State private var newProfileTrack: TrackKey = .jlpt
    @State private var newProfileGoal: Int = 20
    @State private var newProfileFresh: Bool = true

    private var meta: TrackMeta { store.currentTrackMeta }
    private var stats: TrackStatsSummary { store.trackStats }
    private var levelInfo: XPLevelInfo { store.xpLevelInfo }

    private var weekDates: [String] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let now = Date()
        let startOfToday = cal.startOfDay(for: now)
        let clampedTodayIdx = min(6, max(0, store.todayIndex))
        let monday = cal.date(byAdding: .day, value: -clampedTodayIdx, to: startOfToday) ?? startOfToday
        return (0..<7).map { offset in
            let d = cal.date(byAdding: .day, value: offset, to: monday) ?? monday
            let comps = cal.dateComponents([.year, .month, .day], from: d)
            return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
        }
    }

    private var checkinDateSet: Set<String> {
        Set(store.dailyCheckins.map(\.dateIso))
    }

    private var dayCheckedStates: [Bool] {
        weekDates.enumerated().map { idx, iso in
            checkinDateSet.contains(iso) || (store.weeklyCheckins.indices.contains(idx) && store.weeklyCheckins[idx])
        }
    }

    private var completedDays: Int {
        dayCheckedStates.filter { $0 }.count
    }

    private var recentHistory: [StudyHistoryEntry] {
        Array(store.studyHistory.prefix(5))
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                profileCard
                learnerProfilesSection
                studyLanguageSection
                weeklyRoadmapSection
                studyMetricsBar
                milestonesSection
                historySection
                accountSettingsSummary
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            MainAppBarView(title: "Profile", store: store, palette: palette)
        }
        .sheet(isPresented: $editSheetOpen) {
            editProfileSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $newProfileSheetOpen) {
            createProfileSheet
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var profileCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                if store.activeProfileId == "default" && store.learnerName == "Kenji" {
                    AsyncImage(url: TracksData.kenjiAvatarImageURL) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        default:
                            initialAvatar
                        }
                    }
                    .frame(width: 64, height: 64)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(palette.primarySoft, lineWidth: 2))
                } else {
                    initialAvatar
                        .frame(width: 64, height: 64)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(palette.primary, lineWidth: 2))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(store.learnerName)
                        .font(CatFont.headlineMd)
                        .foregroundColor(palette.ink)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        Text(store.currentTrackLevel)
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onPrimarySoft)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.primarySoft))
                        Text("Lv.\(levelInfo.level) \(levelInfo.title) · \(store.xpEarned) XP")
                            .font(CatFont.labelSm)
                            .monospacedDigit()
                            .foregroundColor(palette.ink2)
                            .lineLimit(1)
                    }
                }

                Spacer()

                Button {
                    nameDraft = store.learnerName
                    editSheetOpen = true
                } label: {
                    Text("Edit")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Edit learner profile")
            }

            VStack(spacing: 5) {
                HStack {
                    Text("Level \(levelInfo.level) · \(levelInfo.title)")
                    Spacer()
                    Text("\(levelInfo.xpIntoLevel) / \(levelInfo.xpForNextLevel) XP")
                }
                .font(CatFont.labelSm)
                .monospacedDigit()
                .foregroundColor(palette.ink2)

                ProgressBarView(
                    progress: Double(levelInfo.progressPct) / 100.0,
                    palette: palette,
                    trackColor: palette.surface2,
                    height: 8
                )
            }

            HStack(spacing: 8) {
                profileStat(value: "\(store.completedStageCount())", label: "Stages (\(store.totalStarsEarned())★)", color: palette.ink)
                profileStat(value: "\(store.streakDays)d", label: "Streak (Best \(store.longestStreak)d)", color: palette.ink)
                profileStat(value: "\(store.xpToday)/\(store.dailyXpGoal)", label: "Today XP", color: palette.primary)
            }
            .padding(.top, 12)
            .overlay(Rectangle().fill(palette.line).frame(height: 1), alignment: .top)
        }
        .catCard(palette: palette)
    }

    private var initialAvatar: some View {
        Circle()
            .fill(palette.primarySoft)
            .overlay(
                Text(String(store.learnerName.prefix(1)).uppercased())
                    .font(CatFont.headlineMd)
                    .foregroundColor(palette.onPrimarySoft)
            )
    }

    private func profileStat(value: String, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(CatFont.headlineSm)
                .monospacedDigit()
                .foregroundColor(color)
            Text(label)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var learnerProfilesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Learner Profiles")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Button {
                    newProfileName = ""
                    newProfileTrack = store.activeTrack
                    newProfileGoal = store.dailyGoalMinutes
                    newProfileFresh = true
                    newProfileSheetOpen = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 13, weight: .semibold))
                        Text("New Profile")
                            .font(CatFont.labelSm)
                    }
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.primarySoft))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            VStack(spacing: 0) {
                if store.profiles.isEmpty {
                    Text("Active profile: \(store.learnerName) (\(store.activeProfileId))")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                } else {
                    ForEach(Array(store.profiles.enumerated()), id: \.element.id) { idx, p in
                        if idx > 0 { rowDivider }
                        let isActive = p.id == store.activeProfileId
                        let pLevel = GamificationEngine.calculateXpLevelInfo(totalXp: p.xpEarned)
                        Button {
                            guard !isActive else { return }
                            store.switchProfile(p.id)
                            store.showToast("Switched to \(p.learnerName)")
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(isActive ? palette.primary : palette.surface2)
                                    .frame(width: 36, height: 36)
                                    .overlay(
                                        Text(String(p.learnerName.prefix(1)).uppercased())
                                            .font(CatFont.titleMd)
                                            .foregroundColor(isActive ? palette.onPrimary : palette.ink2)
                                    )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.learnerName)
                                        .font(CatFont.titleMd)
                                        .foregroundColor(palette.ink)
                                        .lineLimit(1)
                                    Text("\(p.activeTrack.rawValue.uppercased()) · Lvl \(pLevel.level) · \(p.xpEarned) XP · \(p.streakDays)d streak")
                                        .font(CatFont.bodySm)
                                        .monospacedDigit()
                                        .foregroundColor(palette.ink2)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Text(isActive ? "Active" : "Switch")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(isActive ? palette.onPrimary : palette.ink2)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(isActive ? palette.primary : palette.surface2))
                            }
                            .padding(14)
                            .background(isActive ? palette.primarySoft.opacity(0.35) : Color.clear)
                        }
                        .disabled(isActive)
                        .buttonStyle(.plain)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private var studyLanguageSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Study Language & Theme")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Text(meta.themeName)
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(palette.primarySoft))
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(TrackKey.allCases) { key in
                    let t = TracksData.trackMeta[key]!
                    let on = store.activeTrack == key
                    Button {
                        store.setActiveTrack(key)
                        store.showToast("Switched to \(t.levelBadge) (\(t.themeName))")
                    } label: {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(Color(hex: t.swatchHex))
                                .frame(width: 16, height: 16)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.nativeLabel)
                                    .font(CatFont.titleMd)
                                    .foregroundColor(palette.ink)
                                    .lineLimit(1)
                                Text(t.themeName)
                                    .font(CatFont.bodySm)
                                    .foregroundColor(palette.ink2)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(on ? palette.primary : palette.line, lineWidth: on ? 2 : 1)
                        )
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
    }

    private var weeklyRoadmapSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Weekly Study Roadmap")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Text("\(completedDays) / 7 days")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.onSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(palette.secondary))
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(store.currentTrackLevel) · \(store.dailyGoalMinutes) min/day")
                        .font(CatFont.titleMd)
                        .foregroundColor(palette.ink)
                    Spacer()
                    Button {
                        store.navigate(to: .tests)
                    } label: {
                        Text("Take Check")
                            .font(CatFont.labelSm)
                            .underline()
                            .foregroundColor(palette.primary)
                    }
                }

                HStack(spacing: 5) {
                    ForEach(0..<7, id: \.self) { i in
                        let iso = weekDates[i]
                        let dayNum = Int(iso.suffix(2)) ?? (i + 1)
                        let done = dayCheckedStates[i]
                        let isToday = i == store.todayIndex
                        Button {
                            store.toggleTodayCheckin(dateIso: isToday ? nil : iso)
                            store.showToast(
                                done
                                    ? "Unchecked \(isToday ? "today" : iso)"
                                    : "Checked in \(isToday ? "today" : iso)!"
                            )
                        } label: {
                            VStack(spacing: 2) {
                                Text(dayLabels[i])
                                    .font(CatFont.labelSm)
                                Text("\(dayNum)")
                                    .font(.system(size: 10, weight: .medium))
                                    .monospacedDigit()
                                    .opacity(0.8)
                            }
                            .foregroundColor(
                                done ? palette.onPrimary : (isToday ? palette.onPrimarySoft : palette.ink2)
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(done ? palette.primary : (isToday ? palette.primarySoft : palette.surface2))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(isToday && !done ? palette.primary : Color.clear, lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityLabel("Toggle check-in for \(iso)\(isToday ? " (Today)" : "")")
                    }
                }

                Text("Week of \(weekDates.first ?? "") to \(weekDates.last ?? "") · Tap any day to toggle")
                    .font(CatFont.bodySm)
                    .foregroundColor(palette.ink2)
            }
            .catCard(palette: palette)
        }
    }

    private var studyMetricsBar: some View {
        HStack(spacing: 0) {
            metricCol(
                label: "Daily XP Goal",
                value: "\(store.xpToday)/\(store.dailyXpGoal)",
                delta: "\(store.dailyXpProgressPct)% done",
                deltaColor: palette.primary,
                sub: "\(store.dailyGoalMinutes) min/day"
            )
            Rectangle().fill(palette.line).frame(width: 1)
            metricCol(
                label: "Study Streak",
                value: "\(store.streakDays) \(store.streakDays == 1 ? "day" : "days")",
                delta: "Best \(store.longestStreak)d · \(store.streakFreezes)❄",
                deltaColor: palette.success,
                sub: store.streakDays == 0 ? "Start today" : "\(completedDays)/7 this week"
            )
            Rectangle().fill(palette.line).frame(width: 1)
            metricCol(
                label: "Stages Cleared",
                value: "\(store.completedStageCount())",
                delta: "\(store.totalStarsEarned())★ earned",
                deltaColor: palette.success,
                sub: String(format: "%.1f%% ret.", stats.retentionPct)
            )
        }
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
    }

    private func metricCol(label: String, value: String, delta: String, deltaColor: Color, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(CatFont.labelSm).foregroundColor(palette.ink2)
            Text(value).font(CatFont.headlineSm).monospacedDigit().foregroundColor(palette.ink)
            Text(delta).font(CatFont.labelSm).monospacedDigit().foregroundColor(deltaColor)
            Text(sub).font(CatFont.bodySm).foregroundColor(palette.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
    }

    private var hasUnlockedMilestones: Bool {
        !(store.xpEarned == 0 && store.streakDays == 0 && stats.totalReviews == 0 && store.readNewsIds.isEmpty && store.completedStages.isEmpty)
    }

    private var milestonesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Milestones")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Text(hasUnlockedMilestones ? "\(showAllMilestones ? 4 : 3)" : "0")
                    .font(CatFont.labelMd)
                    .monospacedDigit()
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.primarySoft))
                Spacer()
                if hasUnlockedMilestones {
                    Button {
                        showAllMilestones.toggle()
                    } label: {
                        Text(showAllMilestones ? "Less" : "View All")
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onPrimarySoft)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(palette.primarySoft))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }

            if !hasUnlockedMilestones {
                Text("No milestones unlocked yet. Complete a stage or review to unlock milestones.")
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .catCard(palette: palette, padding: 20)
            } else {
                VStack(spacing: 0) {
                    milestoneRow(
                        icon: "trophy.fill",
                        iconBg: palette.secondary,
                        iconFg: palette.onSecondary,
                        title: "\(store.currentTrackLevel) Stage Progress",
                        sub: "\(store.completedStageCount(for: store.activeTrack)) stages · \(store.totalStarsEarned(for: store.activeTrack))★ earned",
                        badge: "\(stats.masteredPct)%"
                    )
                    rowDivider
                    milestoneRow(
                        icon: "flame.fill",
                        iconBg: palette.primarySoft,
                        iconFg: palette.onPrimarySoft,
                        title: "\(store.streakDays)-Day Study Streak",
                        sub: "Longest \(store.longestStreak)d · \(store.streakFreezes) freezes left",
                        badge: "\(store.streakDays)d"
                    )
                    rowDivider
                    milestoneRow(
                        icon: "rosette",
                        iconBg: palette.tertiary,
                        iconFg: palette.onTertiary,
                        title: "\(levelInfo.title) Rank",
                        sub: "\(store.xpEarned) total XP earned",
                        badge: "Lv.\(levelInfo.level)"
                    )
                    if showAllMilestones {
                        rowDivider
                        milestoneRow(
                            icon: "newspaper.fill",
                            iconBg: palette.surface2,
                            iconFg: palette.onSurface2,
                            title: "Daily News Reader",
                            sub: "Graded articles completed",
                            badge: "\(store.readNewsIds.count)"
                        )
                    }
                }
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
            }
        }
    }

    private func milestoneRow(icon: String, iconBg: Color, iconFg: Color, title: String, sub: String, badge: String) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(iconBg).frame(width: 36, height: 36)
                Image(systemName: icon).font(.system(size: 16)).foregroundColor(iconFg)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(CatFont.titleMd).foregroundColor(palette.ink)
                Text(sub).font(CatFont.bodySm).foregroundColor(palette.ink2)
            }
            Spacer()
            Text(badge).font(CatFont.labelMd).monospacedDigit().foregroundColor(palette.ink)
        }
        .padding(16)
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Study History")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Text("\(store.studyHistory.count)")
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
                    Text("Deck")
                        .font(CatFont.labelMd)
                        .foregroundColor(palette.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.surface))
                        .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            if recentHistory.isEmpty {
                Text("No study history yet. Start an SRS review or mini test to log activity!")
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .catCard(palette: palette, padding: 20)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(recentHistory.enumerated()), id: \.element.id) { idx, item in
                        if idx > 0 { rowDivider }
                        Button {
                            if let gid = item.grammarId {
                                store.navigate(to: .grammarPoint, grammarId: gid)
                            } else {
                                store.navigate(to: .stats)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle().fill(palette.surface2).frame(width: 36, height: 36)
                                    Image(systemName: "clock.arrow.circlepath").font(.system(size: 15)).foregroundColor(palette.onSurface2)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(CatFont.titleMd).foregroundColor(palette.ink).lineLimit(1)
                                    Text(item.subtitle).font(CatFont.bodySm).foregroundColor(palette.ink2).lineLimit(1)
                                }
                                Spacer()
                                HStack(spacing: 6) {
                                    Text("+\(item.xp) XP").font(CatFont.labelSm).monospacedDigit().foregroundColor(palette.primary)
                                    Text(item.dateLabel).font(CatFont.labelSm).monospacedDigit().foregroundColor(palette.ink2)
                                }
                            }
                            .padding(16)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
            }
        }
    }

    private var accountSettingsSummary: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Account Settings")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

            VStack(spacing: 0) {
                accountRow("Profile ID", value: store.activeProfileId)
                rowDivider
                accountRow("Current Level", value: store.currentTrackLevel)
                rowDivider
                accountRow("Daily XP Goal", value: "\(store.dailyXpGoal) XP")
                rowDivider
                accountRow("Streak Freezes", value: "\(store.streakFreezes)")
                rowDivider
                accountRow("SRS Interval", value: store.srsMultiplier.badgeLabel)
            }
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
        }
    }

    private func accountRow(_ key: String, value: String) -> some View {
        HStack {
            Text(key).font(CatFont.bodyMd).foregroundColor(palette.ink2)
            Spacer()
            Text(value).font(CatFont.titleMd).foregroundColor(palette.ink)
        }
        .padding(16)
    }

    private var rowDivider: some View {
        Rectangle().fill(palette.line).frame(height: 1)
    }

    private var editProfileSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Display Name")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                    TextField("Kenji", text: $nameDraft)
                        .font(CatFont.bodyMd)
                        .foregroundColor(palette.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(palette.surface2)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(palette.line, lineWidth: 1)
                                )
                        )
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Daily Goal")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                    HStack(spacing: 8) {
                        ForEach(goalOptions, id: \.self) { mins in
                            let active = store.dailyGoalMinutes == mins
                            Button {
                                store.setDailyGoalMinutes(mins)
                            } label: {
                                Text("\(mins)m")
                                    .font(CatFont.labelMd)
                                    .monospacedDigit()
                                    .foregroundColor(active ? palette.onPrimary : palette.ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(active ? palette.primary : palette.surface2)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(active ? palette.primary : palette.line, lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                }

                Button {
                    let trimmed = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    store.setLearnerName(trimmed)
                    editSheetOpen = false
                    store.showToast("Profile updated")
                } label: {
                    Text("Save Changes")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())

                Spacer()
            }
            .padding(16)
            .background(palette.surface.ignoresSafeArea())
            .navigationTitle("Edit Learner Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        editSheetOpen = false
                    }
                }
            }
        }
    }

    private var createProfileSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Each profile stores independent SRS progress, check-ins, and history in local SQLite.")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Learner Name")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        TextField("e.g. Sakura", text: $newProfileName)
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(palette.surface2)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(palette.line, lineWidth: 1)
                                    )
                            )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Starting Track")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        HStack(spacing: 8) {
                            ForEach(TrackKey.allCases) { tk in
                                let active = newProfileTrack == tk
                                Button {
                                    newProfileTrack = tk
                                } label: {
                                    Text(tk.rawValue.uppercased())
                                        .font(CatFont.labelSm)
                                        .foregroundColor(active ? palette.onPrimary : palette.ink)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(active ? palette.primary : palette.surface2)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                        .stroke(active ? palette.primary : palette.line, lineWidth: 1)
                                                )
                                        )
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Daily Goal")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        HStack(spacing: 8) {
                            ForEach(goalOptions, id: \.self) { mins in
                                let active = newProfileGoal == mins
                                Button {
                                    newProfileGoal = mins
                                } label: {
                                    Text("\(mins)m")
                                        .font(CatFont.labelSm)
                                        .monospacedDigit()
                                        .foregroundColor(active ? palette.onPrimary : palette.ink)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(active ? palette.primary : palette.surface2)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                        .stroke(active ? palette.primary : palette.line, lineWidth: 1)
                                                )
                                        )
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                        }
                    }

                    Toggle(isOn: $newProfileFresh) {
                        Text("Start fresh at 0 XP & Stage 1")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink)
                    }
                    .tint(palette.primary)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))

                    Button {
                        let trimmed = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        if let created = store.createProfile(
                            learnerName: trimmed,
                            activeTrack: newProfileTrack,
                            dailyGoalMinutes: newProfileGoal,
                            translationLang: store.translationLang,
                            freshStart: newProfileFresh
                        ) {
                            newProfileName = ""
                            newProfileSheetOpen = false
                            store.showToast("Created profile \"\(created.learnerName)\"")
                        } else {
                            store.showToast("Could not create profile")
                        }
                    } label: {
                        Text("Create & Switch Profile")
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.onPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Capsule().fill(palette.primary))
                    }
                    .disabled(newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .opacity(newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1.0)
                    .buttonStyle(PressScaleButtonStyle())
                }
                .padding(16)
            }
            .background(palette.surface.ignoresSafeArea())
            .navigationTitle("Create Learner Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        newProfileSheetOpen = false
                    }
                }
            }
        }
    }
}
