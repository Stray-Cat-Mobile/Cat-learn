// Port of src/views/SavedGrammarView.tsx
// Evidence: apps/Cat-learn/src/views/SavedGrammarView.tsx

import SwiftUI

public struct SavedGrammarView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    private var savedItems: [GrammarPointItem] {
        store.grammarPoints.filter { store.savedGrammarIds.contains($0.id) }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                summaryBanner

                if savedItems.isEmpty {
                    emptyStateCard
                } else {
                    VStack(spacing: 10) {
                        ForEach(savedItems) { gp in
                            HStack(alignment: .top, spacing: 12) {
                                Button {
                                    store.haptic(.selection)
                                    store.navigate(to: .grammarPoint, grammarId: gp.id)
                                } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack(spacing: 8) {
                                            Text(gp.title)
                                                .font(CatFont.titleLg)
                                                .foregroundColor(palette.ink)
                                            Text(gp.srsStage)
                                                .font(CatFont.labelSm)
                                                .foregroundColor(stageFg(gp))
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 3)
                                                .background(Capsule().fill(stageBg(gp)))
                                        }
                                        Text(gp.meaningShort)
                                            .font(CatFont.bodySm)
                                            .foregroundColor(palette.ink2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(PressScaleButtonStyle())

                                Button {
                                    store.haptic(.light)
                                    store.toggleSavedGrammar(gp.id)
                                    store.showToast("Removed from Saved")
                                } label: {
                                    Image(systemName: "bookmark.fill")
                                        .font(.system(size: 18))
                                        .foregroundColor(palette.primary)
                                        .padding(6)
                                }
                                .buttonStyle(PressScaleButtonStyle())
                                .accessibilityLabel("Remove \(gp.title) from saved grammar")
                            }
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

    private var summaryBanner: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Bookmarked for Quick Review")
                    .font(CatFont.titleMd)
                    .foregroundColor(palette.ink)
                Text("Tap any grammar point to inspect nuance, or hit Cram to drill them as flashcards.")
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
            Text("No saved grammar points yet. Bookmark any point from the Grammar Deck!")
                .font(CatFont.bodyMd)
                .foregroundColor(palette.ink2)
                .multilineTextAlignment(.center)
            Button {
                store.navigate(to: .grammarList)
            } label: {
                Text("Browse Grammar Deck")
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

    private func stageBg(_ gp: GrammarPointItem) -> Color {
        if gp.status == .mastered { return palette.success }
        if gp.srsStageNum >= 7 { return palette.secondary }
        return palette.primarySoft
    }

    private func stageFg(_ gp: GrammarPointItem) -> Color {
        if gp.status == .mastered { return palette.onSuccess }
        if gp.srsStageNum >= 7 { return palette.onSecondary }
        return palette.onPrimarySoft
    }

    private func handleCramSaved() {
        store.haptic(.medium)
        guard !savedItems.isEmpty else {
            store.showToast("Bookmark at least one grammar point to cram")
            return
        }
        store.flashcardSourceMode = .saved
        store.navigate(to: .flashcards)
    }
}
