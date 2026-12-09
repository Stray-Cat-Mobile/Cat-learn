// Port of src/views/FlashcardsView.tsx
// Evidence: apps/Cat-learn/src/views/FlashcardsView.tsx

import SwiftUI

public struct FlashcardsView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var idx: Int = 0
    @State private var flipped: Bool = false
    @State private var dragOffset: CGFloat = 0
    @State private var newSheetOpen: Bool = false

    @State private var pattern: String = ""
    @State private var pos: String = ""
    @State private var meaning: String = ""
    @State private var example: String = ""
    @State private var formError: String = ""

    private var meta: TrackMeta { store.currentTrackMeta }

    private var cards: [FlashcardItem] {
        let customForTrack = store.customFlashcards.filter { $0.track == store.activeTrack }
        switch store.flashcardSourceMode {
        case .custom:
            return customForTrack
        case .saved:
            return store.grammarPoints
                .filter { store.savedGrammarIds.contains($0.id) }
                .map { g in
                    FlashcardItem(
                        id: "saved-\(g.id)",
                        track: g.track,
                        lang: TracksData.trackMeta[g.track]?.langCode ?? "ja-JP",
                        stage: "\(g.level) · Saved",
                        pattern: g.title,
                        pos: g.pos,
                        meaning: g.nuance,
                        nuance: g.usage,
                        jp: g.examples.first ?? g.title,
                        en: g.meaningShort
                    )
                }
        case .deck:
            return customForTrack + (TracksData.flashcardsByTrack[store.activeTrack] ?? [])
        }
    }

    private var isEmpty: Bool { cards.isEmpty }
    private var isComplete: Bool { !isEmpty && idx >= cards.count }
    private var currentCard: FlashcardItem? {
        guard !isEmpty else { return nil }
        return cards[min(idx, cards.count - 1)]
    }

    private var progressFraction: Double {
        if isEmpty { return 0 }
        if isComplete { return 1.0 }
        return Double(idx + 1) / Double(max(1, cards.count))
    }

    private var intervals: [SRSRating: String] {
        SRSEngine.getIntervalLabels(stageNum: 4, multiplier: store.srsMultiplier)
    }

    public var body: some View {
        VStack(spacing: 0) {
            flashcardHeader

            VStack(spacing: 10) {
                TrackSwitcherView(store: store, palette: palette)
                sourceModeSegment
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)

            Spacer(minLength: 8)

            Group {
                if isEmpty {
                    emptyStateCard
                } else if isComplete {
                    completeCard
                } else if let card = currentCard {
                    swipeableCard(card)
                }
            }
            .padding(.horizontal, 16)

            Spacer(minLength: 8)

            bottomControls
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
        }
        .background(palette.background.ignoresSafeArea())
        .onChange(of: store.activeTrack) { _ in
            resetDeckPosition()
        }
        .onChange(of: store.flashcardSourceMode) { _ in
            resetDeckPosition()
        }
        .onChange(of: cards.count) { _ in
            resetDeckPosition()
        }
        .sheet(isPresented: $newSheetOpen) {
            newFlashcardSheet
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var flashcardHeader: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    store.goBack()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(palette.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(palette.surface))
                        .overlay(Circle().stroke(palette.line, lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Exit flashcard study")

                VStack(spacing: 5) {
                    HStack {
                        Text("\(meta.levelBadge) Flashcards")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                            .lineLimit(1)
                        Spacer()
                        Text(isEmpty ? "0 / 0" : isComplete ? "\(cards.count) / \(cards.count)" : "\(idx + 1) / \(cards.count)")
                            .font(CatFont.labelMd)
                            .monospacedDigit()
                            .foregroundColor(palette.ink)
                    }
                    ProgressBarView(
                        progress: progressFraction,
                        palette: palette,
                        trackColor: palette.surface2
                    )
                }

                HStack(spacing: 6) {
                    Button {
                        newSheetOpen = true
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .bold))
                            Text("New")
                                .font(CatFont.labelSm)
                        }
                        .foregroundColor(palette.onPrimary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        store.navigate(to: .srsSession)
                    } label: {
                        Image(systemName: "keyboard")
                            .font(.system(size: 15))
                            .foregroundColor(palette.ink)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(palette.surface))
                            .overlay(Circle().stroke(palette.line, lineWidth: 1))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Switch to typed SRS")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(palette.background.opacity(0.92))
            .background(.ultraThinMaterial)

            Rectangle()
                .fill(palette.line.opacity(0.6))
                .frame(height: 1)
        }
    }

    private var sourceModeSegment: some View {
        let customCount = store.customFlashcards.filter { $0.track == store.activeTrack }.count
        let options: [(FlashcardSourceMode, String)] = [
            (.deck, "Track Deck"),
            (.saved, "Saved (\(store.savedGrammarIds.count))"),
            (.custom, "Custom (\(customCount))"),
        ]

        return HStack(spacing: 4) {
            ForEach(options, id: \.0.id) { mode, label in
                let active = store.flashcardSourceMode == mode
                Button {
                    store.flashcardSourceMode = mode
                } label: {
                    Text(label)
                        .font(CatFont.labelSm)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .foregroundColor(active ? palette.ink : palette.ink2)
                        .background(
                            Capsule()
                                .fill(active ? palette.surface : Color.clear)
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(palette.surface2)
                .overlay(Capsule().stroke(palette.line, lineWidth: 1))
        )
    }

    private func swipeableCard(_ card: FlashcardItem) -> some View {
        VStack(spacing: 16) {
            HStack {
                Text(card.stage)
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.primarySoft))

                Spacer()

                HStack(spacing: 8) {
                    if card.isCustom == true {
                        Button {
                            store.deleteCustomFlashcard(card.id)
                            store.showToast("Deleted custom card")
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 15))
                                .foregroundColor(palette.danger)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }

                    Button {
                        let text = flipped ? card.jp : card.pattern
                        SpeechSynthesizerService.shared.speak(
                            text,
                            lang: card.lang,
                            preset: store.voicePreset
                        )
                        store.showToast("Playing \(card.lang) audio…")
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 15))
                            .foregroundColor(palette.onSurface2)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(palette.surface2))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }

            Button {
                store.haptic(.light)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    flipped.toggle()
                }
            } label: {
                VStack {
                    if !flipped {
                        VStack(spacing: 12) {
                            Text("GRAMMAR PATTERN")
                                .font(CatFont.labelSm)
                                .tracking(0.8)
                                .foregroundColor(palette.primary)
                            Text(card.pattern)
                                .font(CatFont.displayLgMobile)
                                .foregroundColor(palette.ink)
                                .multilineTextAlignment(.center)
                            Text(card.pos)
                                .font(CatFont.bodyMd)
                                .foregroundColor(palette.ink2)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 20)
                    } else {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("MEANING")
                                    .font(CatFont.labelSm)
                                    .tracking(0.8)
                                    .foregroundColor(palette.primary)
                                Text(card.meaning)
                                    .font(CatFont.headlineMd)
                                    .foregroundColor(palette.ink)
                                Text(card.nuance)
                                    .font(CatFont.bodySm)
                                    .foregroundColor(palette.ink2)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Example")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.ink)
                                Text(card.jp)
                                    .font(CatFont.bodyMd)
                                    .foregroundColor(palette.ink)
                                Text(card.en)
                                    .font(CatFont.bodySm)
                                    .foregroundColor(palette.ink2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 200)
            }
            .buttonStyle(.plain)

            HStack {
                Text("← Swipe Again")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 12))
                    Text(flipped ? "Tap front" : "Tap to flip")
                        .font(CatFont.labelSm)
                }
                .foregroundColor(palette.ink2)
                Spacer()
                Text("Swipe Good →")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)
            }
            .padding(.top, 8)
            .overlay(Rectangle().fill(palette.line).frame(height: 1), alignment: .top)
        }
        .catCard(palette: palette, padding: 20)
        .offset(x: dragOffset)
        .rotationEffect(.degrees(Double(dragOffset / 22.0)))
        .gesture(
            DragGesture(minimumDistance: 16)
                .onChanged { value in
                    dragOffset = value.translation.width
                }
                .onEnded { value in
                    if value.translation.width > 95 {
                        withAnimation(.spring()) { dragOffset = 0 }
                        handleRate(.good)
                    } else if value.translation.width < -95 {
                        withAnimation(.spring()) { dragOffset = 0 }
                        handleRate(.again)
                    } else {
                        withAnimation(.spring()) { dragOffset = 0 }
                    }
                }
        )
    }

    private var emptyStateCard: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.surface2)
                    .frame(width: 56, height: 56)
                Image(systemName: "rectangle.stack")
                    .font(.system(size: 24))
                    .foregroundColor(palette.ink2)
            }
            Text("No Cards Here Yet")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)
            Text(
                store.flashcardSourceMode == .custom
                    ? "Tap New above to create your own flashcard, or save words from Daily News and Kanji."
                    : "Bookmark grammar points to cram them here."
            )
            .font(CatFont.bodyMd)
            .foregroundColor(palette.ink2)
            .multilineTextAlignment(.center)

            Button {
                newSheetOpen = true
            } label: {
                Text("Create Flashcard")
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(palette.primary))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .catCard(palette: palette, padding: 24)
    }

    private var completeCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(palette.secondary)
                    .frame(width: 56, height: 56)
                Image(systemName: "sparkles")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(palette.onSecondary)
            }
            Text("Deck Complete!")
                .font(CatFont.headlineMd)
                .foregroundColor(palette.ink)
            Text("You reviewed all \(cards.count) \(meta.levelBadge) flashcards in this session.")
                .font(CatFont.bodyMd)
                .foregroundColor(palette.ink2)
                .multilineTextAlignment(.center)
            Button {
                resetDeckPosition()
            } label: {
                Text("Study Again")
                    .font(CatFont.labelLg)
                    .foregroundColor(palette.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(palette.primary))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .catCard(palette: palette, padding: 24)
    }

    private var bottomControls: some View {
        let disabled = isEmpty || isComplete
        return VStack(spacing: 10) {
            Button {
                store.haptic(.light)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    flipped.toggle()
                }
            } label: {
                Text(flipped ? "Show Front" : "Flip Card")
                    .font(CatFont.labelLg)
                    .foregroundColor(palette.onPrimarySoft)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(palette.primarySoft))
            }
            .disabled(disabled)
            .opacity(disabled ? 0.5 : 1.0)
            .buttonStyle(PressScaleButtonStyle())

            HStack(spacing: 8) {
                ratingButton(.again, labelColor: palette.danger, bgColor: palette.surface, borderColor: palette.line, disabled: disabled)
                ratingButton(.hard, labelColor: palette.ink, bgColor: palette.surface, borderColor: palette.line, disabled: disabled)
                ratingButton(.good, labelColor: palette.onPrimary, subColor: palette.onPrimary.opacity(0.9), bgColor: palette.primary, borderColor: palette.primary, disabled: disabled)
                ratingButton(.easy, labelColor: palette.success, bgColor: palette.surface, borderColor: palette.line, disabled: disabled)
            }
        }
    }

    private func ratingButton(
        _ rating: SRSRating,
        labelColor: Color,
        subColor: Color? = nil,
        bgColor: Color,
        borderColor: Color,
        disabled: Bool
    ) -> some View {
        Button {
            handleRate(rating)
        } label: {
            VStack(spacing: 2) {
                Text(rating.rawValue)
                    .font(CatFont.labelMd)
                    .foregroundColor(labelColor)
                Text(intervals[rating] ?? "2d")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(subColor ?? palette.ink2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(bgColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(borderColor, lineWidth: 1)
                    )
            )
        }
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1.0)
        .buttonStyle(PressScaleButtonStyle())
    }

    private var newFlashcardSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !formError.isEmpty {
                        Text(formError)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.danger)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(palette.danger.opacity(0.1))
                            )
                    }

                    formField("Pattern or Word *", text: $pattern, placeholder: "e.g. ～にちがいない")
                    formField("Grammar Rule / Reading", text: $pos, placeholder: "e.g. Plain Form + にちがいない")
                    formField("Meaning *", text: $meaning, placeholder: "e.g. Must be / No doubt that...")
                    formField("Example Sentence", text: $example, placeholder: "Optional example sentence")

                    Button {
                        handleCreateCard()
                    } label: {
                        Text("Save Flashcard")
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.onPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .padding(.top, 6)
                }
                .padding(16)
            }
            .background(palette.surface.ignoresSafeArea())
            .navigationTitle("New Flashcard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        newSheetOpen = false
                        formError = ""
                    }
                }
            }
        }
    }

    private func formField(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
            TextField(placeholder, text: text)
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
    }

    private func resetDeckPosition() {
        idx = 0
        flipped = false
        dragOffset = 0
    }

    private func handleRate(_ rating: SRSRating) {
        guard !isEmpty && !isComplete else { return }
        store.haptic(rating == .again ? .warning : .success)
        store.addXP(10)
        let nextIdx = idx + 1
        if nextIdx >= cards.count {
            store.addStudyHistory(
                track: store.activeTrack,
                title: "\(meta.levelBadge) Flashcard Deck",
                subtitle: "Reviewed \(cards.count) cards",
                xp: cards.count * 10,
                kind: .flashcard
            )
            store.showToast("Flashcard deck complete!")
        }
        idx = nextIdx
        flipped = false
    }

    private func handleCreateCard() {
        let p = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        let m = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty && !m.isEmpty else {
            formError = "Please enter both a pattern/word and its meaning."
            return
        }
        let cleanPos = pos.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanEx = example.trimmingCharacters(in: .whitespacesAndNewlines)

        store.addCustomFlashcard(
            track: store.activeTrack,
            lang: meta.langCode,
            stage: "\(meta.levelBadge) · Custom",
            pattern: p,
            pos: cleanPos.isEmpty ? "Custom Card" : cleanPos,
            meaning: m,
            nuance: "Created by you",
            jp: cleanEx.isEmpty ? p : cleanEx,
            en: m
        )
        pattern = ""
        pos = ""
        meaning = ""
        example = ""
        formError = ""
        newSheetOpen = false
        resetDeckPosition()
        store.showToast("Custom flashcard added!")
    }
}
