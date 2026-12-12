// Port of src/views/GrammarDeckView.tsx
// Evidence: apps/Cat-learn/src/views/GrammarDeckView.tsx

import SwiftUI

private enum DeckFilter: String, CaseIterable {
    case all
    case due
    case learning
    case mastered

    var label: String {
        switch self {
        case .all: return "All"
        case .due: return "Due"
        case .learning: return "Learning"
        case .mastered: return "Mastered"
        }
    }
}

public struct GrammarDeckView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var query: String = ""
    @State private var srsFilter: DeckFilter = .all

    private var meta: TrackMeta { store.currentTrackMeta }
    private var stats: TrackStatsSummary { store.trackStats }

    private var dueSet: Set<String> {
        Set(store.dueGrammarPoints.map(\.id))
    }

    private var trackAll: [GrammarPointItem] {
        store.grammarPoints.filter {
            $0.track == store.activeTrack && store.isGrammarUnlocked($0)
        }
    }

    private var lockedTrackAll: [GrammarPointItem] {
        store.grammarPoints.filter {
            $0.track == store.activeTrack && !store.isGrammarUnlocked($0)
        }
    }

    private var deckSubtitle: String {
        "\(store.currentTrackLevel) · \(stats.masteredCount) of \(stats.totalCount) mastered · \(stats.dueCount) due"
    }

    private var deckPctLabel: String {
        "\(stats.masteredPct)%"
    }

    private var items: [GrammarPointItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trackAll.filter { g in
            switch srsFilter {
            case .all:
                break
            case .due:
                if !dueSet.contains(g.id) { return false }
            case .learning:
                if store.isFreshStart && store.grammarProgress[g.id] == nil { return false }
                if g.status == .mastered || g.srsStageNum < 2 { return false }
            case .mastered:
                if store.isFreshStart && store.grammarProgress[g.id] == nil { return false }
                if g.status != .mastered { return false }
            }

            guard !q.isEmpty else { return true }
            return g.title.lowercased().contains(q)
                || g.meaningShort.lowercased().contains(q)
                || g.nuance.lowercased().contains(q)
                || g.pos.lowercased().contains(q)
        }
    }

    private var lockedItems: [GrammarPointItem] {
        guard srsFilter == .all else { return [] }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return lockedTrackAll }
        return lockedTrackAll.filter { g in
            g.title.lowercased().contains(q)
                || g.meaningShort.lowercased().contains(q)
                || g.nuance.lowercased().contains(q)
                || g.pos.lowercased().contains(q)
        }
    }

    private func filterCount(_ filter: DeckFilter) -> Int {
        switch filter {
        case .all: return stats.totalCount
        case .due: return stats.dueCount
        case .learning: return stats.learningCount
        case .mastered: return stats.masteredCount
        }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TrackSwitcherView(store: store, palette: palette)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(DeckFilter.allCases, id: \.rawValue) { chip in
                            let active = srsFilter == chip
                            Button {
                                store.haptic(.selection)
                                srsFilter = chip
                            } label: {
                                Text("\(chip.label) (\(filterCount(chip)))")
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

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16))
                        .foregroundColor(palette.ink2)
                    TextField("Search grammar or meaning...", text: $query)
                        .font(CatFont.bodyMd)
                        .foregroundColor(palette.ink)
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(palette.ink2)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    Capsule()
                        .fill(palette.surface)
                        .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                )

                if items.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 26))
                            .foregroundColor(palette.ink2)
                        Text(
                            query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? "No \(srsFilter.label.lowercased()) grammar points in \(store.currentTrackLevel)."
                                : "No unlocked grammar points match \"\(query)\"."
                        )
                        .font(CatFont.bodyMd)
                        .foregroundColor(palette.ink2)
                        .multilineTextAlignment(.center)

                        if srsFilter != .all {
                            Button {
                                srsFilter = .all
                            } label: {
                                Text("Show All")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onPrimarySoft)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(palette.primarySoft))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .catCard(palette: palette, padding: 24)
                } else {
                    VStack(spacing: 10) {
                        ForEach(items) { item in
                            let isDue = dueSet.contains(item.id)
                            Button {
                                store.haptic(.selection)
                                store.navigate(to: .grammarPoint, grammarId: item.id)
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack(spacing: 6) {
                                            Text(item.title)
                                                .font(CatFont.titleLg)
                                                .foregroundColor(palette.ink)
                                            Text(item.srsStage)
                                                .font(CatFont.labelSm)
                                                .foregroundColor(palette.ink2)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(palette.surface2))
                                            if isDue {
                                                Text("Due")
                                                    .font(CatFont.labelSm)
                                                    .foregroundColor(palette.onPrimary)
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 2)
                                                    .background(Capsule().fill(palette.primary))
                                            }
                                        }
                                        Text(item.meaningShort)
                                            .font(CatFont.bodySm)
                                            .foregroundColor(palette.ink2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    HStack(spacing: 6) {
                                        Text(item.retention)
                                            .font(CatFont.labelSm)
                                            .monospacedDigit()
                                            .foregroundColor(item.status == .mastered ? palette.onSuccess : palette.onPrimarySoft)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(item.status == .mastered ? palette.success : palette.primarySoft))

                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(palette.ink2)
                                    }
                                }
                                .catCard(palette: palette)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                }

                if !lockedItems.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(palette.ink2)
                            Text("Locked · Higher Levels (\(lockedItems.count))")
                                .font(CatFont.headlineSm)
                                .foregroundColor(palette.ink2)
                            Spacer()
                            Button {
                                store.navigate(to: .roadmap)
                            } label: {
                                Text("Roadmap")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onPrimarySoft)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(palette.primarySoft))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }

                        ForEach(lockedItems) { item in
                            HStack(spacing: 12) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 14))
                                    .foregroundColor(palette.ink2)
                                    .frame(width: 32, height: 32)
                                    .background(Circle().fill(palette.surface2))

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(CatFont.titleMd)
                                        .foregroundColor(palette.ink2)
                                    Text(item.meaningShort)
                                        .font(CatFont.bodySm)
                                        .foregroundColor(palette.ink2.opacity(0.85))
                                        .lineLimit(1)
                                }

                                Spacer()

                                Text("Requires \(item.level)")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.ink2)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(palette.surface2))
                            }
                            .opacity(0.75)
                            .catCard(palette: palette, cornerRadius: 18, padding: 12)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            SubPageHeaderView(
                title: meta.deckTitle,
                subtitle: deckSubtitle,
                store: store,
                palette: palette
            ) {
                Text(deckPctLabel)
                    .font(CatFont.labelMd)
                    .monospacedDigit()
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.primarySoft))
            }
        }
    }
}
