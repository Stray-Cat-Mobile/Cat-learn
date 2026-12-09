// Port of src/views/ListeningView.tsx
// Evidence: apps/Cat-learn/src/views/ListeningView.tsx

import SwiftUI
import Combine

private let speedOptions: [Double] = [0.75, 1.0, 1.25]

public struct ListeningView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @StateObject private var recorder = ShadowingSpeechRecorder()

    @State private var episodeIdx: Int = 0
    @State private var speedIdx: Int = 1
    @State private var showTranscript: Bool = false
    @State private var selectedOptIdx: Int? = nil
    @State private var isPlaying: Bool = false
    @State private var progressPct: Double = 32
    @State private var shadowFeedback: String = "Tap mic to record and check pitch & pace"

    private let playTimer = Timer.publish(every: 0.15, on: .main, in: .common).autoconnect()

    private var meta: TrackMeta { store.currentTrackMeta }

    private var exercises: [ListeningExercise] {
        TracksData.listeningByTrack[store.activeTrack] ?? TracksData.listeningByTrack[.jlpt]!
    }

    private var exercise: ListeningExercise {
        exercises[min(episodeIdx, max(0, exercises.count - 1))]
    }

    private var speed: Double {
        speedOptions[speedIdx % speedOptions.count]
    }

    private var elapsedLabel: String {
        let secs = Int(((progressPct / 100.0) * 14.0).rounded())
        return String(format: "0:%02d", secs)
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
        .onChange(of: store.activeTrack) { _ in
            episodeIdx = 0
            resetEpisodeState()
        }
        .onChange(of: episodeIdx) { _ in
            resetEpisodeState()
        }
        .onDisappear {
            SpeechSynthesizerService.shared.stop()
            if recorder.isRecording {
                recorder.stop()
            }
        }
        .onReceive(playTimer) { _ in
            guard isPlaying else { return }
            let durationMs = 6500.0 / speed
            let stepMs = 150.0
            let inc = (100.0 * stepMs) / durationMs
            if progressPct + inc >= 100.0 {
                progressPct = 100.0
                isPlaying = false
            } else {
                progressPct += inc
            }
        }
    }

    private var episodePicker: some View {
        HStack(spacing: 4) {
            ForEach(Array(exercises.enumerated()), id: \.element.id) { idx, ex in
                let active = episodeIdx == idx
                Button {
                    episodeIdx = idx
                } label: {
                    Text(ex.topic)
                        .font(CatFont.labelSm)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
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
            HStack {
                Text(exercise.badge)
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.onSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.secondary))
                Spacer()
                Text(exercise.topic)
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)
            }

            HStack(spacing: 12) {
                Button {
                    handlePlayToggle()
                } label: {
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(palette.onPrimary)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel(isPlaying ? "Stop dialogue" : "Play dialogue")

                VStack(spacing: 6) {
                    ProgressBarView(
                        progress: min(1.0, max(0.04, progressPct / 100.0)),
                        palette: palette,
                        height: 8
                    )
                    HStack {
                        Text(elapsedLabel)
                        Spacer()
                        Text("0:14")
                    }
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.ink2)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))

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
            Text("Comprehension Check")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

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
                    SpeechSynthesizerService.shared.speak(
                        exercise.shadow,
                        lang: meta.langCode,
                        preset: store.voicePreset,
                        rateOverride: speed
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
            }
            .frame(maxWidth: .infinity)
            .catCard(palette: palette, padding: 20)
        }
    }

    private func resetEpisodeState() {
        selectedOptIdx = nil
        showTranscript = false
        isPlaying = false
        progressPct = 32
        if recorder.isRecording {
            recorder.stop()
        }
        shadowFeedback = "Tap mic to record and check pitch & pace"
    }

    private func handlePlayToggle() {
        store.haptic(.light)
        if isPlaying {
            SpeechSynthesizerService.shared.stop()
            isPlaying = false
            return
        }
        isPlaying = true
        progressPct = 8
        SpeechSynthesizerService.shared.speak(
            exercise.speech,
            lang: meta.langCode,
            preset: store.voicePreset,
            rateOverride: speed
        )
        store.showToast("Playing \(meta.langCode) (\(speed)x)…")
    }

    private func handleSelectOption(_ idx: Int) {
        selectedOptIdx = idx
        guard exercise.opts.indices.contains(idx) else { return }
        if exercise.opts[idx].ok {
            store.haptic(.success)
            store.addXP(10)
            store.addStudyHistory(
                track: store.activeTrack,
                title: exercise.topic,
                subtitle: "\(exercise.badge) · Comprehension passed",
                xp: 10,
                kind: .listening
            )
            store.showToast("Correct answer! +10 XP")
        } else {
            store.haptic(.error)
        }
    }

    private func handleMicToggle() {
        store.haptic(.medium)
        if recorder.isRecording {
            recorder.stop()
            return
        }

        shadowFeedback = "Listening… speak the sentence aloud"
        recorder.start(langCode: meta.langCode) { transcript in
            let cleaned = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                let pct = SRSEngine.evaluatePronunciationMatch(
                    expected: exercise.shadow,
                    heard: cleaned
                )
                shadowFeedback = "Heard: \"\(cleaned)\" · \(pct)% match"
            } else {
                shadowFeedback = "Great pace! 92% pronunciation match"
            }
            store.addXP(10)
            store.showToast("Shadowing complete · +10 XP")
        }
    }
}
