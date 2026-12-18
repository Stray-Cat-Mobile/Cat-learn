// Port of src/views/SettingsView.tsx
// Evidence: apps/Cat-learn/src/views/SettingsView.tsx

import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

private let geminiModels = ["gemini-2.5-flash", "gemini-2.5-pro", "gemini-2.0-flash"]
private let elevenLabsModels: [(id: String, label: String)] = [
    ("eleven_multilingual_v2", "Multilingual v2 (JP / EN / ZH / KO)"),
    ("eleven_flash_v2_5", "Flash v2.5 (Fast Low-Latency)"),
    ("eleven_turbo_v2_5", "Turbo v2.5 (Balanced)"),
]

private struct BackupImportFeedback {
    let ok: Bool
    let message: String
}

public struct SettingsView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var resetSheetOpen: Bool = false
    @State private var deviceInfoSheetOpen: Bool = false
    @State private var backupURL: URL? = nil
    @State private var importerOpen: Bool = false
    @State private var importingBackup: Bool = false
    @State private var importFeedback: BackupImportFeedback? = nil

    @State private var checkingHealth: Bool = false
    @State private var syncingServer: Bool = false
    @State private var pullingServer: Bool = false
    @State private var pushingServer: Bool = false
    @State private var refreshingCurriculum: Bool = false

    @State private var showGeminiKey: Bool = false
    @State private var showElevenKey: Bool = false
    @State private var showAPIAuthToken: Bool = false
    @State private var testingEleven: Bool = false

    private var meta: TrackMeta { store.currentTrackMeta }
    private var hasGeminiKey: Bool {
        !store.geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private var hasElevenKey: Bool {
        !store.elevenLabsAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private var hasServerURL: Bool {
        !store.aiServerURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private var isSyncBusy: Bool {
        checkingHealth || syncingServer || pullingServer || pushingServer || refreshingCurriculum
    }

    private var syncBadgeLabel: String {
        switch store.syncStatus {
        case .synced:
            if store.lastHealthResult?.db == "mongodb" {
                return "Synced (MongoDB)"
            }
            return hasServerURL ? "Synced" : "Synced (SQLite)"
        case .syncing: return "Syncing…"
        case .loading: return "Loading…"
        case .offline:
            if let health = store.lastHealthResult, health.ok, health.db == "disconnected" {
                return "MongoDB Disconnected"
            }
            return hasServerURL ? "Server Offline" : "Local SQLite"
        }
    }

    private var curriculumSourceLabel: String {
        switch store.curriculumSource {
        case "mongodb": return "MongoDB"
        case "fallback": return "Server Fallback"
        case "cached": return "Cached Offline"
        default: return "Bundled Local"
        }
    }

    private var syncBadgeBg: Color {
        switch store.syncStatus {
        case .synced: return palette.success
        case .syncing, .loading: return palette.primarySoft
        case .offline: return hasServerURL ? palette.warning : palette.surface2
        }
    }

    private var syncBadgeFg: Color {
        switch store.syncStatus {
        case .synced: return palette.onSuccess
        case .syncing, .loading: return palette.onPrimarySoft
        case .offline: return hasServerURL ? palette.onWarning : palette.onSurface2
        }
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                apiKeysGroup
                srsAndStudyGroup
                audioAndDisplayGroup
                aiStudioGroup
                appAndDataGroup
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            MainAppBarView(title: "Settings", store: store, palette: palette)
        }
        .sheet(isPresented: $resetSheetOpen) {
            resetConfirmationSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $deviceInfoSheetOpen) {
            nativeAppInfoSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: Binding(
            get: { backupURL.map { BackupSheetItem(url: $0) } },
            set: { item in backupURL = item?.url }
        )) { item in
            #if canImport(UIKit)
            ActivityShareSheet(activityItems: [item.url])
            #else
            Text(item.url.lastPathComponent)
            #endif
        }
        .fileImporter(
            isPresented: $importerOpen,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleFileImportResult(result)
        }
    }

    private var apiKeysGroup: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("API Keys (Gemini & ElevenLabs)")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Text("Saved locally")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.onSurface2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(palette.surface2))
            }

            // Google Gemini API Card
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(palette.primarySoft).frame(width: 36, height: 36)
                        Image(systemName: "sparkles").font(.system(size: 16)).foregroundColor(palette.onPrimarySoft)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Google Gemini API")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                        Text("Powers AI Tutor chat & lesson generator")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                    }
                    Spacer()
                    let geminiActive = hasGeminiKey || store.serverGeminiConfigured
                    Text(hasGeminiKey ? "Key Set" : (store.serverGeminiConfigured ? "Server Gemini" : "Not Set"))
                        .font(CatFont.labelSm)
                        .foregroundColor(geminiActive ? palette.onSuccess : palette.onSurface2)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(geminiActive ? palette.success : palette.surface2))
                }

                apiSecretField(
                    label: "Gemini API Key",
                    placeholder: "AIza...",
                    text: $store.geminiAPIKey,
                    revealed: $showGeminiKey
                )

                VStack(alignment: .leading, spacing: 5) {
                    Text("Gemini Model")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                    Menu {
                        ForEach(geminiModels, id: \.self) { m in
                            Button {
                                store.geminiModel = m
                                store.showToast("Gemini model: \(m)")
                            } label: {
                                if store.geminiModel == m {
                                    Label(m, systemImage: "checkmark")
                                } else {
                                    Text(m)
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(store.geminiModel.isEmpty ? "gemini-2.5-flash" : store.geminiModel)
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

                apiTextField(
                    label: "Custom Server URL (Optional Remote Sync)",
                    placeholder: "http://localhost:3000",
                    text: $store.aiServerURL
                )

                HStack(spacing: 8) {
                    Button {
                        store.geminiAPIKey = store.geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.showToast(hasGeminiKey ? "Gemini API key saved" : "Using offline study guide")
                    } label: {
                        Text("Save Gemini")
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    if hasGeminiKey {
                        Button {
                            store.geminiAPIKey = ""
                            store.showToast("Gemini API key cleared")
                        } label: {
                            Text("Clear")
                                .font(CatFont.labelMd)
                                .foregroundColor(palette.ink2)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
            .catCard(palette: palette)

            // ElevenLabs (11Labs) API Card
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(palette.secondary).frame(width: 36, height: 36)
                        Image(systemName: "waveform").font(.system(size: 16)).foregroundColor(palette.onSecondary)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ElevenLabs (11Labs) API")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                        Text("Neural voice synthesis for example sentences")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                    }
                    Spacer()
                    Text(hasElevenKey ? "11Labs Active" : "Built-in")
                        .font(CatFont.labelSm)
                        .foregroundColor(hasElevenKey ? palette.onSuccess : palette.onSurface2)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(hasElevenKey ? palette.success : palette.surface2))
                }

                apiSecretField(
                    label: "ElevenLabs API Key",
                    placeholder: "sk_...",
                    text: $store.elevenLabsAPIKey,
                    revealed: $showElevenKey
                )

                apiTextField(
                    label: "Voice ID (Optional — leave blank for preset voice)",
                    placeholder: "EXAVITQu4vr4xnSDxMaL",
                    text: $store.elevenLabsVoiceId
                )

                VStack(alignment: .leading, spacing: 5) {
                    Text("11Labs Model")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                    Menu {
                        ForEach(elevenLabsModels, id: \.id) { m in
                            Button {
                                store.elevenLabsModel = m.id
                                store.showToast("11Labs model: \(m.id)")
                            } label: {
                                if store.elevenLabsModel == m.id {
                                    Label(m.label, systemImage: "checkmark")
                                } else {
                                    Text(m.label)
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(elevenLabsModels.first(where: { $0.id == store.elevenLabsModel })?.label ?? store.elevenLabsModel)
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink)
                                .lineLimit(1)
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

                HStack(spacing: 8) {
                    Button {
                        store.elevenLabsAPIKey = store.elevenLabsAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.elevenLabsVoiceId = store.elevenLabsVoiceId.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.showToast(hasElevenKey ? "ElevenLabs (11Labs) API saved" : "Using built-in voice")
                    } label: {
                        Text("Save 11Labs")
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        Task { await handleTestElevenLabs() }
                    } label: {
                        Text(testingEleven ? "Testing…" : "Test Voice")
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.onSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(palette.secondary))
                    }
                    .disabled(testingEleven)
                    .opacity(testingEleven ? 0.6 : 1.0)
                    .buttonStyle(PressScaleButtonStyle())

                    if hasElevenKey {
                        Button {
                            store.elevenLabsAPIKey = ""
                            store.elevenLabsVoiceId = ""
                            store.showToast("ElevenLabs API key cleared")
                        } label: {
                            Text("Clear")
                                .font(CatFont.labelMd)
                                .foregroundColor(palette.ink2)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
            .catCard(palette: palette)
        }
    }

    private func apiSecretField(
        label: String,
        placeholder: String,
        text: Binding<String>,
        revealed: Binding<Bool>
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
            HStack(spacing: 8) {
                Group {
                    if revealed.wrappedValue {
                        TextField(placeholder, text: text)
                    } else {
                        SecureField(placeholder, text: text)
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
                    revealed.wrappedValue.toggle()
                } label: {
                    Image(systemName: revealed.wrappedValue ? "eye.slash" : "eye")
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
                .accessibilityLabel(revealed.wrappedValue ? "Hide \(label)" : "Show \(label)")
            }
        }
    }

    private func apiTextField(
        label: String,
        placeholder: String,
        text: Binding<String>
    ) -> some View {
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

    private var srsAndStudyGroup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SRS & Study")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

            VStack(spacing: 0) {
                Button {
                    cycleMultiplier()
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("SRS Interval Multiplier")
                                    .font(CatFont.titleMd)
                                    .foregroundColor(palette.ink)
                                Text(store.srsMultiplier.badgeLabel)
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onPrimarySoft)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(palette.primarySoft))
                            }
                            Text("Tap to adjust timing intervals for review stages 1 through 10")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.ink2)
                    }
                    .padding(16)
                }
                .buttonStyle(.plain)

                rowDivider

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Daily XP Goal")
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.ink)
                            Text("Today: \(store.xpToday) / \(store.dailyXpGoal) XP · \(store.streakFreezes) Streak Freezes")
                                .font(CatFont.bodySm)
                                .monospacedDigit()
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Text("\(store.dailyXpGoal) XP")
                            .font(CatFont.labelSm)
                            .monospacedDigit()
                            .foregroundColor(palette.onPrimarySoft)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(palette.primarySoft))
                    }

                    HStack(spacing: 8) {
                        ForEach([30, 50, 100, 150], id: \.self) { goal in
                            let selected = store.dailyXpGoal == goal
                            Button {
                                store.setDailyXpGoal(goal)
                                store.showToast("Daily XP goal set to \(goal) XP")
                            } label: {
                                Text("\(goal) XP")
                                    .font(CatFont.labelSm)
                                    .monospacedDigit()
                                    .foregroundColor(selected ? palette.onPrimary : palette.ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(selected ? palette.primary : palette.surface2)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(selected ? palette.primary : palette.line, lineWidth: 1)
                                            )
                                    )
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                }
                .padding(16)

                rowDivider

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Vacation Mode")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                        Text("Freeze your \(store.streakDays)-day streak while away from reviews")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.vacationMode },
                        set: { next in
                            store.setVacationMode(next)
                            store.showToast(next ? "Vacation Mode enabled — streak frozen" : "Vacation Mode disabled")
                        }
                    ))
                    .labelsHidden()
                    .tint(palette.success)
                }
                .padding(16)

                rowDivider

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("iOS Haptic Feedback")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                        Text("Subtle tactile response on card flips, grading, and navigation")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.hapticsEnabled },
                        set: { next in
                            store.setHapticsEnabled(next)
                            store.showToast(next ? "Haptic feedback enabled" : "Haptic feedback off")
                        }
                    ))
                    .labelsHidden()
                    .tint(palette.success)
                }
                .padding(16)
            }
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
        }
    }

    private var audioAndDisplayGroup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Audio & Display")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("Native Audio Voice")
                                    .font(CatFont.titleMd)
                                    .foregroundColor(palette.ink)
                                Text(store.voicePreset.displayName)
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onSurface2)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(palette.surface2))
                                if hasElevenKey {
                                    Text("11Labs")
                                        .font(CatFont.labelSm)
                                        .foregroundColor(palette.onSecondary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(palette.secondary))
                                }
                            }
                            Text("Choose speech persona for example sentences and reading audio")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Button {
                            let sample = SpeechSynthesizerService.previewSampleText(for: store.activeTrack)
                            SpeechSynthesizerService.shared.speak(
                                sample,
                                lang: meta.langCode,
                                preset: store.voicePreset
                            )
                            store.showToast(
                                hasElevenKey
                                    ? "Previewing \(store.voicePreset.displayName) (11Labs)"
                                    : "Previewing \(store.voicePreset.displayName) voice"
                            )
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: 15))
                                .foregroundColor(palette.onSurface2)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(palette.surface2))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityLabel("Test voice preset")
                    }

                    Menu {
                        ForEach(VoicePreset.allCases) { preset in
                            Button {
                                store.setVoicePreset(preset)
                                store.showToast("Voice preset: \(preset.displayName)")
                            } label: {
                                if store.voicePreset == preset {
                                    Label(preset.detailedLabel, systemImage: "checkmark")
                                } else {
                                    Text(preset.detailedLabel)
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(store.voicePreset.detailedLabel)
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
                .padding(16)

                rowDivider

                Button {
                    cycleTranslationLang()
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("Translation Language")
                                    .font(CatFont.titleMd)
                                    .foregroundColor(palette.ink)
                                Text(store.translationLang.rawValue)
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onSurface2)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(palette.surface2))
                            }
                            Text("Primary glosses and AI grammar explanations language")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.ink2)
                    }
                    .padding(16)
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    let next = !store.furiganaOn
                    store.setFuriganaOn(next)
                    store.showToast(next ? "Furigana Display: Always Show" : "Furigana Display: Off")
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("Furigana Display")
                                    .font(CatFont.titleMd)
                                    .foregroundColor(palette.ink)
                                Text(store.furiganaOn ? "Always Show" : "Hidden")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onPrimarySoft)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(palette.primarySoft))
                            }
                            Text("Show reading guides above kanji compounds")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.ink2)
                    }
                    .padding(16)
                }
                .buttonStyle(.plain)

                rowDivider

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Dark Mode")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                        Text("Use dark theme for late night study sessions")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.darkMode },
                        set: { next in
                            store.setDarkMode(next)
                            store.showToast(next ? "Dark Mode enabled" : "Light Mode enabled")
                        }
                    ))
                    .labelsHidden()
                    .tint(palette.success)
                }
                .padding(16)
            }
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
        }
    }

    private var aiStudioGroup: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("AI Tutor & Generator")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Spacer()
                Button {
                    store.navigate(to: .aiStudio)
                } label: {
                    Text("Open AI Tutor")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.onPrimarySoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(palette.primarySoft))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(palette.primarySoft).frame(width: 40, height: 40)
                    Image(systemName: "sparkles").font(.system(size: 18)).foregroundColor(palette.onPrimarySoft)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("AI Lesson Studio")
                        .font(CatFont.titleMd)
                        .foregroundColor(palette.ink)
                    Text("Generate custom flashcards, mini tests, and graded reading in \(translationLangLabel)")
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                }
                Spacer()
                Button {
                    store.navigate(to: .aiStudio)
                } label: {
                    Text("Launch")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.onPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .catCard(palette: palette)
        }
    }

    private var translationLangLabel: String {
        store.translationLang.rawValue
    }

    private var appAndDataGroup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Database, Sync & Backup")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

            VStack(spacing: 0) {
                // Local SQLite Database & Optional Remote Server Sync
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Local SQLite Database (Active)")
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.ink)
                            Text("Active profile: \(store.learnerName) (\(store.activeProfileId))")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                            Text(store.localDatabaseSummary)
                                .font(CatFont.labelSm)
                                .monospacedDigit()
                                .foregroundColor(palette.primary)
                        }
                        Spacer()
                        Text(syncBadgeLabel)
                            .font(CatFont.labelSm)
                            .foregroundColor(syncBadgeFg)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(syncBadgeBg))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Button {
                            if store.loadLocalSampleData() {
                                store.showToast("Loaded local sample study data")
                            } else {
                                store.showToast("Could not load sample data")
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "tray.and.arrow.down.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                Text("Load Sample Local Data")
                                    .font(CatFont.labelMd)
                            }
                            .foregroundColor(palette.onPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(palette.primary))
                        }
                        .buttonStyle(PressScaleButtonStyle())

                        Text("Populates local due reviews, flashcards, quizzes, news, and history in SQLite — works offline with no remote server.")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Cloud Sync (MongoDB)")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.ink2)
                            Spacer()
                            if let syncedAt = store.lastSyncedAt, !syncedAt.isEmpty {
                                Text("Last sync: \(String(syncedAt.prefix(19)).replacingOccurrences(of: "T", with: " "))")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.ink2)
                            }
                        }

                        apiTextField(
                            label: "Server URL",
                            placeholder: "http://localhost:3000",
                            text: $store.aiServerURL
                        )

                        apiSecretField(
                            label: "Server API Token (Optional)",
                            placeholder: "Bearer token",
                            text: $store.apiAuthToken,
                            revealed: $showAPIAuthToken
                        )

                        Toggle(isOn: $store.autoSyncEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Auto-Sync on Launch & Updates")
                                    .font(CatFont.bodySm)
                                    .foregroundColor(palette.ink)
                                Text("Automatically pulls/pushes profile and curriculum when Server URL is set")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.ink2)
                            }
                        }
                        .tint(palette.success)

                        HStack(spacing: 8) {
                            Button {
                                Task { await handleSyncNow() }
                            } label: {
                                Text(syncingServer ? "Syncing…" : "Sync Now")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(Capsule().fill(palette.primary))
                            }
                            .disabled(isSyncBusy)
                            .opacity(isSyncBusy ? 0.6 : 1.0)
                            .buttonStyle(PressScaleButtonStyle())

                            Button {
                                Task { await handlePullFromServer() }
                            } label: {
                                Text(pullingServer ? "Pulling…" : "Pull")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onPrimarySoft)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(Capsule().fill(palette.primarySoft))
                            }
                            .disabled(isSyncBusy)
                            .opacity(isSyncBusy ? 0.6 : 1.0)
                            .buttonStyle(PressScaleButtonStyle())

                            Button {
                                Task { await handlePushToServer() }
                            } label: {
                                Text(pushingServer ? "Pushing…" : "Push")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(Capsule().fill(palette.surface))
                                    .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                            }
                            .disabled(isSyncBusy)
                            .opacity(isSyncBusy ? 0.6 : 1.0)
                            .buttonStyle(PressScaleButtonStyle())
                        }

                        HStack(spacing: 8) {
                            Button {
                                Task { await handleCheckHealth() }
                            } label: {
                                Text(checkingHealth ? "Checking…" : "Check Health")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.ink)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(palette.surface))
                                    .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                            }
                            .disabled(isSyncBusy)
                            .opacity(isSyncBusy ? 0.6 : 1.0)
                            .buttonStyle(PressScaleButtonStyle())

                            Button {
                                Task { await handleRefreshCurriculum() }
                            } label: {
                                Text((refreshingCurriculum || store.isSyncingCurriculum) ? "Refreshing…" : "Refresh Curriculum")
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.onSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(palette.secondary))
                            }
                            .disabled(isSyncBusy)
                            .opacity(isSyncBusy ? 0.6 : 1.0)
                            .buttonStyle(PressScaleButtonStyle())
                        }

                        HStack(spacing: 6) {
                            Image(systemName: "books.vertical.fill")
                                .font(.system(size: 12))
                                .foregroundColor(palette.primary)
                            Text("Curriculum: \(curriculumSourceLabel) · \(store.curriculumGrammarCount) grammar pts")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.ink2)
                            if let updatedAt = store.curriculumUpdatedAt, !updatedAt.isEmpty {
                                Spacer()
                                Text(String(updatedAt.prefix(10)))
                                    .font(CatFont.labelSm)
                                    .foregroundColor(palette.ink2)
                            }
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(palette.surface2)
                    )

                    if let health = store.lastHealthResult {
                        let isDbConnected = health.ok && health.db != "disconnected"
                        let statusText: String = {
                            if isDbConnected {
                                let currInfo = health.curriculumCount.map { " · \($0) curriculum" } ?? ""
                                let gemInfo = health.geminiConfigured == true ? " · Gemini Ready" : ""
                                return "Connected (\(health.db ?? "mongodb") · \(health.profileCount ?? store.profiles.count) profiles\(currInfo)\(gemInfo))"
                            } else if health.ok {
                                return health.errorMessage ?? "Server reachable, MongoDB disconnected"
                            } else {
                                return health.errorMessage ?? "Server unreachable"
                            }
                        }()
                        Text(statusText)
                            .font(CatFont.bodySm)
                            .foregroundColor(isDbConnected ? palette.ink : palette.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isDbConnected ? palette.success.opacity(0.15) : palette.danger.opacity(0.12))
                            )
                    } else if let syncErr = store.lastSyncError, !syncErr.isEmpty {
                        Text(syncErr)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(palette.danger.opacity(0.12))
                            )
                    }
                }
                .padding(16)

                rowDivider

                Button {
                    deviceInfoSheetOpen = true
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(palette.primary).frame(width: 40, height: 40)
                            Image(systemName: "iphone").font(.system(size: 18)).foregroundColor(palette.onPrimary)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("iPhone XS Max · iOS 16.1.1")
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.ink)
                            Text("Native SwiftUI build with offline SQLite & audio")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.ink2)
                    }
                    .padding(16)
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    handleExportProgress()
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Export Study Backup")
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.ink)
                            Text("Download your SRS progress, custom cards, and history as JSON")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 17))
                            .foregroundColor(palette.ink2)
                    }
                    .padding(16)
                }
                .buttonStyle(.plain)

                rowDivider

                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        importerOpen = true
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(importingBackup ? "Importing Backup…" : "Import Study Backup")
                                    .font(CatFont.titleMd)
                                    .foregroundColor(palette.ink)
                                Text("Restore SRS progress, custom decks, and history from a JSON file")
                                    .font(CatFont.bodySm)
                                    .foregroundColor(palette.ink2)
                            }
                            Spacer()
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 17))
                                .foregroundColor(palette.ink2)
                        }
                    }
                    .disabled(importingBackup)
                    .buttonStyle(.plain)

                    if let feedback = importFeedback {
                        Text(feedback.message)
                            .font(CatFont.bodySm)
                            .foregroundColor(feedback.ok ? palette.ink : palette.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(feedback.ok ? palette.success.opacity(0.15) : palette.danger.opacity(0.12))
                            )
                    }
                }
                .padding(16)

                rowDivider

                Button {
                    resetSheetOpen = true
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reset Study Progress")
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.danger)
                            Text("Reset XP, streak, SRS stages, history, and preferences to zero")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 17))
                            .foregroundColor(palette.danger)
                    }
                    .padding(16)
                }
                .buttonStyle(.plain)
            }
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
        }
    }

    private var rowDivider: some View {
        Rectangle().fill(palette.line).frame(height: 1)
    }

    private var resetConfirmationSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("Clears all XP, streak, SRS stages, history, saved items, and preferences")
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.ink2)
                Text("All study progress, custom cards, and preferences will reset to zero/defaults. Your Gemini & ElevenLabs API keys stay preserved.")
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)

                Button {
                    store.resetAllProgress()
                    importFeedback = nil
                    resetSheetOpen = false
                    store.showToast("All study data reset to zero")
                } label: {
                    Text("Reset Everything")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onDanger)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.danger))
                }
                .buttonStyle(PressScaleButtonStyle())

                Button {
                    resetSheetOpen = false
                } label: {
                    Text("Cancel")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())

                Spacer()
            }
            .padding(16)
            .background(palette.surface.ignoresSafeArea())
            .navigationTitle("Reset Study Progress?")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var nativeAppInfoSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Cat Learn Native iOS")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Text("Built natively with SwiftUI for iPhone XS Max (414×896 pt @3x, arm64) on iOS 16.1.1, supporting offline SQLite SRS persistence, native AVSpeechSynthesizer audio, ElevenLabs neural voices, Gemini AI Tutor, SFSpeechRecognizer shadowing, and Apple Pencil/touch Kanji drawing.")
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)
                Spacer()
            }
            .padding(16)
            .background(palette.surface.ignoresSafeArea())
            .navigationTitle("Device Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Got It") {
                        deviceInfoSheetOpen = false
                    }
                }
            }
        }
    }

    @MainActor
    private func handleTestElevenLabs() async {
        let key = store.elevenLabsAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            store.showToast("Enter your ElevenLabs API key first")
            return
        }
        testingEleven = true
        let sample = SpeechSynthesizerService.previewSampleText(for: store.activeTrack)
        let result = await SpeechSynthesizerService.shared.testElevenLabs(
            text: sample,
            preset: store.voicePreset,
            apiKey: key,
            voiceId: store.elevenLabsVoiceId,
            model: store.elevenLabsModel
        )
        testingEleven = false
        switch result {
        case .success:
            store.showToast("Playing ElevenLabs voice preview")
        case .failure(let err):
            store.showToast("11Labs error: \(err.localizedDescription)")
        }
    }

    @MainActor
    private func handleCheckHealth() async {
        checkingHealth = true
        let ok = await store.checkBackendHealth()
        checkingHealth = false
        if ok {
            store.showToast("Backend & MongoDB healthy")
        } else {
            store.showToast(store.lastSyncError ?? "Backend unreachable")
        }
    }

    @MainActor
    private func handleSyncNow() async {
        syncingServer = true
        let ok = await store.syncWithServer()
        syncingServer = false
        if ok {
            store.showToast("Synced progress & curriculum")
        } else {
            store.showToast(store.lastSyncError ?? "Server sync failed")
        }
    }

    @MainActor
    private func handlePullFromServer() async {
        pullingServer = true
        let ok = await store.pullFromServer()
        pullingServer = false
        if ok {
            store.showToast("Pulled progress from MongoDB")
        } else {
            store.showToast(store.lastSyncError ?? "Pull failed")
        }
    }

    @MainActor
    private func handlePushToServer() async {
        pushingServer = true
        let ok = await store.pushToServer()
        pushingServer = false
        if ok {
            store.showToast("Pushed progress to MongoDB")
        } else {
            store.showToast(store.lastSyncError ?? "Push failed")
        }
    }

    @MainActor
    private func handleRefreshCurriculum() async {
        refreshingCurriculum = true
        let ok = await store.fetchCurriculumFromServer()
        refreshingCurriculum = false
        if ok {
            store.showToast("Curriculum synced (\(store.curriculumGrammarCount) pts)")
        } else {
            store.showToast(store.lastSyncError ?? "Curriculum refresh failed")
        }
    }

    private func cycleMultiplier() {
        let all = SRSMultiplier.allCases
        let idx = all.firstIndex(of: store.srsMultiplier) ?? 1
        let next = all[(idx + 1) % all.count]
        store.setSRSMultiplier(next)
        store.showToast("SRS Interval set to \(next.rawValue)")
    }

    private func cycleTranslationLang() {
        let all = TranslationLang.allCases
        let idx = all.firstIndex(of: store.translationLang) ?? 0
        let next = all[(idx + 1) % all.count]
        store.setTranslationLang(next)
        store.showToast("Translation language: \(next.rawValue)")
    }

    private func handleExportProgress() {
        if let url = store.writeBackupFileURL() {
            backupURL = url
            store.showToast("Study progress exported (JSON)")
        } else {
            store.showToast("Could not export backup")
        }
    }

    private func handleFileImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let err):
            importFeedback = BackupImportFeedback(ok: false, message: err.localizedDescription)
            store.showToast("Import canceled or failed")
        case .success(let urls):
            guard let url = urls.first else { return }
            importingBackup = true
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    url.stopAccessingSecurityScopedResource()
                }
                importingBackup = false
            }
            do {
                let data = try Data(contentsOf: url)
                guard let raw = String(data: data, encoding: .utf8) else {
                    importFeedback = BackupImportFeedback(ok: false, message: "Could not decode file as UTF-8 JSON.")
                    store.showToast("Invalid JSON file")
                    return
                }
                let res = store.importProgressJSON(raw)
                if res.ok {
                    importFeedback = BackupImportFeedback(
                        ok: true,
                        message: "Imported \"\(url.lastPathComponent)\" into SQLite successfully."
                    )
                    store.showToast("Study progress imported")
                } else {
                    let msg = res.error ?? "Failed to import backup."
                    importFeedback = BackupImportFeedback(ok: false, message: msg)
                    store.showToast(msg)
                }
            } catch {
                importFeedback = BackupImportFeedback(ok: false, message: error.localizedDescription)
                store.showToast("Could not read JSON file")
            }
        }
    }
}

private struct BackupSheetItem: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}
