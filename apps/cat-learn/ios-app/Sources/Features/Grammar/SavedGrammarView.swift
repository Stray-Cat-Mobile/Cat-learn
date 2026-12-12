// Port of src/views/SavedGrammarView.tsx
// Evidence: apps/Cat-learn/src/views/SavedGrammarView.tsx

import SwiftUI

private enum SavedFilter: Hashable {
    case all
    case track(TrackKey)
}

public struct SavedGrammarView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var trackFilter: SavedFilter = .all

    private var dueSet: Set<String> {
        var ids = Set<String>()
        for tk in TrackKey.allCases {
            for item in store.dueGrammarPoints(for: tk) {
                ids.insert(item.id)
            }
        }
        return ids
    }

    private var savedAll: [GrammarPointItem] {
        store.grammarPoints.filter { store.savedGrammarIds.contains($0.id) }
    }

    private var savedItems: [GrammarPointItem] {
        switch trackFilter {
        case .all:
            return savedAll
        case .track(let tk):
            return savedAll.filter { $0.track == tk }
        }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                trackFilterPills
                summaryBanner

                if savedItems.isEmpty {
                    emptyStateCard
                } else {
                    VStack(spacing: 10) {
                        ForEach(savedItems) { gp in
                            let isDue = dueSet.contains(gp.id)
                            let isLocked = !store.isGrammarUnlocked(gp)
                            let progressEntry = store.grammarProgress[gp.id]
                            let dueLabel = formatDueBadge(
                                isDue: isDue,
                                dueAt: progressEntry?.dueAt ?? gp.dueAt,
                                nextDueLabel: progressEntry?.nextDueLabel
                            )

                            HStack(alignment: .top, spacing: 10) {
                                Button {
                                    store.haptic(.selection)
                                    store.navigate(to: .grammarPoint, grammarId: gp.id)
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(gp.title)
                                            .font(CatFont.titleLg)
                                            .foregroundColor(isLocked ? palette.ink2 : palette.ink)

                                        HStack(spacing: 6) {
                                            Text(gp.level)
                                                .font(CatFont.labelSm)
                                                .foregroundColor(palette.ink2)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Capsule().fill(palette.surface2))

                                            Text("\(gp.srsStage) · \(gp.score)%")
                                                .font(CatFont.labelSm)
                                                .foregroundColor(stageFg(gp))
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 3)
                                                .background(Capsule().fill(stageBg(gp)))

                                            Text(isLocked ? "Locked" : dueLabel)
                                                .font(CatFont.labelSm)
                                                .foregroundColor(isLocked ? palette.ink2 : (isDue ? palette.onPrimary : palette.ink2))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Capsule().fill(isLocked ? palette.surface2 : (isDue ? palette.primary : palette.surface2)))
                                        }

                                        Text(gp.meaningShort)
                                            .font(CatFont.bodySm)
                                            .foregroundColor(palette.ink2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(PressScaleButtonStyle())

                                VStack(spacing: 6) {
                                    Button {
                                        guard !isLocked else {
                                            store.showToast("Advance to \(gp.level) in Roadmap to practice")
                                            return
                                        }
                                        store.haptic(.medium)
                                        store.navigate(to: .srsSession, grammarId: gp.id)
                                    } label: {
                                        HStack(spacing: 3) {
                                            Image(systemName: isLocked ? "lock.fill" : "play.fill")
                                                .font(.system(size: 11))
                                            Text(isLocked ? "Locked" : "Practice")
                                                .font(CatFont.labelSm)
                                        }
                                        .foregroundColor(isLocked ? palette.ink2 : palette.onPrimarySoft)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(isLocked ? palette.surface2 : palette.primarySoft))
                                    }
                                    .disabled(isLocked)
                                    .buttonStyle(PressScaleButtonStyle())
                                    .accessibilityLabel(isLocked ? "Locked \(gp.title)" : "Practice \(gp.title)")

                                    Button {
                                        store.haptic(.light)
                                        store.toggleSavedGrammar(gp.id)
                                        store.showToast("Removed from Saved")
                                    } label: {
                                        Image(systemName: "bookmark.fill")
                                            .font(.system(size: 17))
                                            .foregroundColor(palette.primary)
                                            .padding(6)
                                    }
                                    .buttonStyle(PressScaleButtonStyle())
                                    .accessibilityLabel("Remove \(gp.title) from saved grammar")
                                }
                            }
                            .opacity(isLocked ? 0.8 : 1.0)
                            .catCard(palette: palette)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            SubPageHeaderView(
                title: "Saved Grammar (\(savedItems.count))",
                subtitle: "Bookmarked points across tracks",
                store: store,
                palette: palette
            ) {
                Button {
                    handleCramSaved()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill").font(.system(size: 12))
                        Text("Cram").font(CatFont.labelMd)
                    }
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    private var trackFilterPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                let allActive = trackFilter == .all
                Button {
                    store.haptic(.selection)
                    trackFilter = .all
                } label: {
                    Text("All (\(savedAll.count))")
                        .font(CatFont.labelMd)
                        .monospacedDigit()
                        .foregroundColor(allActive ? palette.onPrimary : palette.ink2)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(allActive ? palette.primary : palette.surface)
                                .overlay(
                                    Capsule()
                                        .stroke(allActive ? palette.primary : palette.line, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(PressScaleButtonStyle())

                ForEach(TrackKey.allCases) { tk in
                    let count = savedAll.filter { $0.track == tk }.count
                    let active = trackFilter == .track(tk)
                    let label = TracksData.trackMeta[tk]?.shortName ?? tk.rawValue.uppercased()
                    Button {
                        store.haptic(.selection)
                        trackFilter = .track(tk)
                    } label: {
                        Text("\(label) (\(count))")
                            .font(CatFont.labelMd)
                            .monospacedDigit()
                            .foregroundColor(active ? palette.onPrimary : palette.ink2)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(active ? palette.primary : palette.surface)
                                    .overlay(
                                        Capsule()
                                            .stroke(active ? palette.primary : palette.line, lineWidth: 1)
                                    )
                            )
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
    }

    private var summaryBanner: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Bookmarked for Quick Review")
                    .font(CatFont.titleMd)
                    .foregroundColor(palette.ink)
                Text("Tap any grammar point to inspect nuance, hit Practice for SRS, or Cram as flashcards.")
                    .font(CatFont.bodySm)
                    .foregroundColor(palette.ink2)
            }
            Spacer()
            ZStack {
                Circle().fill(palette.primarySoft).frame(width: 40, height: 40)
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 17))
                    .foregroundColor(palette.onPrimarySoft)
            }
        }
        .catCard(palette: palette, backgroundColor: palette.surface2)
    }

    private var emptyStateCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "bookmark")
                .font(.system(size: 28))
                .foregroundColor(palette.ink2)
            Text(emptyMessage)
                .font(CatFont.bodyMd)
                .foregroundColor(palette.ink2)
                .multilineTextAlignment(.center)
            Button {
                if case .track = trackFilter {
                    trackFilter = .all
                } else {
                    store.navigate(to: .grammarList)
                }
            } label: {
                Text(trackFilter == .all ? "Browse Grammar Deck" : "Show All Tracks")
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(palette.primary))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .catCard(palette: palette, padding: 24)
    }

    private var emptyMessage: String {
        switch trackFilter {
        case .all:
            return "No saved grammar points yet. Bookmark any point from the Grammar Deck!"
        case .track(let tk):
            let badge = TracksData.trackMeta[tk]?.levelBadge ?? tk.rawValue.uppercased()
            return "No saved grammar points in \(badge)."
        }
    }

    private func formatDueBadge(isDue: Bool, dueAt: String?, nextDueLabel: String?) -> String {
        if isDue { return "Due now" }
        if let nextDueLabel = nextDueLabel, !nextDueLabel.isEmpty {
            return "Due in \(nextDueLabel)"
        }
        guard let dueDate = SRSEngine.parseISO8601(dueAt) else { return "Scheduled" }
        let now = Date()
        if dueDate <= now { return "Due now" }
        let diffSec = dueDate.timeIntervalSince(now)
        let mins = max(1, Int((diffSec / 60.0).rounded()))
        if mins < 60 { return "Due in \(mins)m" }
        let hours = Int((diffSec / 3600.0).rounded())
        if hours < 24 { return "Due in \(hours)h" }
        let days = ((diffSec / 86400.0) * 10.0).rounded() / 10.0
        if days.truncatingRemainder(dividingBy: 1.0) == 0.0 {
            return "Due in \(Int(days))d"
        }
        return String(format: "Due in %.1fd", days)
    }

    private func stageBg(_ gp: GrammarPointItem) -> Color {
        if gp.status == .mastered { return palette.success }
        if gp.srsStageNum >= 5 { return palette.secondary }
        return palette.primarySoft
    }

    private func stageFg(_ gp: GrammarPointItem) -> Color {
        if gp.status == .mastered { return palette.onSuccess }
        if gp.srsStageNum >= 5 { return palette.onSecondary }
        return palette.onPrimarySoft
    }

    private func handleCramSaved() {
        store.haptic(.medium)
        let unlockedSaved = savedItems.filter { store.isGrammarUnlocked($0) }
        guard !unlockedSaved.isEmpty else {
            store.showToast(
                savedItems.isEmpty
                    ? "Bookmark at least one grammar point to cram"
                    : "Bookmarked items require advancing your level in Roadmap"
            )
            return
        }
        if case .track(let tk) = trackFilter, tk != store.activeTrack {
            store.setActiveTrack(tk)
        } else if trackFilter == .all,
                  !unlockedSaved.contains(where: { $0.track == store.activeTrack }),
                  let first = unlockedSaved.first {
            store.setActiveTrack(first.track)
        }
        store.flashcardSourceMode = .saved
        store.navigate(to: .flashcards)
    }
}
