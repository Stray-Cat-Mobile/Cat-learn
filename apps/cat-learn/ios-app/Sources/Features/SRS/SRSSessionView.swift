// Port of src/views/SrsSessionView.tsx
// Evidence: apps/Cat-learn/src/views/SrsSessionView.tsx

import SwiftUI

private enum CheckedResult {
    case idle
    case correct
    case wrong
    case revealed
}

public struct SRSSessionView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var queue: [SRSPromptItem] = []
    @State private var idx: Int = 0
    @State private var answer: String = ""
    @State private var checkedResult: CheckedResult = .idle
    @State private var showInfo: Bool = false
    @State private var sessionDone: Bool = false
    @State private var practiceAll: Bool = false
    @State private var correctCount: Int = 0
    @State private var reviewsInSession: Int = 0
    @State private var requeuedCount: Int = 0
    @State private var verifiedGrammarIds: Set<String> = []

    private var openedForSpecificPoint: Bool {
        store.previousRoute == .grammarPoint
            || store.previousRoute == .saved
            || store.previousRoute == .grammarList
    }

    private var focusedGrammar: GrammarPointItem? {
        guard openedForSpecificPoint else { return nil }
        return store.grammarPoints.first { $0.id == store.selectedGrammarId }
    }

    private var sessionTrack: TrackKey {
        focusedGrammar?.track ?? store.activeTrack
    }

    private var meta: TrackMeta {
        TracksData.trackMeta[sessionTrack] ?? store.currentTrackMeta
    }

    private var sessionLevel: String {
        store.currentLevel(for: sessionTrack)
    }

    private var isFocusedLocked: Bool {
        guard let fg = focusedGrammar else { return false }
        return !store.isGrammarUnlocked(fg)
    }

    private var currentItem: SRSPromptItem? {
        guard !queue.isEmpty, idx >= 0, idx < queue.count else { return nil }
        return queue[idx]
    }

    private var currentGrammar: GrammarPointItem? {
        guard let item = currentItem else { return nil }
        return store.grammarPoints.first { $0.id == item.grammarId }
    }

    private var intervals: [SRSRating: String] {
        SRSEngine.getIntervalLabels(
            stageNum: currentGrammar?.srsStageNum ?? 4,
            multiplier: store.srsMultiplier
        )
    }

    private var isEmptyCaughtUp: Bool {
        queue.isEmpty && !sessionDone
    }

    private var canRate: Bool {
        checkedResult != .idle
    }

    private var progressFraction: Double {
        if isEmptyCaughtUp { return 0.0 }
        guard !queue.isEmpty else { return 1.0 }
        if sessionDone { return 1.0 }
        return Double(idx + 1) / Double(queue.count)
    }

    public var body: some View {
        VStack(spacing: 0) {
            sessionHeader

            if isFocusedLocked, let fg = focusedGrammar {
                ScrollView {
                    lockedNoticeCard(fg)
                        .padding(16)
                        .padding(.top, 32)
                }
            } else if isEmptyCaughtUp {
                ScrollView {
                    caughtUpEmptyCard
                        .padding(16)
                        .padding(.top, 32)
                }
            } else if sessionDone || currentItem == nil {
                ScrollView {
                    completionCard
                        .padding(16)
                        .padding(.top, 32)
                }
            } else if let item = currentItem {
                ScrollView {
                    VStack(spacing: 16) {
                        promptCard(item)
                        answerSection(item)
                        if checkedResult != .idle {
                            feedbackBanner(item)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)

                ratingFooter
            }
        }
        .background(palette.background.ignoresSafeArea())
        .onAppear {
            practiceAll = false
            resetSession(includeAllFallback: false)
        }
        .onChange(of: store.activeTrack) { _ in
            practiceAll = false
            resetSession(includeAllFallback: false)
        }
        .onChange(of: store.currentLevelByTrack) { _ in
            practiceAll = false
            resetSession(includeAllFallback: false)
        }
    }

    private func lockedNoticeCard(_ fg: GrammarPointItem) -> some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(palette.surface2)
                    .frame(width: 56, height: 56)
                Image(systemName: "lock.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(palette.ink2)
            }

            Text("\(fg.title) is Locked")
                .font(CatFont.headlineMd)
                .foregroundColor(palette.ink)

            Text("This grammar point belongs to \(fg.level). Your current \(meta.shortName) level is \(sessionLevel). Open the Roadmap to advance your level before practicing it.")
                .font(CatFont.bodyMd)
                .foregroundColor(palette.ink2)
                .multilineTextAlignment(.center)

            VStack(spacing: 10) {
                Button {
                    store.navigate(to: .roadmap)
                } label: {
                    Text("Open Roadmap")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())

                Button {
                    store.goBack()
                } label: {
                    Text("Go Back")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onSurface2)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .catCard(palette: palette, padding: 24)
    }

    private var sessionHeader: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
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
                .accessibilityLabel("Exit review session")

                VStack(spacing: 5) {
                    HStack {
                        Text(focusedGrammar != nil ? "Practice · \(focusedGrammar!.title)" : "\(sessionLevel) SRS")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                            .lineLimit(1)
                        Spacer()
                        Text(
                            isEmptyCaughtUp
                                ? "0 / 0"
                                : sessionDone
                                    ? "\(queue.count) / \(queue.count)"
                                    : "\(idx + 1) / \(queue.count)"
                        )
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

                Button {
                    showInfo.toggle()
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(showInfo ? palette.onPrimary : palette.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(showInfo ? palette.primary : palette.surface))
                        .overlay(Circle().stroke(showInfo ? palette.primary : palette.line, lineWidth: 1))
                }
                .disabled(currentItem == nil)
                .opacity(currentItem == nil ? 0.4 : 1.0)
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Grammar info")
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

    private var caughtUpEmptyCard: some View {
        let isFreshStartEmpty = store.isFreshStart && store.trackStats.totalReviews == 0 && !store.vacationMode
        let trackItemCount = store.grammarPoints.filter {
            $0.track == sessionTrack && store.isGrammarUnlocked($0)
        }.count
        let nextLvl = TrackRoadmap.getNextLevel(sessionTrack, currentLevel: sessionLevel)

        return VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(palette.secondary)
                    .frame(width: 56, height: 56)
                Image(
                    systemName: store.vacationMode
                        ? "sun.max.fill"
                        : (isFreshStartEmpty ? "sparkles" : "checkmark.circle.fill")
                )
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(palette.onSecondary)
            }

            Text(
                store.vacationMode
                    ? "Vacation Mode Active"
                    : (isFreshStartEmpty ? "Ready for Your First Lesson" : "All Caught Up!")
            )
            .font(CatFont.headlineMd)
            .foregroundColor(palette.ink)

            Text(
                store.vacationMode
                    ? "Reviews for \(sessionLevel) are paused while Vacation Mode is enabled."
                    : (isFreshStartEmpty
                        ? "You have 0 due grammar items right now. Start practicing all \(trackItemCount) \(sessionLevel) grammar items to save SRS progress in local SQLite."
                        : "You have 0 due grammar items right now for \(sessionLevel).")
            )
            .font(CatFont.bodyMd)
            .foregroundColor(palette.ink2)
            .multilineTextAlignment(.center)

            VStack(spacing: 10) {
                Button {
                    store.haptic(.medium)
                    practiceAll = true
                    resetSession(includeAllFallback: true)
                } label: {
                    Text(isFreshStartEmpty ? "Start First Lesson" : "Practice Unlocked Items (\(trackItemCount))")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())

                if let next = nextLvl, !isFreshStartEmpty {
                    Button {
                        if let advanced = store.advanceLevel(for: sessionTrack) {
                            store.showToast("Advanced to \(advanced)!")
                            practiceAll = false
                            resetSession(includeAllFallback: false)
                        }
                    } label: {
                        Text("Advance to \(next)")
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.onSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Capsule().fill(palette.secondary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }

                if isFreshStartEmpty {
                    Button {
                        if store.loadLocalSampleData() {
                            store.showToast("Loaded local sample study data")
                            practiceAll = false
                            resetSession(includeAllFallback: false)
                        }
                    } label: {
                        Text("Load Sample Local Data")
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.onPrimarySoft)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Capsule().fill(palette.primarySoft))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }

                if store.vacationMode {
                    Button {
                        store.setVacationMode(false)
                        store.showToast("Welcome back! Vacation Mode off")
                        resetSession(includeAllFallback: false)
                    } label: {
                        Text("Resume Reviews")
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.onPrimarySoft)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Capsule().fill(palette.primarySoft))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }

                Button {
                    store.navigate(to: .review)
                } label: {
                    Text("Back to Review")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onSurface2)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .catCard(palette: palette, padding: 24)
    }

    private func promptCard(_ item: SRSPromptItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 6) {
                    Text(currentGrammar?.srsStage ?? item.stage)
                        .font(CatFont.labelMd)
                        .foregroundColor(palette.onPrimarySoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.primarySoft))

                    if focusedGrammar != nil && idx == 0 {
                        Text("Focused")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.onSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(palette.secondary))
                    }
                }

                Spacer()

                Button {
                    SpeechSynthesizerService.shared.speak(
                        item.speech,
                        lang: meta.langCode,
                        preset: store.voicePreset
                    )
                    store.showToast("Playing \(meta.langCode) audio…")
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 14))
                        Text("Listen")
                            .font(CatFont.labelSm)
                    }
                    .foregroundColor(palette.onSurface2)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            VStack(alignment: .leading, spacing: 10) {
                let blankText: String = {
                    if checkedResult == .revealed || checkedResult == .wrong {
                        return item.blank
                    }
                    return answer.isEmpty ? "______" : answer
                }()

                (Text(item.before)
                    .foregroundColor(palette.ink)
                 + Text(" \(blankText) ")
                    .foregroundColor(palette.primary)
                    .fontWeight(.bold)
                 + Text(item.after)
                    .foregroundColor(palette.ink))
                .font(CatFont.headlineMd)
                .fixedSize(horizontal: false, vertical: true)

                Text(item.en)
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)
            }

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb")
                    .font(.system(size: 16))
                    .foregroundColor(palette.ink2)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nuance Hint")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink)
                    Text(item.hint)
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))

            if showInfo {
                HStack {
                    if checkedResult == .idle {
                        Text("Grammar: \(currentGrammar?.title ?? item.stage)")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink)
                    } else {
                        (Text("Expected pattern: ")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink)
                         + Text(item.blank)
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.ink))
                    }

                    Spacer()

                    Button {
                        store.navigate(to: .grammarPoint, grammarId: item.grammarId)
                    } label: {
                        Text("Open Grammar Page")
                            .font(CatFont.labelSm)
                            .underline()
                            .foregroundColor(palette.primary)
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(palette.primarySoft.opacity(0.6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(palette.primarySoft, lineWidth: 1)
                        )
                )
            }
        }
        .catCard(palette: palette, padding: 20)
    }

    private func answerSection(_ item: SRSPromptItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(meta.srsInputLabel)
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.ink2)
                Spacer()
                HStack(spacing: 12) {
                    if checkedResult == .idle {
                        Button {
                            handleReveal()
                        } label: {
                            Text("Reveal Answer")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.ink2)
                        }
                    }
                    if !answer.isEmpty {
                        Button {
                            answer = ""
                            checkedResult = .idle
                        } label: {
                            Text("Clear")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.primary)
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Type your answer...", text: $answer)
                    .font(CatFont.titleLg)
                    .foregroundColor(palette.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(palette.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(palette.primary, lineWidth: 2)
                            )
                    )
                    .onChange(of: answer) { _ in
                        if checkedResult != .idle {
                            checkedResult = .idle
                        }
                    }
                    .onSubmit {
                        handleCheck(item)
                    }

                Button {
                    handleCheck(item)
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(palette.onPrimary)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Check answer")
            }
        }
    }

    private func feedbackBanner(_ item: SRSPromptItem) -> some View {
        let isCorrect = checkedResult == .correct
        let isRevealed = checkedResult == .revealed
        let bgColor: Color = isCorrect ? palette.success : (isRevealed ? palette.surface2 : palette.danger)
        let fgColor: Color = isCorrect ? palette.onSuccess : (isRevealed ? palette.ink : palette.onDanger)
        let symbolName = isCorrect ? "checkmark.circle.fill" : (isRevealed ? "eye.fill" : "exclamationmark.triangle.fill")
        let headline = isCorrect ? "Correct!" : "Expected: \(item.blank)"
        let subline = isCorrect
            ? "Rate below to schedule next SRS interval"
            : (isRevealed ? "Rate Again to retry this item in this session" : "Tap Again to retry later in this session")

        return HStack(spacing: 12) {
            Image(systemName: symbolName)
                .font(.system(size: 22))
                .foregroundColor(fgColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(CatFont.titleMd)
                    .foregroundColor(fgColor)
                Text(subline)
                    .font(CatFont.bodySm)
                    .foregroundColor(fgColor.opacity(0.95))
            }

            Spacer()

            Button {
                store.navigate(to: .grammarPoint, grammarId: item.grammarId)
            } label: {
                Text("Details")
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.surface))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(bgColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(isRevealed ? palette.line : Color.clear, lineWidth: 1)
                )
        )
    }

    private var ratingFooter: some View {
        VStack(spacing: 8) {
            Text(
                canRate
                    ? "Rate recall · Interval Multiplier \(store.srsMultiplier.rawValue)"
                    : "Check or reveal your answer above to unlock rating"
            )
            .font(CatFont.labelSm)
            .foregroundColor(palette.ink2)

            HStack(spacing: 8) {
                ratingButton(.again, titleColor: palette.danger, bgColor: palette.surface, borderColor: palette.line)
                ratingButton(.hard, titleColor: palette.ink, bgColor: palette.surface, borderColor: palette.line)
                ratingButton(.good, titleColor: palette.onPrimary, subColor: palette.onPrimary.opacity(0.9), bgColor: palette.primary, borderColor: palette.primary)
                ratingButton(.easy, titleColor: palette.success, bgColor: palette.surface, borderColor: palette.line)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(palette.background.opacity(0.95))
    }

    private func ratingButton(
        _ rating: SRSRating,
        titleColor: Color,
        subColor: Color? = nil,
        bgColor: Color,
        borderColor: Color
    ) -> some View {
        Button {
            handleRate(rating)
        } label: {
            VStack(spacing: 2) {
                Text(rating.rawValue)
                    .font(CatFont.labelMd)
                    .foregroundColor(titleColor)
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
        .disabled(!canRate)
        .opacity(canRate ? 1.0 : 0.45)
        .buttonStyle(PressScaleButtonStyle())
    }

    private var completionCard: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(palette.secondary)
                    .frame(width: 56, height: 56)
                Image(systemName: "sparkles")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(palette.onSecondary)
            }

            Text("SRS Session Complete!")
                .font(CatFont.headlineMd)
                .foregroundColor(palette.ink)

            Text(
                "Completed \(reviewsInSession) \(sessionLevel) \(reviewsInSession == 1 ? "review" : "reviews") (\(correctCount) verified\(requeuedCount > 0 ? ", \(requeuedCount) retried" : "")). SRS stages and next due schedules have been saved."
            )
            .font(CatFont.bodyMd)
            .foregroundColor(palette.ink2)
            .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button {
                    store.haptic(.light)
                    let fallback = practiceAll || !queue.isEmpty
                    practiceAll = fallback
                    resetSession(includeAllFallback: fallback)
                } label: {
                    Text("Review Again")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())

                Button {
                    store.navigate(to: .review)
                } label: {
                    Text("Done")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onSurface2)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .catCard(palette: palette, padding: 24)
    }

    private func buildSessionQueue(includeAllFallback: Bool) -> [SRSPromptItem] {
        if let focused = focusedGrammar {
            guard store.isGrammarUnlocked(focused) else { return [] }
            let trackDue = store.dueGrammarPoints(for: focused.track).filter { $0.id != focused.id }
            return ([focused] + trackDue).map(promptForGrammar)
        }

        let due = store.dueGrammarPoints(for: store.activeTrack)
        if !due.isEmpty {
            return due.map(promptForGrammar)
        }

        if includeAllFallback {
            let trackAll = store.grammarPoints.filter {
                $0.track == store.activeTrack && store.isGrammarUnlocked($0)
            }
            return trackAll.map(promptForGrammar)
        }

        return []
    }

    private func promptForGrammar(_ gp: GrammarPointItem) -> SRSPromptItem {
        if let match = store.curriculumSRSPrompts(for: gp.track).first(where: { $0.grammarId == gp.id }) {
            return match
        }
        return SRSPromptItem(
            id: "srs-dyn-\(gp.id)",
            grammarId: gp.id,
            level: gp.level,
            stage: gp.srsStage,
            before: "",
            blank: gp.title,
            after: "",
            en: gp.meaningShort,
            hint: gp.nuance,
            speech: gp.examples.first ?? gp.title
        )
    }

    private func resetSession(includeAllFallback: Bool) {
        queue = buildSessionQueue(includeAllFallback: includeAllFallback)
        idx = 0
        answer = ""
        checkedResult = .idle
        sessionDone = false
        correctCount = 0
        reviewsInSession = 0
        requeuedCount = 0
        verifiedGrammarIds = []
        showInfo = false
    }

    private func normalizeAnswer(_ raw: String) -> String {
        raw.replacingOccurrences(of: "　", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "[。.!?！？]+$", with: "", options: .regularExpression)
            .lowercased()
    }

    private func handleCheck(_ item: SRSPromptItem) {
        let trimmed = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            store.haptic(.warning)
            store.showToast("Enter your answer or tap Reveal")
            return
        }
        let ok = normalizeAnswer(trimmed) == normalizeAnswer(item.blank)
        checkedResult = ok ? .correct : .wrong
        store.haptic(ok ? .success : .error)
        if ok && !verifiedGrammarIds.contains(item.grammarId) {
            verifiedGrammarIds.insert(item.grammarId)
            correctCount += 1
        }
    }

    private func handleReveal() {
        guard currentItem != nil, !canRate else { return }
        store.haptic(.light)
        checkedResult = .revealed
    }

    private func handleRate(_ rating: SRSRating) {
        guard let item = currentItem else { return }
        guard canRate else {
            store.haptic(.warning)
            store.showToast("Check or reveal your answer first")
            return
        }

        store.haptic(rating == .again ? .warning : .success)
        let updated = store.recordSRSReview(grammarId: item.grammarId, rating: rating)
        reviewsInSession += 1

        if rating == .again {
            let insertAt = min(queue.count, idx + 3)
            queue.insert(item, at: insertAt)
            requeuedCount += 1
            idx += 1
            answer = ""
            checkedResult = .idle
            showInfo = false
            if let updated = updated {
                store.showToast("Re-queued in session · Next SRS due in \(updated.nextDueLabel)")
            } else {
                store.showToast("Re-queued for retry in this session")
            }
            return
        }

        if idx + 1 >= queue.count {
            sessionDone = true
            if let updated = updated {
                store.showToast("Session complete! Next due in \(updated.nextDueLabel)")
            } else {
                store.showToast("SRS session complete! Progress saved")
            }
            return
        }

        if let updated = updated {
            store.showToast("Scheduled in \(updated.nextDueLabel) (\(updated.srsStage))")
        }
        idx += 1
        answer = ""
        checkedResult = .idle
        showInfo = false
    }
}
