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

    private var meta: TrackMeta { store.currentTrackMeta }
    private var levelInfo: LearnerLevelInfo { SRSEngine.calculateLearnerLevel(xp: store.xpEarned) }
    private var trackGrammar: [GrammarPointItem] {
        store.grammarPoints.filter { $0.track == store.activeTrack }
    }
    private var breakdown: RetentionBreakdown {
        SRSEngine.calculateRetentionBreakdown(trackGrammar)
    }
    private var completedDays: Int {
        store.weeklyCheckins.filter { $0 }.count
    }
    private var recentHistory: [StudyHistoryEntry] {
        Array(store.studyHistory.prefix(5))
    }
    private var pendingCount: Int {
        store.isFreshStart ? breakdown.pendingCount : meta.pendingCount
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                profileCard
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
    }

    private var profileCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                AsyncImage(url: TracksData.kenjiAvatarImageURL) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        Circle()
                            .fill(palette.primarySoft)
                            .overlay(
                                Text(String(store.learnerName.prefix(1)).uppercased())
                                    .font(CatFont.headlineMd)
                                    .foregroundColor(palette.onPrimarySoft)
                            )
                    }
                }
                .frame(width: 64, height: 64)
                .clipShape(Circle())
                .overlay(Circle().stroke(palette.primarySoft, lineWidth: 2))

                VStack(alignment: .leading, spacing: 5) {
                    Text(store.learnerName)
                        .font(CatFont.headlineMd)
                        .foregroundColor(palette.ink)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        Text(meta.levelBadge)
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onPrimarySoft)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.primarySoft))
                        Text("Lvl \(levelInfo.level) · \(store.xpEarned) XP")
                            .font(CatFont.labelSm)
                            .monospacedDigit()
                            .foregroundColor(palette.ink2)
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
                    Text("Level \(levelInfo.level)")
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
                profileStat(value: "\(pendingCount)", label: "Reviews", color: palette.ink)
                profileStat(value: "\(store.streakDays)", label: "Streak", color: palette.ink)
                profileStat(value: String(format: "%.1f%%", breakdown.retentionPct), label: "Retention", color: palette.primary)
            }
            .padding(.top, 12)
            .overlay(Rectangle().fill(palette.line).frame(height: 1), alignment: .top)
        }
        .catCard(palette: palette)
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
                Text("Day \(completedDays) / 7")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.onSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(palette.secondary))
            }

            VStack(spacing: 12) {
                HStack {
                    Text("\(meta.levelBadge) · \(store.dailyGoalMinutes) min/day")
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
                        let done = store.weeklyCheckins.indices.contains(i) ? store.weeklyCheckins[i] : false
                        let label = dayLabels[i]
                        if i == 3 {
                            Button {
                                store.toggleTodayCheckin()
                                store.showToast(done ? "Unchecked today" : "Today checked off!")
                            } label: {
                                Text(label)
                                    .font(CatFont.labelSm)
                                    .foregroundColor(done ? palette.onPrimary : palette.onPrimarySoft)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(done ? palette.primary : palette.primarySoft)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(palette.primary, lineWidth: done ? 0 : 1)
                                            )
                                    )
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .accessibilityLabel("Toggle today check-in")
                        } else {
                            Text(label)
                                .font(CatFont.labelSm)
                                .foregroundColor(done ? palette.onPrimary : palette.ink2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(done ? palette.primary : palette.surface2)
                                )
                        }
                    }
                }
            }
            .catCard(palette: palette)
        }
    }

    private var studyMetricsBar: some View {
        HStack(spacing: 0) {
            metricCol(
                label: "Reviews Due",
                value: "\(pendingCount)",
                delta: store.isFreshStart ? "\(store.reviewsCompletedToday) done today" : "+14 vs yesterday",
                deltaColor: palette.primary,
                sub: "of 150 daily"
            )
            Rectangle().fill(palette.line).frame(width: 1)
            metricCol(
                label: "Study Streak",
                value: "\(store.streakDays) \(store.streakDays == 1 ? "day" : "days")",
                delta: store.isFreshStart ? (store.streakDays == 0 ? "Start today" : "Active streak") : "+1 vs last week",
                deltaColor: palette.success,
                sub: "of 30 days"
            )
            Rectangle().fill(palette.line).frame(width: 1)
            metricCol(
                label: "Retention Rate",
                value: String(format: "%.1f%%", breakdown.retentionPct),
                delta: store.isFreshStart ? "Fresh baseline" : "+2.1% vs last mo",
                deltaColor: palette.success,
                sub: "of 90.0%"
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

    private var milestonesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Milestones")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Text("\(showAllMilestones ? 4 : 3)")
                    .font(CatFont.labelMd)
                    .monospacedDigit()
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.primarySoft))
                Spacer()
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

            VStack(spacing: 0) {
                milestoneRow(
                    icon: "trophy.fill",
                    iconBg: palette.secondary,
                    iconFg: palette.onSecondary,
                    title: "\(meta.levelBadge) Grammar Mastery",
                    sub: store.isFreshStart ? "\(breakdown.masteredCount) of \(trackGrammar.count) mastered" : "Completed core deck",
                    badge: store.isFreshStart ? "\(breakdown.masteredPct)%" : "100%"
                )
                rowDivider
                milestoneRow(
                    icon: "flame.fill",
                    iconBg: palette.primarySoft,
                    iconFg: palette.onPrimarySoft,
                    title: "\(store.streakDays)-Day Bunpro Streak",
                    sub: "Consistent daily reviews",
                    badge: "\(store.streakDays)d"
                )
                rowDivider
                milestoneRow(icon: "rosette", iconBg: palette.tertiary, iconFg: palette.onTertiary, title: "Bunpro Learner Rank", sub: "XP milestone badge", badge: "Lvl \(levelInfo.level)")
                if showAllMilestones {
                    rowDivider
                    milestoneRow(
                        icon: "newspaper.fill",
                        iconBg: palette.surface2,
                        iconFg: palette.onSurface2,
                        title: "Daily News Reader",
                        sub: store.isFreshStart ? "Graded articles read" : "10 graded articles finished",
                        badge: store.isFreshStart ? "\(store.customNews.count)" : "10"
                    )
                }
            }
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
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
                accountRow("Product", value: "Bunpro iOS")
                rowDivider
                accountRow("Current Level", value: meta.levelBadge)
                rowDivider
                accountRow("SRS Interval", value: "Standard (\(store.srsMultiplier.rawValue))")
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
}
