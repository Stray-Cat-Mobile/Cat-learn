// Port of src/views/GrammarDeckView.tsx
// Evidence: apps/Cat-learn/src/views/GrammarDeckView.tsx

import SwiftUI

public struct GrammarDeckView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var query: String = ""

    private var meta: TrackMeta { store.currentTrackMeta }

    private var trackAll: [GrammarPointItem] {
        store.grammarPoints.filter { $0.track == store.activeTrack }
    }

    private var breakdown: RetentionBreakdown {
        SRSEngine.calculateRetentionBreakdown(trackAll)
    }

    private var deckSubtitle: String {
        store.isFreshStart
            ? "\(breakdown.masteredCount) of \(trackAll.count) learned"
            : meta.deckLearnedSummary
    }

    private var deckPctLabel: String {
        store.isFreshStart ? "\(breakdown.masteredPct)%" : meta.deckPct
    }

    private var items: [GrammarPointItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trackAll.filter { g in
            guard !q.isEmpty else { return true }
            return g.title.lowercased().contains(q)
                || g.meaningShort.lowercased().contains(q)
                || g.nuance.lowercased().contains(q)
                || g.pos.lowercased().contains(q)
        }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TrackSwitcherView(store: store, palette: palette)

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
                        Text("No grammar points match \"\(query)\".")
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink2)
                    }
                    .frame(maxWidth: .infinity)
                    .catCard(palette: palette, padding: 24)
                } else {
                    VStack(spacing: 10) {
                        ForEach(items) { item in
                            Button {
                                store.haptic(.selection)
                                store.navigate(to: .grammarPoint, grammarId: item.id)
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.title)
                                            .font(CatFont.titleLg)
                                            .foregroundColor(palette.ink)
                                        Text(item.meaningShort)
                                            .font(CatFont.bodySm)
                                            .foregroundColor(palette.ink2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    HStack(spacing: 6) {
                                        Text("\(item.score)%")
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
