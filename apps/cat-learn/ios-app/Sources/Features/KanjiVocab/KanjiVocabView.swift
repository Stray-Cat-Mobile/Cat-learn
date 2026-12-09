// Port of src/views/KanjiVocabView.tsx
// Evidence: apps/Cat-learn/src/views/KanjiVocabView.tsx

import SwiftUI

private enum KVTab: String {
    case writing
    case vocab
}

public struct KanjiVocabView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var tab: KVTab = .writing
    @State private var charIdx: Int = 0
    @State private var showGuide: Bool = true
    @State private var strokes: [[CGPoint]] = []
    @State private var currentStroke: [CGPoint] = []
    @State private var vocabSearch: String = ""

    private var meta: TrackMeta { store.currentTrackMeta }

    private var trackData: TrackKanjiVocab {
        TracksData.kanjiVocabByTrack[store.activeTrack] ?? TracksData.kanjiVocabByTrack[.jlpt]!
    }

    private var selectedChar: CharPracticeItem {
        let idx = min(charIdx, max(0, trackData.chars.count - 1))
        return trackData.chars[idx]
    }

    private var charKey: String {
        "\(store.activeTrack.rawValue):\(selectedChar.ch)"
    }

    private var isPracticed: Bool {
        store.practicedChars.contains(charKey)
    }

    private var strokeCount: Int {
        strokes.count
    }

    private var filteredVocab: [VocabItem] {
        let q = vocabSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return trackData.vocab }
        return trackData.vocab.filter { v in
            v.word.lowercased().contains(q)
                || v.sub.lowercased().contains(q)
                || v.meaning.lowercased().contains(q)
        }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                TrackSwitcherView(store: store, palette: palette)
                modeTabs

                if tab == .writing {
                    writingSection
                } else {
                    vocabSection
                }
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            SubPageHeaderView(
                title: meta.kvTitle,
                subtitle: meta.kvSub,
                store: store,
                palette: palette
            ) {
                Text(meta.kvBadge)
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.primarySoft))
            }
        }
        .onChange(of: store.activeTrack) { _ in
            charIdx = 0
            vocabSearch = ""
            clearCanvas()
        }
        .onChange(of: charIdx) { _ in
            clearCanvas()
        }
    }

    private var modeTabs: some View {
        HStack(spacing: 4) {
            modeTabButton(title: meta.kvTabLabel, target: .writing)
            modeTabButton(title: "Vocabulary", target: .vocab)
        }
        .padding(4)
        .background(
            Capsule()
                .fill(palette.surface2)
                .overlay(Capsule().stroke(palette.line, lineWidth: 1))
        )
    }

    private func modeTabButton(title: String, target: KVTab) -> some View {
        let active = tab == target
        return Button {
            tab = target
        } label: {
            Text(title)
                .font(CatFont.labelMd)
                .foregroundColor(active ? palette.onPrimary : palette.ink2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Capsule().fill(active ? palette.primary : Color.clear))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var writingSection: some View {
        VStack(spacing: 14) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(Array(trackData.chars.enumerated()), id: \.element.id) { idx, item in
                    let active = idx == charIdx
                    let done = store.practicedChars.contains("\(store.activeTrack.rawValue):\(item.ch)")
                    Button {
                        store.haptic(.light)
                        charIdx = idx
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Text(item.ch)
                                .font(CatFont.headlineMd)
                                .foregroundColor(active ? palette.onPrimarySoft : palette.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(active ? palette.primarySoft : palette.surface)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .stroke(active ? palette.primary : palette.line, lineWidth: 1)
                                        )
                                )

                            if done {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(palette.onSuccess)
                                    .frame(width: 16, height: 16)
                                    .background(Circle().fill(palette.success))
                                    .offset(x: -5, y: 5)
                            }
                        }
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }

            VStack(spacing: 16) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(selectedChar.meaning)
                                .font(CatFont.headlineMd)
                                .foregroundColor(palette.ink)
                            if isPracticed {
                                Text("Practiced")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onSuccess)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(palette.success))
                            }
                        }
                        Text("\(selectedChar.readings) · \(strokeCount) strokes drawn")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                    }

                    Spacer()

                    HStack(spacing: 6) {
                        Button {
                            store.haptic(.light)
                            showGuide.toggle()
                        } label: {
                            Image(systemName: showGuide ? "eye" : "eye.slash")
                                .font(.system(size: 16))
                                .foregroundColor(showGuide ? palette.primary : palette.ink2)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(showGuide ? palette.primarySoft : palette.surface2))
                                .overlay(Circle().stroke(showGuide ? palette.primary : palette.line, lineWidth: 1))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityLabel(showGuide ? "Hide ghost guide" : "Show ghost guide")

                        Button {
                            SpeechSynthesizerService.shared.speak(
                                selectedChar.speak,
                                lang: meta.langCode,
                                preset: store.voicePreset
                            )
                            store.showToast("Playing: \(selectedChar.speak)")
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: 16))
                                .foregroundColor(palette.onSurface2)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityLabel("Play character reading")
                    }
                }

                // 260x260 Drawing Pad with Dashed Crosshairs & Ghost Guide
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(palette.surface2)
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(palette.line, lineWidth: 1)
                        )

                    if showGuide {
                        Text(selectedChar.ch)
                            .font(.system(size: selectedChar.ch.count > 1 ? 82 : 148, weight: .bold))
                            .foregroundColor(palette.ink2.opacity(0.2))
                            .allowsHitTesting(false)
                    }

                    Canvas { context, size in
                        let dashStyle = StrokeStyle(lineWidth: 1, dash: [5, 5])
                        var hLine = Path()
                        hLine.move(to: CGPoint(x: 0, y: size.height / 2))
                        hLine.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                        context.stroke(hLine, with: .color(palette.line), style: dashStyle)

                        var vLine = Path()
                        vLine.move(to: CGPoint(x: size.width / 2, y: 0))
                        vLine.addLine(to: CGPoint(x: size.width / 2, y: size.height))
                        context.stroke(vLine, with: .color(palette.line), style: dashStyle)

                        let strokeStyle = StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                        for stroke in strokes where !stroke.isEmpty {
                            var p = Path()
                            p.move(to: stroke[0])
                            for pt in stroke.dropFirst() {
                                p.addLine(to: pt)
                            }
                            context.stroke(p, with: .color(palette.ink), style: strokeStyle)
                        }

                        if !currentStroke.isEmpty {
                            var live = Path()
                            live.move(to: currentStroke[0])
                            for pt in currentStroke.dropFirst() {
                                live.addLine(to: pt)
                            }
                            context.stroke(live, with: .color(palette.ink), style: strokeStyle)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let clamped = CGPoint(
                                    x: min(260, max(0, value.location.x)),
                                    y: min(260, max(0, value.location.y))
                                )
                                currentStroke.append(clamped)
                            }
                            .onEnded { _ in
                                if !currentStroke.isEmpty {
                                    strokes.append(currentStroke)
                                    currentStroke = []
                                }
                            }
                    )
                }
                .frame(width: 260, height: 260)

                HStack(spacing: 6) {
                    Button {
                        guard !strokes.isEmpty else { return }
                        store.haptic(.light)
                        strokes.removeLast()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward").font(.system(size: 13))
                            Text("Undo").font(CatFont.labelSm)
                        }
                        .foregroundColor(palette.onSurface2)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(palette.surface2))
                    }
                    .disabled(strokes.isEmpty)
                    .opacity(strokes.isEmpty ? 0.45 : 1.0)
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        clearCanvas()
                    } label: {
                        Text("Clear")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.onSurface2)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(palette.surface2))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Spacer()

                    Button {
                        handleMarkPracticed()
                    } label: {
                        Text(isPracticed ? "Practiced ✓" : "Mark Practiced")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.onSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(palette.secondary))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        saveCard(
                            pattern: selectedChar.ch,
                            pos: selectedChar.readings,
                            meaning: selectedChar.meaning
                        )
                    } label: {
                        Text("+ Card")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.onPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
            .catCard(palette: palette)
        }
    }

    private var vocabSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16))
                    .foregroundColor(palette.ink2)
                TextField("Filter vocabulary...", text: $vocabSearch)
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink)
                if !vocabSearch.isEmpty {
                    Button {
                        vocabSearch = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(palette.ink2)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(palette.surface)
                    .overlay(Capsule().stroke(palette.line, lineWidth: 1))
            )

            VStack(spacing: 8) {
                ForEach(filteredVocab) { v in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(v.word).font(CatFont.titleLg).foregroundColor(palette.ink)
                            Text(v.sub).font(CatFont.bodySm).foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Button {
                            SpeechSynthesizerService.shared.speak(
                                v.speak,
                                lang: meta.langCode,
                                preset: store.voicePreset
                            )
                            store.showToast("Playing: \(v.speak)")
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: 15))
                                .foregroundColor(palette.onSurface2)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())

                        Button {
                            saveCard(pattern: v.raw, pos: v.reading, meaning: v.meaning)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(palette.onPrimarySoft)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(palette.primarySoft))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                    .catCard(palette: palette)
                }
            }
        }
    }

    private func clearCanvas() {
        strokes = []
        currentStroke = []
    }

    private func saveCard(pattern: String, pos: String, meaning: String) {
        store.addCustomFlashcard(
            track: store.activeTrack,
            lang: meta.langCode,
            stage: "\(meta.kvBadge) · Writing & Vocab",
            pattern: pattern,
            pos: pos,
            meaning: meaning,
            nuance: "Added from \(meta.kvTitle)",
            jp: pattern,
            en: meaning
        )
        store.showToast("Added \"\(pattern)\" to Flashcards")
    }

    private func handleMarkPracticed() {
        let already = isPracticed
        store.markCharPracticed(charKey)
        if !already {
            store.addXP(15)
            store.addStudyHistory(
                track: store.activeTrack,
                title: "\(selectedChar.ch) · \(selectedChar.meaning)",
                subtitle: "Writing practice (\(max(1, strokeCount)) strokes)",
                xp: 15,
                kind: .writing
            )
        }
        store.showToast("Practiced \"\(selectedChar.ch)\" · +15 XP")
    }
}
