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
    let openLabel: String
    let body: String
}

public struct AITutorView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var tab: AITab = .ask
    @State private var chatInput: String = ""
    @State private var chatLoading: Bool = false
    @State private var chatError: String? = nil

    @State private var genType: AIGenType = .flashcards
    @State private var genLevel: String = ""
    @State private var genTopic: String = "Daily Life & Work"
    @State private var genLoading: Bool = false
    @State private var genError: String? = nil
    @State private var genPreview: GenPreviewData? = nil

    @State private var configSheetOpen: Bool = false
    @State private var showGeminiKey: Bool = false

    private var meta: TrackMeta { store.currentTrackMeta }

    private var aiConfig: AIConfig {
        AIConfig(
            geminiAPIKey: store.geminiAPIKey,
            geminiModel: store.geminiModel,
            customServerURL: store.aiServerURL,
            profileId: store.activeProfileId,
            apiAuthToken: store.apiAuthToken
        )
    }

    private var visibleChatMessages: [ChatMessage] {
        let filtered = store.chatMessages.filter { msg in
            msg.id == "welcome" || msg.track == nil || msg.track == store.activeTrack
        }
        return filtered.isEmpty ? store.chatMessages : filtered
    }

    private var hasCustomChatHistory: Bool {
        visibleChatMessages.contains { $0.id != "welcome" }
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
                    let hasLocalKey = !store.geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    if store.serverGeminiConfigured && !hasLocalKey {
                        Text("Server AI")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.onSuccess)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(palette.success))
                    }

                    Text(store.currentTrackLevel)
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
                genLevel = store.currentTrackLevel
            }
        }
        .onChange(of: store.activeTrack) { _ in
            genLevel = store.currentTrackLevel
            chatError = nil
            genError = nil
        }
        .onChange(of: store.currentLevelByTrack) { _ in
            genLevel = store.currentTrackLevel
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
            HStack(spacing: 8) {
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
                            .disabled(chatLoading)
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                }

                Button {
                    handleClearChat()
                } label: {
                    Text("Clear Chat")
                        .font(CatFont.labelSm)
                        .foregroundColor(hasCustomChatHistory ? palette.danger : palette.ink2)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(palette.surface2))
                        .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                }
                .disabled(!hasCustomChatHistory || chatLoading)
                .opacity((!hasCustomChatHistory || chatLoading) ? 0.45 : 1.0)
                .buttonStyle(PressScaleButtonStyle())
            }
            .padding(.horizontal, 16)

            if let err = chatError, !err.isEmpty {
                Text(err)
                    .font(CatFont.bodySm)
                    .foregroundColor(palette.danger)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(palette.danger.opacity(0.1))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(palette.danger.opacity(0.3), lineWidth: 1)
                            )
                    )
                    .padding(.horizontal, 16)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(visibleChatMessages) { msg in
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
                    if let last = visibleChatMessages.last {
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

                        let unlockedLevels = meta.aiLevels.filter {
                            store.isLevelUnlocked(track: store.activeTrack, itemLevel: $0)
                        }
                        let levelOptions = unlockedLevels.isEmpty ? [store.currentTrackLevel] : unlockedLevels

                        Menu {
                            ForEach(levelOptions, id: \.self) { lv in
                                Button(lv) {
                                    genLevel = lv
                                }
                            }
                        } label: {
                            HStack {
                                Text(genLevel.isEmpty ? store.currentTrackLevel : genLevel)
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

                    if let err = genError, !err.isEmpty {
                        Text("Could not generate lesson: \(err)")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(palette.danger.opacity(0.1))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(palette.danger.opacity(0.3), lineWidth: 1)
                                    )
                            )
                    }
                }
                .catCard(palette: palette)

                if let preview = genPreview {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Text(preview.badge)
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onSuccess)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(palette.success))
                            Spacer()
                            if preview.targetRoute != .aiStudio {
                                Button {
                                    store.navigate(to: preview.targetRoute)
                                } label: {
                                    Text("\(preview.openLabel) →")
                                        .font(CatFont.labelSm)
                                        .foregroundColor(palette.onPrimarySoft)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(palette.primarySoft))
                                }
                                .buttonStyle(PressScaleButtonStyle())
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

    private func handleClearChat() {
        guard !chatLoading, hasCustomChatHistory else { return }
        store.clearChatMessages(track: store.activeTrack)
        chatError = nil
        store.showToast("Chat history cleared")
    }

    @MainActor
    private func sendChat(_ raw: String) async {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !chatLoading else { return }

        store.haptic(.light)
        chatError = nil
        let nowIso = SRSEngine.formatISO8601(Date())
        let firstWord = store.learnerName.split(separator: " ").first.map(String.init) ?? "You"
        let userMsg = ChatMessage(
            id: "u-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(4))",
            sender: firstWord,
            text: text,
            isUser: true,
            track: store.activeTrack,
            createdAt: nowIso
        )
        store.chatMessages.append(userMsg)
        chatInput = ""
        chatLoading = true

        let res = await AITutorService.sendChat(
            track: store.activeTrack,
            message: text,
            history: visibleChatMessages,
            translationLang: store.translationLang,
            config: aiConfig,
            profileId: store.activeProfileId
        )

        if let err = res.errorMessage, !err.isEmpty {
            chatError = err
        }

        store.chatMessages.append(
            ChatMessage(
                id: "ai-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(4))",
                sender: "Bunpro AI",
                text: res.reply,
                isUser: false,
                track: store.activeTrack,
                createdAt: SRSEngine.formatISO8601(Date())
            )
        )
        store.addXP(10)
        chatLoading = false
    }

    @MainActor
    private func handleGenerate() async {
        guard !genLoading else { return }
        let level = genLevel.isEmpty ? store.currentTrackLevel : genLevel
        let topic = genTopic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Daily Life & Work"
            : genTopic.trimmingCharacters(in: .whitespacesAndNewlines)
        genLoading = true
        genError = nil
        genPreview = nil

        let res = await AITutorService.generateLesson(
            track: store.activeTrack,
            type: genType,
            level: level,
            topic: topic,
            translationLang: store.translationLang,
            config: aiConfig,
            profileId: store.activeProfileId
        )

        switch res.payload {
        case .flashcards(let cards):
            let validCards = cards.filter {
                !$0.pattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && !$0.meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            guard !validCards.isEmpty else {
                genError = res.errorMessage ?? "AI returned no valid flashcards. Try refining your topic."
                genLoading = false
                return
            }
            for c in validCards.reversed() {
                store.addCustomFlashcard(
                    track: store.activeTrack,
                    lang: meta.langCode,
                    level: level,
                    stage: "\(level) · AI Generated",
                    pattern: c.pattern.trimmingCharacters(in: .whitespacesAndNewlines),
                    pos: c.pos.trimmingCharacters(in: .whitespacesAndNewlines),
                    meaning: c.meaning.trimmingCharacters(in: .whitespacesAndNewlines),
                    nuance: c.nuance.trimmingCharacters(in: .whitespacesAndNewlines),
                    jp: c.example.trimmingCharacters(in: .whitespacesAndNewlines),
                    en: c.exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            let bodyText = validCards.enumerated().map { idx, c in
                "\(idx + 1). \(c.pattern) — \(c.meaning)\n   \(c.example)\n   (\(c.exampleTranslation))"
            }.joined(separator: "\n\n")

            genPreview = GenPreviewData(
                badge: "\(level) · \(validCards.count) Flashcards Saved to SQLite",
                targetRoute: .flashcards,
                openLabel: "Open in Flashcards",
                body: bodyText
            )
            store.addXP(25)
            store.showToast("Saved \(validCards.count) AI flashcards!")

        case .quiz(let questions):
            let validQuestions = questions.filter {
                !$0.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.options.count >= 2
            }
            guard !validQuestions.isEmpty else {
                genError = res.errorMessage ?? "AI returned no valid quiz questions. Try refining your topic."
                genLoading = false
                return
            }
            store.addCustomQuiz(
                track: store.activeTrack,
                questions: validQuestions,
                title: "\(level) · \(topic)"
            )
            let bodyText = validQuestions.enumerated().map { idx, q in
                let opts = q.options.enumerated().map { i, opt in
                    let prefix = UnicodeScalar(65 + i).map(String.init) ?? "A"
                    return "\(prefix)) \(opt)"
                }.joined(separator: "   ")
                let ans = q.options.indices.contains(q.answer) ? q.options[q.answer] : ""
                return "Q\(idx + 1): \(q.prompt)\n\(opts)\nAnswer: \(ans)"
            }.joined(separator: "\n\n")

            genPreview = GenPreviewData(
                badge: "\(level) · \(validQuestions.count) Quiz Questions Saved to SQLite",
                targetRoute: .tests,
                openLabel: "Open in Mini Tests",
                body: bodyText
            )
            store.addXP(25)
            store.showToast("Saved \(validQuestions.count) AI quiz questions!")

        case .news(let article):
            let paras = article.paragraphs
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard !paras.isEmpty else {
                genError = res.errorMessage ?? "AI returned an empty article. Try again."
                genLoading = false
                return
            }
            let rawTitle = article.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let title = rawTitle.isEmpty ? "\(topic) (\(level))" : rawTitle
            let titleSegs = AITutorService.buildSegmentsWithHighlights(text: title, highlights: article.highlights)
            let builtParagraphs = paras.map { p in
                AITutorService.buildSegmentsWithHighlights(text: p, highlights: article.highlights)
            }
            store.addCustomNews(
                NewsArticle(
                    id: "custom-news-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString.prefix(4))",
                    track: store.activeTrack,
                    lang: meta.langCode,
                    level: level,
                    badge: "AI Read · \(level)",
                    date: "Just now",
                    readTime: "2 min",
                    titleSegments: titleSegs,
                    paragraphs: builtParagraphs,
                    translation: article.translation,
                    speech: "\(title)。\(paras.joined(separator: " "))",
                    grammarIds: [],
                    isCustom: true
                )
            )
            genPreview = GenPreviewData(
                badge: "\(level) · Daily News Saved to SQLite",
                targetRoute: .dailyNews,
                openLabel: "Open in Daily News",
                body: "\(title)\n\n\(paras.joined(separator: "\n\n"))\n\n\(article.translation)"
            )
            store.addXP(25)
            store.showToast("Saved AI article to Daily News!")
        }

        if let err = res.errorMessage, !err.isEmpty {
            genError = "Offline generator used (\(err))"
        }
        genLoading = false
    }
}
