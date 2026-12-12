// Port of src/views/DailyNewsView.tsx
// Evidence: apps/Cat-learn/src/views/DailyNewsView.tsx

import SwiftUI

private struct DisplayToken: Identifiable {
    let id: String
    let text: String
    let ruby: String?
    let dictWord: NewsDictWord?
    let grammarId: String?
}

public struct DailyNewsView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var selectedArticleId: String = ""
    @State private var showTranslation: Bool = false
    @State private var dictWord: NewsDictWord? = nil

    private var meta: TrackMeta { store.currentTrackMeta }

    private var articles: [NewsArticle] {
        let customForTrack = store.customNews.filter {
            $0.track == store.activeTrack
                && store.isLevelUnlocked(track: store.activeTrack, itemLevel: $0.level)
        }
        let baseAll = store.curriculumNews(for: store.activeTrack)
        let baseUnlocked = baseAll.filter {
            store.isLevelUnlocked(track: store.activeTrack, itemLevel: $0.level)
        }
        let combined = customForTrack + (baseUnlocked.isEmpty ? baseAll : baseUnlocked)
        return combined.isEmpty ? baseAll : combined
    }

    private var activeArticle: NewsArticle {
        articles.first(where: { $0.id == selectedArticleId }) ?? articles[0]
    }

    private var earlierArticles: [NewsArticle] {
        articles.filter { $0.id != activeArticle.id }
    }

    private var matchedGrammar: [GrammarPointItem] {
        store.grammarPoints.filter {
            activeArticle.grammarIds.contains($0.id) && store.isGrammarUnlocked($0)
        }
    }

    private var isArticleRead: Bool {
        store.readNewsIds.contains(activeArticle.id)
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                TrackSwitcherView(store: store, palette: palette)

                featuredArticleCard
                if !matchedGrammar.isEmpty {
                    grammarInArticleSection
                }
                earlierArticlesSection
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            SubPageHeaderView(
                title: "Daily News",
                subtitle: "\(store.currentTrackLevel) Graded Reading · \(activeArticle.date)",
                store: store,
                palette: palette
            ) {
                Button {
                    store.setFuriganaOn(!store.furiganaOn)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "character.book.closed")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Furigana: \(store.furiganaOn ? "On" : "Off")")
                            .font(CatFont.labelSm)
                            .lineLimit(1)
                    }
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.primarySoft))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .onAppear {
            if selectedArticleId.isEmpty || !articles.contains(where: { $0.id == selectedArticleId }) {
                selectedArticleId = articles.first?.id ?? ""
            }
        }
        .onChange(of: store.activeTrack) { _ in
            SpeechSynthesizerService.shared.stop()
            selectedArticleId = articles.first?.id ?? ""
            showTranslation = false
            dictWord = nil
        }
        .onChange(of: store.currentLevelByTrack) { _ in
            SpeechSynthesizerService.shared.stop()
            if !articles.contains(where: { $0.id == selectedArticleId }) {
                selectedArticleId = articles.first?.id ?? ""
                showTranslation = false
                dictWord = nil
            }
        }
        .onChange(of: store.customNews) { _ in
            if !articles.contains(where: { $0.id == selectedArticleId }) {
                selectedArticleId = articles.first?.id ?? ""
                showTranslation = false
                dictWord = nil
            }
        }
        .onDisappear {
            SpeechSynthesizerService.shared.stop()
        }
        .sheet(item: Binding(
            get: { dictWord.map { DictSheetWrapper(word: $0) } },
            set: { wrapper in dictWord = wrapper?.word }
        )) { wrapper in
            dictionarySheet(wrapper.word)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    private var featuredArticleCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            AsyncImage(url: TracksData.heroNewsImageURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                default:
                    heroFallbackBanner
                }
            }
            .frame(height: 176)
            .frame(maxWidth: .infinity)
            .clipped()

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Text("\(activeArticle.badge) · \(activeArticle.readTime)")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.onSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.secondary))
                        .lineLimit(1)

                    if isArticleRead {
                        Text("Read ✓")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.onSuccess)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(palette.success))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Menu {
                        ForEach(VoicePreset.allCases) { preset in
                            Button {
                                store.setVoicePreset(preset)
                            } label: {
                                if store.voicePreset == preset {
                                    Label(preset.displayName, systemImage: "checkmark")
                                } else {
                                    Text(preset.displayName)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(store.voicePreset.displayName)
                                .font(CatFont.labelSm)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(palette.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.surface2))
                        .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                    }

                    Button {
                        SpeechSynthesizerService.shared.speak(
                            activeArticle.speech,
                            lang: activeArticle.lang,
                            preset: store.voicePreset
                        )
                        store.showToast("Reading article (\(activeArticle.lang))…")
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "speaker.wave.2.fill").font(.system(size: 13))
                            Text("Listen").font(CatFont.labelSm)
                        }
                        .foregroundColor(palette.onSurface2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.surface2))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    if activeArticle.isCustom == true {
                        Button {
                            handleDeleteCustomArticle(activeArticle.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(palette.danger)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityLabel("Delete custom article")
                    }
                }

                segmentFlow(activeArticle.titleSegments, isHeadline: true)

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(activeArticle.paragraphs.enumerated()), id: \.offset) { _, para in
                        segmentFlow(para, isHeadline: false)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        showTranslation.toggle()
                    } label: {
                        HStack {
                            Text(
                                showTranslation
                                    ? "Hide \(store.translationLang.rawValue) Translation"
                                    : "Show \(store.translationLang.rawValue) Translation"
                            )
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.ink2)
                            Spacer()
                            Image(systemName: showTranslation ? "chevron.up" : "chevron.down")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(palette.ink2)
                        }
                    }
                    .buttonStyle(.plain)

                    if showTranslation {
                        Text(activeArticle.translation)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
                    }

                    Button {
                        handleMarkRead()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: isArticleRead ? "checkmark.circle.fill" : "checkmark.circle")
                                .font(.system(size: 16))
                            Text(isArticleRead ? "Completed (+15 XP)" : "Mark Article Read (+15 XP)")
                                .font(CatFont.labelMd)
                        }
                        .foregroundColor(isArticleRead ? palette.onSuccess : palette.onPrimarySoft)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(isArticleRead ? palette.success : palette.primarySoft))
                    }
                    .disabled(isArticleRead)
                    .buttonStyle(PressScaleButtonStyle())
                }
                .padding(.top, 8)
                .overlay(Rectangle().fill(palette.line).frame(height: 1), alignment: .top)
            }
            .padding(16)
        }
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 6, x: 0, y: 2)
    }

    private var heroFallbackBanner: some View {
        ZStack {
            LinearGradient(
                colors: [palette.primarySoft, palette.surface2, palette.primary.opacity(0.2)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            HStack(spacing: 8) {
                Image(systemName: "newspaper.fill")
                    .font(.system(size: 28))
                    .foregroundColor(palette.primary)
                Text("Daily Graded Reader")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
            }
        }
    }

    private func segmentFlow(_ segments: [NewsSegment], isHeadline: Bool) -> some View {
        let tokens = tokenizeSegments(segments)
        return FlowLayout(spacing: 1, lineSpacing: isHeadline ? 6 : 8) {
            ForEach(tokens) { tok in
                segmentTokenView(tok, isHeadline: isHeadline)
            }
        }
    }

    @ViewBuilder
    private func segmentTokenView(_ tok: DisplayToken, isHeadline: Bool) -> some View {
        let baseFont = isHeadline ? CatFont.headlineMd : CatFont.bodyMd
        let content = VStack(spacing: 1) {
            if let ruby = tok.ruby {
                Text(ruby)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(palette.ink2)
                    .opacity(store.furiganaOn ? 1.0 : 0.0)
            } else if hasAnyRuby(in: isHeadline ? activeArticle.titleSegments : []) && isHeadline {
                Text(" ")
                    .font(.system(size: 10))
                    .opacity(0)
            }
            Text(tok.text)
                .font(baseFont)
                .fontWeight(tok.dictWord != nil ? .semibold : (isHeadline ? .bold : .regular))
                .underline(tok.dictWord != nil, color: palette.primary)
                .foregroundColor(
                    tok.dictWord != nil
                        ? (tok.grammarId != nil ? palette.onPrimarySoft : palette.onSurface2)
                        : palette.ink
                )
        }
        .padding(.horizontal, tok.dictWord != nil ? 4 : 0)
        .padding(.vertical, tok.dictWord != nil ? 1 : 0)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(
                    tok.dictWord != nil
                        ? (tok.grammarId != nil ? palette.primarySoft : palette.surface2)
                        : Color.clear
                )
        )

        if let word = tok.dictWord {
            Button {
                dictWord = word
            } label: {
                content
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }

    private func hasAnyRuby(in segments: [NewsSegment]) -> Bool {
        segments.contains { $0.ruby != nil }
    }

    private func tokenizeSegments(_ segments: [NewsSegment]) -> [DisplayToken] {
        var out: [DisplayToken] = []
        var counter = 0
        for seg in segments {
            if seg.dictWord != nil || seg.ruby != nil {
                out.append(
                    DisplayToken(
                        id: "tok-\(counter)",
                        text: seg.text,
                        ruby: seg.ruby,
                        dictWord: seg.dictWord,
                        grammarId: seg.grammarId
                    )
                )
                counter += 1
            } else if seg.text.contains(" ") {
                let words = seg.text.split(separator: " ", omittingEmptySubsequences: false)
                for (i, w) in words.enumerated() {
                    let piece = i < words.count - 1 ? "\(w) " : String(w)
                    if !piece.isEmpty {
                        out.append(
                            DisplayToken(id: "tok-\(counter)", text: piece, ruby: nil, dictWord: nil, grammarId: nil)
                        )
                        counter += 1
                    }
                }
            } else {
                // Split CJK/plain runs into small wrap-friendly chunks when longer than 4 chars
                if seg.text.count > 4 {
                    var start = seg.text.startIndex
                    while start < seg.text.endIndex {
                        let end = seg.text.index(start, offsetBy: 3, limitedBy: seg.text.endIndex) ?? seg.text.endIndex
                        out.append(
                            DisplayToken(
                                id: "tok-\(counter)",
                                text: String(seg.text[start..<end]),
                                ruby: nil,
                                dictWord: nil,
                                grammarId: nil
                            )
                        )
                        counter += 1
                        start = end
                    }
                } else {
                    out.append(
                        DisplayToken(id: "tok-\(counter)", text: seg.text, ruby: nil, dictWord: nil, grammarId: nil)
                    )
                    counter += 1
                }
            }
        }
        return out
    }

    private var grammarInArticleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(meta.levelBadge) Grammar in Article")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Text("\(matchedGrammar.count)")
                    .font(CatFont.labelMd)
                    .monospacedDigit()
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(palette.primarySoft))
            }

            ForEach(matchedGrammar) { gp in
                Button {
                    store.navigate(to: .grammarPoint, grammarId: gp.id)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(gp.title).font(CatFont.titleMd).foregroundColor(palette.ink)
                            Text(gp.nuance).font(CatFont.bodySm).foregroundColor(palette.ink2).lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundColor(palette.ink2)
                    }
                    .catCard(palette: palette)
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    private var earlierArticlesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Earlier & Saved Articles")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

            VStack(spacing: 0) {
                if earlierArticles.isEmpty {
                    Text("Generate more graded articles for \(meta.shortName) in the AI Tutor & Generator.")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                } else {
                    ForEach(Array(earlierArticles.enumerated()), id: \.element.id) { idx, art in
                        if idx > 0 {
                            Rectangle().fill(palette.line).frame(height: 1)
                        }
                        HStack(spacing: 10) {
                            Button {
                                SpeechSynthesizerService.shared.stop()
                                selectedArticleId = art.id
                                showTranslation = false
                                dictWord = nil
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(art.titleSegments.map(\.text).joined())
                                            .font(CatFont.titleMd)
                                            .foregroundColor(palette.ink)
                                            .lineLimit(1)
                                        HStack(spacing: 6) {
                                            Text("\(art.badge) · \(art.readTime)")
                                                .font(CatFont.bodySm)
                                                .foregroundColor(palette.ink2)
                                            if store.readNewsIds.contains(art.id) {
                                                Text("Read ✓")
                                                    .font(CatFont.labelSm)
                                                    .foregroundColor(palette.success)
                                            }
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: art.isCustom == true ? "sparkles" : "chevron.right")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(palette.ink2)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if art.isCustom == true {
                                Button {
                                    handleDeleteCustomArticle(art.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(palette.danger)
                                        .frame(width: 34, height: 34)
                                        .background(Circle().fill(palette.surface2))
                                }
                                .buttonStyle(PressScaleButtonStyle())
                                .accessibilityLabel("Delete custom article")
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
        }
    }

    private func dictionarySheet(_ word: NewsDictWord) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text(word.reading)
                    .font(CatFont.bodySm)
                    .foregroundColor(palette.ink2)

                Text(word.meaning)
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))

                HStack(spacing: 10) {
                    Button {
                        store.haptic(.selection)
                        SpeechSynthesizerService.shared.speak(
                            word.word,
                            lang: activeArticle.lang,
                            preset: store.voicePreset
                        )
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "speaker.wave.2.fill").font(.system(size: 15))
                            Text("Listen").font(CatFont.labelMd)
                        }
                        .foregroundColor(palette.onSurface2)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        store.haptic(.success)
                        store.addCustomFlashcard(
                            track: store.activeTrack,
                            lang: activeArticle.lang,
                            stage: "\(store.activeTrack.rawValue.uppercased()) · News Lookup",
                            pattern: word.word,
                            pos: word.reading,
                            meaning: word.meaning,
                            nuance: "Saved from Daily News",
                            jp: word.word,
                            en: word.meaning
                        )
                        store.showToast("Saved \"\(word.word)\" to Flashcards")
                        dictWord = nil
                    } label: {
                        Text("Save to Flashcards")
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }

                Spacer()
            }
            .padding(16)
            .background(palette.surface.ignoresSafeArea())
            .navigationTitle(word.word)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        dictWord = nil
                    }
                }
            }
        }
    }

    private func handleMarkRead() {
        guard !isArticleRead else { return }
        store.haptic(.success)
        let titleText = activeArticle.titleSegments.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
        let res = store.markNewsRead(
            activeArticle.id,
            track: store.activeTrack,
            title: titleText.isEmpty ? "Daily News · \(meta.shortName)" : titleText,
            subtitle: "\(activeArticle.badge) · \(activeArticle.readTime)"
        )
        if res.alreadyRead {
            store.showToast("Article already completed")
        } else {
            store.showToast("Article completed! +\(res.xpDelta) XP")
        }
    }

    private func handleDeleteCustomArticle(_ id: String) {
        store.deleteCustomNews(id)
        if selectedArticleId == id {
            selectedArticleId = articles.first(where: { $0.id != id })?.id ?? ""
            showTranslation = false
            dictWord = nil
        }
        store.showToast("Custom article deleted")
    }
}

private struct DictSheetWrapper: Identifiable {
    let word: NewsDictWord
    var id: String { "\(word.word)-\(word.reading)" }
}
