// Port of src/views/AiTutorView.tsx
// Evidence: apps/Cat-learn/src/views/AiTutorView.tsx, apps/Cat-learn/server.ts

import SwiftUI

private enum AITab: String {
    case ask
    case gen
}

private struct GenPreviewData {
    let badge: String
    let targetRoute: RouteId
    let body: String
}

public struct AITutorView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var tab: AITab = .ask
    @State private var chatInput: String = ""
    @State private var chatLoading: Bool = false

    @State private var genType: AIGenType = .flashcards
    @State private var genLevel: String = ""
    @State private var genTopic: String = "Daily Life & Work"
    @State private var genLoading: Bool = false
    @State private var genPreview: GenPreviewData? = nil

    @State private var configSheetOpen: Bool = false
    @State private var showGeminiKey: Bool = false

    private var meta: TrackMeta { store.currentTrackMeta }

    private var aiConfig: AIConfig {
        AIConfig(
            geminiAPIKey: store.geminiAPIKey,
            geminiModel: store.geminiModel,
            customServerURL: store.aiServerURL
        )
    }

    public var body: some View {
        VStack(spacing: 0) {
            SubPageHeaderView(
                title: "AI Tutor & Gen",
                subtitle: "Powered by Gemini · \(meta.aiTrackName)",
                store: store,
                palette: palette
            ) {
                HStack(spacing: 6) {
                    Text(meta.levelBadge)
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.onPrimarySoft)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.primarySoft))

                    Button {
                        configSheetOpen = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.ink)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(palette.surface))
                            .overlay(Circle().stroke(palette.line, lineWidth: 1))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("AI API settings")
                }
            }

            VStack(spacing: 12) {
                TrackSwitcherView(store: store, palette: palette)
                modeTabs
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            if tab == .ask {
                askAISection
            } else {
                generateLessonSection
            }
        }
        .background(palette.background.ignoresSafeArea())
        .onAppear {
            if genLevel.isEmpty {
                genLevel = meta.aiDefaultLevel
            }
        }
        .onChange(of: store.activeTrack) { _ in
            genLevel = meta.aiDefaultLevel
        }
        .sheet(isPresented: $configSheetOpen) {
            aiSettingsSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    private var modeTabs: some View {
        HStack(spacing: 4) {
            tabButton(title: "Ask AI", target: .ask)
            tabButton(title: "Generate Lesson", target: .gen)
        }
        .padding(4)
        .background(
            Capsule()
                .fill(palette.surface2)
                .overlay(Capsule().stroke(palette.line, lineWidth: 1))
        )
    }

    private func tabButton(title: String, target: AITab) -> some View {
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

    private var askAISection: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(meta.aiPromptChips, id: \.self) { chip in
                        Button {
                            Task { await sendChat(chip) }
                        } label: {
                            Text(chip)
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(palette.surface))
                                .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
                .padding(.horizontal, 16)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(store.chatMessages) { msg in
                            HStack {
                                if msg.isUser { Spacer(minLength: 32) }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(msg.sender)
                                        .font(CatFont.labelSm)
                                        .foregroundColor(msg.isUser ? palette.onPrimarySoft : palette.primary)
                                    Text(msg.text)
                                        .font(CatFont.bodyMd)
                                        .foregroundColor(palette.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(msg.isUser ? palette.primarySoft : palette.surface2)
                                )
                                if !msg.isUser { Spacer(minLength: 20) }
                            }
                            .id(msg.id)
                        }

                        if chatLoading {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Bunpro AI")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.primary)
                                Text("Thinking…")
                                    .font(CatFont.bodyMd)
                                    .foregroundColor(palette.ink2)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
                            .id("thinking")
                        }
                    }
                    .padding(14)
                }
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
                .padding(.horizontal, 16)
                .onChange(of: store.chatMessages.count) { _ in
                    if let last = store.chatMessages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Ask about any grammar point...", text: $chatInput)
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(palette.surface)
                            .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                    )
                    .onSubmit {
                        let draft = chatInput
                        Task { await sendChat(draft) }
                    }

                Button {
                    let draft = chatInput
                    Task { await sendChat(draft) }
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 16))
                        .foregroundColor(palette.onPrimary)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(palette.primary))
                }
                .disabled(chatLoading || chatInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(chatLoading || chatInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1.0)
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Send message")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    private var generateLessonSection: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("What do you want to generate?")
                        .font(CatFont.labelMd)
                        .foregroundColor(palette.ink)

                    HStack(spacing: 8) {
                        ForEach(AIGenType.allCases) { item in
                            let active = genType == item
                            Button {
                                genType = item
                            } label: {
                                Text(item.label)
                                    .font(CatFont.labelSm)
                                    .foregroundColor(active ? palette.onPrimarySoft : palette.ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(active ? palette.primarySoft : palette.surface2)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(active ? palette.primary : palette.line, lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Level")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)

                        Menu {
                            ForEach(meta.aiLevels, id: \.self) { lv in
                                Button(lv) {
                                    genLevel = lv
                                }
                            }
                        } label: {
                            HStack {
                                Text(genLevel.isEmpty ? meta.aiDefaultLevel : genLevel)
                                    .font(CatFont.bodySm)
                                    .foregroundColor(palette.ink)
                                Spacer()
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(palette.ink2)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(palette.surface2)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(palette.line, lineWidth: 1)
                                    )
                            )
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Topic")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        TextField("Daily Life & Work", text: $genTopic)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(palette.surface2)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(palette.line, lineWidth: 1)
                                    )
                            )
                    }

                    Button {
                        Task { await handleGenerate() }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles").font(.system(size: 16))
                            Text(genLoading ? "Generating lesson…" : "Generate with Gemini")
                                .font(CatFont.labelLg)
                        }
                        .foregroundColor(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.primary))
                    }
                    .disabled(genLoading)
                    .opacity(genLoading ? 0.6 : 1.0)
                    .buttonStyle(PressScaleButtonStyle())
                }
                .catCard(palette: palette)

                if let preview = genPreview {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(preview.badge)
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(palette.secondary))
                            Spacer()
                            if preview.targetRoute != .aiStudio {
                                Button {
                                    store.navigate(to: preview.targetRoute)
                                } label: {
                                    Text("Open in Study Mode")
                                        .font(CatFont.labelSm)
                                        .underline()
                                        .foregroundColor(palette.primary)
                                }
                            }
                        }

                        Text(preview.body)
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .catCard(palette: palette)
                }
            }
            .padding(16)
        }
    }

    private var aiSettingsSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Optional: enter a Gemini API key or your Cat-learn Express backend URL. Without a key, Cat Learn automatically uses its built-in offline study guide & generator.")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Gemini API Key (Optional)")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        HStack(spacing: 8) {
                            Group {
                                if showGeminiKey {
                                    TextField("AIza...", text: $store.geminiAPIKey)
                                } else {
                                    SecureField("AIza...", text: $store.geminiAPIKey)
                                }
                            }
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(palette.surface2)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(palette.line, lineWidth: 1)
                                    )
                            )

                            Button {
                                showGeminiKey.toggle()
                            } label: {
                                Image(systemName: showGeminiKey ? "eye.slash" : "eye")
                                    .font(.system(size: 15))
                                    .foregroundColor(palette.ink2)
                                    .frame(width: 38, height: 38)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(palette.surface2)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(palette.line, lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .accessibilityLabel(showGeminiKey ? "Hide Gemini API Key" : "Show Gemini API Key")
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Gemini Model")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        HStack(spacing: 6) {
                            ForEach(["gemini-2.5-flash", "gemini-2.5-pro", "gemini-2.0-flash"], id: \.self) { m in
                                let active = store.geminiModel == m
                                Button {
                                    store.geminiModel = m
                                } label: {
                                    Text(m.replacingOccurrences(of: "gemini-", with: ""))
                                        .font(CatFont.labelSm)
                                        .foregroundColor(active ? palette.onPrimary : palette.ink)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(
                                            Capsule().fill(active ? palette.primary : palette.surface2)
                                        )
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                        }
                        TextField("gemini-2.5-flash", text: $store.geminiModel)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(palette.surface2)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(palette.line, lineWidth: 1)
                                    )
                            )
                    }

                    settingsInput("Custom Server URL (Optional)", text: $store.aiServerURL, placeholder: "http://localhost:3000")
                }
                .padding(16)
            }
            .background(palette.surface.ignoresSafeArea())
            .navigationTitle("AI Tutor Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        configSheetOpen = false
                    }
                }
            }
        }
    }

    private func settingsInput(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
            TextField(placeholder, text: text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .font(CatFont.bodyMd)
                .foregroundColor(palette.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(palette.surface2)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(palette.line, lineWidth: 1)
                        )
                )
        }
    }

    @MainActor
    private func sendChat(_ raw: String) async {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !chatLoading else { return }

        store.haptic(.light)
        let firstWord = store.learnerName.split(separator: " ").first.map(String.init) ?? "You"
        let userMsg = ChatMessage(
            id: "u-\(Int(Date().timeIntervalSince1970 * 1000))",
            sender: firstWord,
            text: text,
            isUser: true
        )
        store.chatMessages.append(userMsg)
        chatInput = ""
        chatLoading = true

        let res = await AITutorService.sendChat(
            track: store.activeTrack,
            message: text,
            history: store.chatMessages,
            translationLang: store.translationLang,
            config: aiConfig
        )

        store.chatMessages.append(
            ChatMessage(
                id: "ai-\(Int(Date().timeIntervalSince1970 * 1000))",
                sender: "Bunpro AI",
                text: res.reply,
                isUser: false
            )
        )
        store.addXP(10)
        chatLoading = false
    }

    @MainActor
    private func handleGenerate() async {
        guard !genLoading else { return }
        let level = genLevel.isEmpty ? meta.aiDefaultLevel : genLevel
        let topic = genTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Daily Life & Work" : genTopic
        genLoading = true
        genPreview = nil

        let res = await AITutorService.generateLesson(
            track: store.activeTrack,
            type: genType,
            level: level,
            topic: topic,
            translationLang: store.translationLang,
            config: aiConfig
        )

        switch res.payload {
        case .flashcards(let cards):
            for c in cards.reversed() {
                store.addCustomFlashcard(
                    track: store.activeTrack,
                    lang: meta.langCode,
                    stage: "\(level) · AI Generated",
                    pattern: c.pattern,
                    pos: c.pos,
                    meaning: c.meaning,
                    nuance: c.nuance,
                    jp: c.example,
                    en: c.exampleTranslation
                )
            }
            let bodyText = cards.enumerated().map { idx, c in
                "\(idx + 1). \(c.pattern) — \(c.meaning)\n   \(c.example)\n   (\(c.exampleTranslation))"
            }.joined(separator: "\n\n")

            genPreview = GenPreviewData(
                badge: "\(level) · \(cards.count) Flashcards Saved",
                targetRoute: .flashcards,
                body: bodyText.isEmpty ? "Flashcards generated and added to your deck." : bodyText
            )
            store.addXP(25)
            store.showToast("Added \(cards.count) AI flashcards!")

        case .quiz(let questions):
            if !questions.isEmpty {
                store.addCustomQuiz(track: store.activeTrack, questions: questions)
            }
            let bodyText = questions.enumerated().map { idx, q in
                let opts = q.options.enumerated().map { i, opt in
                    let prefix = UnicodeScalar(65 + i).map(String.init) ?? "A"
                    return "\(prefix)) \(opt)"
                }.joined(separator: "   ")
                let ans = q.options.indices.contains(q.answer) ? q.options[q.answer] : ""
                return "Q\(idx + 1): \(q.prompt)\n\(opts)\nAnswer: \(ans)"
            }.joined(separator: "\n\n")

            genPreview = GenPreviewData(
                badge: "\(level) · \(questions.count) Quiz Questions Saved",
                targetRoute: .tests,
                body: bodyText.isEmpty ? "Mini test generated and ready in Daily & Mini Tests." : bodyText
            )
            store.addXP(25)
            store.showToast("Saved \(questions.count) AI quiz questions!")

        case .news(let article):
            let title = article.title.isEmpty ? "\(topic) (\(level))" : article.title
            let builtParagraphs = article.paragraphs.map { p in
                AITutorService.buildSegmentsWithHighlights(text: p, highlights: article.highlights)
            }
            store.addCustomNews(
                NewsArticle(
                    id: "custom-news-\(Int(Date().timeIntervalSince1970 * 1000))",
                    track: store.activeTrack,
                    lang: meta.langCode,
                    badge: "AI Read · \(level)",
                    date: "Just now",
                    readTime: "2 min",
                    titleSegments: [NewsSegment(text: title)],
                    paragraphs: builtParagraphs,
                    translation: article.translation,
                    speech: "\(title)。\(article.paragraphs.joined(separator: " "))",
                    grammarIds: [],
                    isCustom: true
                )
            )
            genPreview = GenPreviewData(
                badge: "\(level) · Daily News Saved",
                targetRoute: .dailyNews,
                body: "\(title)\n\n\(article.paragraphs.joined(separator: "\n\n"))\n\n\(article.translation)"
            )
            store.addXP(25)
            store.showToast("Saved AI article to Daily News!")
        }

        genLoading = false
    }
}
