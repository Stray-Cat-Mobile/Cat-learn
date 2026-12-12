// Port of src/views/ListeningView.tsx
// Evidence: apps/Cat-learn/src/views/ListeningView.tsx

import SwiftUI

private let speedOptions: [Double] = [0.75, 1.0, 1.25]

public struct ListeningView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @ObservedObject private var speechService = SpeechSynthesizerService.shared
    @StateObject private var recorder = ShadowingSpeechRecorder()

    @State private var episodeIdx: Int = 0
    @State private var speedIdx: Int = 1
    @State private var showTranscript: Bool = false
    @State private var selectedOptIdx: Int? = nil
    @State private var didFinishDialogue: Bool = false
    @State private var lastDurationSeconds: Double = 0.0

    @State private var shadowFeedback: String = "Tap mic to record and check pronunciation match"
    @State private var shadowError: String? = nil
    @State private var showTypedFallback: Bool = false
    @State private var typedShadow: String = ""

    private var meta: TrackMeta { store.currentTrackMeta }

    private var exercises: [ListeningExercise] {
        let all = store.curriculumListening(for: store.activeTrack)
        let unlocked = all.filter {
            store.isLevelUnlocked(track: store.activeTrack, itemLevel: $0.level)
        }
        return unlocked.isEmpty ? all : unlocked
    }

    private var exercise: ListeningExercise {
        exercises[min(episodeIdx, max(0, exercises.count - 1))]
    }

    private var episodeId: String {
        "\(store.activeTrack.rawValue)-ep-\(episodeIdx)"
    }

    private var savedProgress: ListeningProgress? {
        store.listeningProgress.first {
            $0.track == store.activeTrack && $0.episodeId == episodeId
        }
    }

    private var speed: Double {
        speedOptions[speedIdx % speedOptions.count]
    }

    private var dialogueTag: String {
        "dialogue-\(episodeId)"
    }

    private var isDialoguePlaying: Bool {
        speechService.isPlaying && speechService.activeUtteranceTag == dialogueTag
    }

    private var currentProgress: Double {
        if isDialoguePlaying {
            return min(1.0, max(0.0, speechService.playbackProgress))
        }
        return didFinishDialogue ? 1.0 : 0.0
    }

    private var elapsedLabel: String {
        let secs = isDialoguePlaying
            ? speechService.elapsedSeconds
            : (didFinishDialogue ? lastDurationSeconds : 0.0)
        return formatTime(secs)
    }

    private var durationLabel: String {
        let dur = isDialoguePlaying ? speechService.estimatedDurationSeconds : lastDurationSeconds
        return dur > 0 ? formatTime(dur) : "--:--"
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                TrackSwitcherView(store: store, palette: palette)
                episodePicker
                audioPlayerCard
                comprehensionSection
                shadowingSection
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            SubPageHeaderView(
                title: "Listening",
                subtitle: "Choukai & Shadowing · Natural Voice",
                store: store,
                palette: palette
            ) {
                Button {
                    store.haptic(.light)
                    speedIdx = (speedIdx + 1) % speedOptions.count
                } label: {
                    Text("\(speed == 1.0 ? "1" : String(speed))x")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.onPrimarySoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(palette.primarySoft))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Toggle playback speed")
            }
        }
        .onAppear {
            syncSavedEpisodeState()
        }
        .onChange(of: store.activeTrack) { _ in
            episodeIdx = 0
            resetEpisodeState()
        }
        .onChange(of: store.currentLevelByTrack) { _ in
            episodeIdx = 0
            resetEpisodeState()
        }
        .onChange(of: episodeIdx) { _ in
            resetEpisodeState()
        }
        .onChange(of: store.activeProfileId) { _ in
            resetEpisodeState()
        }
        .onChange(of: speechService.estimatedDurationSeconds) { newDuration in
            if isDialoguePlaying && newDuration > 0 {
                lastDurationSeconds = newDuration
            }
        }
        .onDisappear {
            speechService.stop()
            if recorder.isRecording {
                recorder.stop()
            }
        }
    }

    private var episodePicker: some View {
        HStack(spacing: 4) {
            ForEach(Array(exercises.enumerated()), id: \.element.id) { idx, ex in
                let active = episodeIdx == idx
                let epId = "\(store.activeTrack.rawValue)-ep-\(idx)"
                let epPassed = store.listeningProgress.first(where: {
                    $0.track == store.activeTrack && $0.episodeId == epId
                })?.comprehensionPassed ?? false
                Button {
                    episodeIdx = idx
                } label: {
                    HStack(spacing: 5) {
                        Text(ex.topic)
                            .font(CatFont.labelSm)
                            .lineLimit(1)
                        if epPassed {
                            Circle()
                                .fill(palette.success)
                                .frame(width: 7, height: 7)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .padding(.horizontal, 6)
                    .foregroundColor(active ? palette.ink : palette.ink2)
                    .background(Capsule().fill(active ? palette.surface : Color.clear))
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

    private var audioPlayerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Text(exercise.badge)
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.onSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.secondary))
                    .lineLimit(1)

                if savedProgress?.comprehensionPassed == true {
                    Text("Passed ✓")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.onSuccess)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.success))
                        .lineLimit(1)
                }

                if let best = savedProgress?.bestShadowScore, best > 0 {
                    Text("Best: \(best)%")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.onPrimarySoft)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.primarySoft))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)
                Text(exercise.topic)
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)
                    .lineLimit(1)
            }

            HStack(spacing: 12) {
                Button {
                    handlePlayToggle()
                } label: {
                    Image(systemName: isDialoguePlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(palette.onPrimary)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(isDialoguePlaying ? "Stop dialogue" : "Play dialogue")

                VStack(spacing: 6) {
                    ProgressBarView(
                        progress: currentProgress,
                        palette: palette,
                        height: 8
                    )
                    HStack {
                        Text(elapsedLabel)
                        Spacer()
                        Text(durationLabel)
                    }
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.ink2)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))

            if let playbackError = speechService.lastError, !playbackError.isEmpty {
                Text(playbackError)
                    .font(CatFont.bodySm)
                    .foregroundColor(palette.danger)
            }

            Button {
                showTranscript.toggle()
            } label: {
                HStack {
                    Text(showTranscript ? "Hide Transcript" : "Show Transcript")
                        .font(CatFont.labelMd)
                        .foregroundColor(palette.ink2)
                    Spacer()
                    Image(systemName: showTranscript ? "chevron.up" : "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(palette.ink2)
                }
            }
            .buttonStyle(.plain)

            if showTranscript {
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.native)
                        .font(CatFont.bodyMd)
                        .foregroundColor(palette.ink)
                    Text(exercise.trans)
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
            }
        }
        .catCard(palette: palette)
    }

    private var comprehensionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Comprehension Check")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                if let attempts = savedProgress?.attemptsCount, attempts > 0 {
                    Text("\(attempts) \(attempts == 1 ? "attempt" : "attempts")")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink2)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                Text(exercise.q)
                    .font(CatFont.titleMd)
                    .foregroundColor(palette.ink)

                VStack(spacing: 8) {
                    ForEach(Array(exercise.opts.enumerated()), id: \.offset) { idx, opt in
                        let isSelected = selectedOptIdx == idx
                        let bg: Color = isSelected
                            ? (opt.ok ? palette.success : palette.danger)
                            : palette.surface2
                        let fg: Color = isSelected
                            ? (opt.ok ? palette.onSuccess : palette.onDanger)
                            : palette.ink
                        let border: Color = isSelected
                            ? (opt.ok ? palette.success : palette.danger)
                            : palette.line

                        Button {
                            handleSelectOption(idx)
                        } label: {
                            Text(opt.text)
                                .font(CatFont.bodyMd)
                                .foregroundColor(fg)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(bg)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .stroke(border, lineWidth: 1)
                                        )
                                )
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
            .catCard(palette: palette)
        }
    }

    private var shadowingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Shadowing Practice")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Button {
                    didFinishDialogue = false
                    speechService.speak(
                        exercise.shadow,
                        lang: meta.langCode,
                        preset: store.voicePreset,
                        rateOverride: speed,
                        tag: "model-\(episodeId)"
                    )
                    store.showToast("Playing model phrase…")
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "speaker.wave.2.fill").font(.system(size: 13))
                        Text("Model").font(CatFont.labelSm)
                    }
                    .foregroundColor(palette.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(palette.surface))
                    .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            VStack(spacing: 12) {
                Text(exercise.shadow)
                    .font(CatFont.titleLg)
                    .foregroundColor(palette.ink)
                    .multilineTextAlignment(.center)

                Button {
                    handleMicToggle()
                } label: {
                    Image(systemName: recorder.isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 24))
                        .foregroundColor(recorder.isRecording ? palette.onPrimary : palette.onPrimarySoft)
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(recorder.isRecording ? palette.primary : palette.primarySoft))
                        .overlay(Circle().stroke(palette.primary, lineWidth: 1.5))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(recorder.isRecording ? "Stop recording" : "Record shadowing")

                Text(shadowFeedback)
                    .font(CatFont.bodySm)
                    .foregroundColor(palette.ink2)
                    .multilineTextAlignment(.center)

                if let err = shadowError, !err.isEmpty {
                    Text(err)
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

                Button {
                    showTypedFallback.toggle()
                } label: {
                    Text(showTypedFallback ? "Hide typed shadowing check" : "Type shadowing check instead")
                        .font(CatFont.labelSm)
                        .underline()
                        .foregroundColor(palette.primary)
                }
                .buttonStyle(.plain)

                if showTypedFallback {
                    VStack(spacing: 8) {
                        TextField("Type the sentence you heard…", text: $typedShadow)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(palette.surface2)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(palette.line, lineWidth: 1)
                                    )
                            )

                        Button {
                            handleTypedShadowSubmit()
                        } label: {
                            Text("Check Shadowing Match")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(palette.secondary))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity)
            .catCard(palette: palette, padding: 20)
        }
    }

    private func formatTime(_ sec: Double) -> String {
        let safe = max(0, Int(sec.rounded(.down)))
        return String(format: "%d:%02d", safe / 60, safe % 60)
    }

    private func syncSavedEpisodeState() {
        selectedOptIdx = savedProgress?.selectedAnswer
        if let best = savedProgress?.bestShadowScore, best > 0 {
            shadowFeedback = "Saved best match: \(best)% · Tap mic to beat your score"
        } else {
            shadowFeedback = "Tap mic to record and check pronunciation match"
        }
    }

    private func resetEpisodeState() {
        speechService.stop()
        if recorder.isRecording {
            recorder.stop()
        }
        showTranscript = false
        didFinishDialogue = false
        lastDurationSeconds = 0.0
        shadowError = nil
        typedShadow = ""
        syncSavedEpisodeState()
    }

    private func handlePlayToggle() {
        store.haptic(.light)
        if isDialoguePlaying {
            speechService.stop()
            didFinishDialogue = false
            return
        }
        didFinishDialogue = false
        lastDurationSeconds = 0.0
        let started = speechService.speak(
            exercise.speech,
            lang: meta.langCode,
            preset: store.voicePreset,
            rateOverride: speed,
            tag: dialogueTag,
            onComplete: {
                didFinishDialogue = true
            }
        )
        if started {
            if speechService.estimatedDurationSeconds > 0 {
                lastDurationSeconds = speechService.estimatedDurationSeconds
            }
            store.showToast("Playing \(meta.langCode) (\(speed)x)…")
        }
    }

    private func handleSelectOption(_ idx: Int) {
        selectedOptIdx = idx
        guard exercise.opts.indices.contains(idx) else { return }
        let passed = exercise.opts[idx].ok
        let wasAlreadyPassed = savedProgress?.comprehensionPassed ?? false

        if passed {
            store.haptic(.success)
        } else {
            store.haptic(.error)
        }

        let res = store.recordListeningProgress(
            track: store.activeTrack,
            episodeId: episodeId,
            comprehensionPassed: passed,
            selectedAnswer: idx,
            title: exercise.topic
        )

        if passed {
            if let xp = res?.xpDelta, xp > 0 {
                store.showToast("Correct answer! +\(xp) XP")
            } else if !wasAlreadyPassed {
                store.showToast("Correct answer! +20 XP")
            } else {
                store.showToast("Correct answer!")
            }
        }
    }

    private func handleMicToggle() {
        store.haptic(.medium)
        if recorder.isRecording {
            recorder.stop()
            return
        }

        shadowError = nil
        shadowFeedback = "Listening… speak the sentence aloud"
        recorder.start(langCode: meta.langCode) { transcript in
            let cleaned = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else {
                shadowError = "No speech transcript detected. Check microphone and Speech Recognition permissions, or use the typed shadowing check below."
                showTypedFallback = true
                shadowFeedback = "Empty transcript — no score recorded."
                return
            }

            let pct = SRSEngine.evaluatePronunciationMatch(
                expected: exercise.shadow,
                heard: cleaned
            )
            let hadBest = (savedProgress?.bestShadowScore ?? 0) > 0
            shadowError = nil
            shadowFeedback = "Heard: \"\(cleaned)\" · \(pct)% match"
            let res = store.recordListeningProgress(
                track: store.activeTrack,
                episodeId: episodeId,
                shadowScore: pct,
                title: exercise.topic
            )
            if let xp = res?.xpDelta, xp > 0 {
                store.showToast("Shadowing scored \(pct)% · +\(xp) XP")
            } else if !hadBest {
                store.showToast("Shadowing scored \(pct)% · +15 XP")
            } else {
                store.showToast("Shadowing scored \(pct)%")
            }
        }
    }

    private func handleTypedShadowSubmit() {
        let attempt = typedShadow.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !attempt.isEmpty else {
            shadowError = "Type the shadowing phrase before checking."
            return
        }
        let pct = SRSEngine.evaluatePronunciationMatch(
            expected: exercise.shadow,
            heard: attempt
        )
        let hadBest = (savedProgress?.bestShadowScore ?? 0) > 0
        shadowError = nil
        shadowFeedback = "Typed check: \(pct)% match against target phrase"
        store.haptic(pct >= 70 ? .success : .light)
        let res = store.recordListeningProgress(
            track: store.activeTrack,
            episodeId: episodeId,
            shadowScore: pct,
            title: exercise.topic
        )
        if let xp = res?.xpDelta, xp > 0 {
            store.showToast("Typed shadowing: \(pct)% · +\(xp) XP")
        } else if !hadBest {
            store.showToast("Typed shadowing: \(pct)% · +15 XP")
        } else {
            store.showToast("Typed shadowing: \(pct)%")
        }
    }
}
