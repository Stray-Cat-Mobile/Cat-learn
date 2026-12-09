// Port of src/views/SrsSessionView.tsx
// Evidence: apps/Cat-learn/src/views/SrsSessionView.tsx

import SwiftUI

private enum CheckedResult {
    case idle
    case correct
    case wrong
}

public struct SRSSessionView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var idx: Int = 0
    @State private var answer: String = ""
    @State private var checkedResult: CheckedResult = .idle
    @State private var showInfo: Bool = false
    @State private var sessionDone: Bool = false
    @State private var correctCount: Int = 0

    private var meta: TrackMeta { store.currentTrackMeta }

    private var items: [SRSPromptItem] {
        TracksData.srsItemsByTrack[store.activeTrack] ?? []
    }

    private var currentItem: SRSPromptItem {
        let safeIdx = min(idx, max(0, items.count - 1))
        return items[safeIdx]
    }

    private var currentGrammar: GrammarPointItem? {
        store.grammarPoints.first { $0.id == currentItem.grammarId }
    }

    private var intervals: [SRSRating: String] {
        SRSEngine.getIntervalLabels(
            stageNum: currentGrammar?.srsStageNum ?? 4,
            multiplier: store.srsMultiplier
        )
    }

    private var progressFraction: Double {
        guard !items.isEmpty else { return 1.0 }
        if sessionDone { return 1.0 }
        return Double(idx + 1) / Double(items.count)
    }

    public var body: some View {
        VStack(spacing: 0) {
            sessionHeader

            if sessionDone {
                ScrollView {
                    completionCard
                        .padding(16)
                        .padding(.top, 32)
                }
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        promptCard
                        answerSection
                        if checkedResult != .idle {
                            feedbackBanner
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
            resetForTrack(prefillFirst: true)
        }
        .onChange(of: store.activeTrack) { _ in
            resetForTrack(prefillFirst: true)
        }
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
                        Text(meta.srsSessionTitle)
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        Spacer()
                        Text(sessionDone ? "\(items.count) / \(items.count)" : "\(idx + 1) / \(items.count)")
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

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(currentGrammar?.srsStage ?? currentItem.stage)
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.primarySoft))

                Spacer()

                Button {
                    SpeechSynthesizerService.shared.speak(
                        currentItem.speech,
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
                let blankText = (checkedResult == .idle && answer.isEmpty)
                    ? "＿＿＿"
                    : (answer.isEmpty ? currentItem.blank : answer)

                (Text(currentItem.before)
                    .foregroundColor(palette.ink)
                 + Text(" \(blankText) ")
                    .foregroundColor(palette.primary)
                    .fontWeight(.bold)
                 + Text(currentItem.after)
                    .foregroundColor(palette.ink))
                .font(CatFont.headlineMd)
                .fixedSize(horizontal: false, vertical: true)

                Text(currentItem.en)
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
                    Text(currentItem.hint)
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))

            if showInfo {
                HStack {
                    Text("Expected pattern: ")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink)
                    + Text(currentItem.blank)
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.ink)

                    Spacer()

                    Button {
                        store.navigate(to: .grammarPoint, grammarId: currentItem.grammarId)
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

    private var answerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(meta.srsInputLabel)
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.ink2)
                Spacer()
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

            HStack(spacing: 10) {
                TextField("Type \(currentItem.blank)...", text: $answer)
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
                        handleCheck()
                    }

                Button {
                    handleCheck()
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

    private var feedbackBanner: some View {
        let isCorrect = checkedResult == .correct
        return HStack(spacing: 12) {
            Image(systemName: isCorrect ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 22))
                .foregroundColor(isCorrect ? palette.onSuccess : palette.onDanger)

            VStack(alignment: .leading, spacing: 2) {
                Text(isCorrect ? "Correct!" : "Expected: \(currentItem.blank)")
                    .font(CatFont.titleMd)
                    .foregroundColor(isCorrect ? palette.onSuccess : palette.onDanger)
                Text(isCorrect ? "Rate below to advance SRS stage" : "Try again or rate recall below")
                    .font(CatFont.bodySm)
                    .foregroundColor((isCorrect ? palette.onSuccess : palette.onDanger).opacity(0.95))
            }

            Spacer()

            Button {
                store.navigate(to: .grammarPoint, grammarId: currentItem.grammarId)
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
                .fill(isCorrect ? palette.success : palette.danger)
        )
    }

    private var ratingFooter: some View {
        VStack(spacing: 8) {
            Text("Rate recall · Interval Multiplier \(store.srsMultiplier.rawValue)")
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

            Text("You reviewed all \(items.count) \(meta.levelBadge) grammar items in this queue (\(correctCount) verified). SRS stages and retention stats have been updated.")
                .font(CatFont.bodyMd)
                .foregroundColor(palette.ink2)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button {
                    store.haptic(.light)
                    resetForTrack(prefillFirst: false)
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

    private func resetForTrack(prefillFirst: Bool) {
        idx = 0
        answer = prefillFirst ? (items.first?.blank ?? "") : ""
        checkedResult = .idle
        sessionDone = false
        correctCount = 0
        showInfo = false
    }

    private func handleCheck() {
        let trimmed = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            store.haptic(.warning)
            store.showToast("Enter your answer before checking")
            return
        }
        let ok = trimmed.lowercased() == currentItem.blank.lowercased()
        checkedResult = ok ? .correct : .wrong
        store.haptic(ok ? .success : .error)
        if ok {
            correctCount += 1
        }
    }

    private func handleRate(_ rating: SRSRating) {
        store.haptic(rating == .again ? .warning : .success)
        let updated = store.recordSRSReview(grammarId: currentItem.grammarId, rating: rating)
        store.incrementReviewsCompleted()
        store.addXP(rating == .again ? 5 : 15)

        if idx + 1 >= items.count {
            sessionDone = true
            store.showToast("SRS session complete! Progress saved")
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
