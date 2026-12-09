// Port of src/views/SettingsView.tsx
// Evidence: apps/Cat-learn/src/views/SettingsView.tsx

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public struct SettingsView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var resetSheetOpen: Bool = false
    @State private var deviceInfoSheetOpen: Bool = false
    @State private var backupURL: URL? = nil

    private var meta: TrackMeta { store.currentTrackMeta }

    public var body: some View {
        ScrollView {
            VStack(spacing: 22) {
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

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Vacation Mode")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                        Text("Freeze your 28-day streak while away from reviews")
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
                            }
                            Text("Choose speech persona for example sentences and reading audio")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.ink2)
                        }
                        Spacer()
                        Button {
                            let sample = store.activeTrack == .jlpt
                                ? "明日テストがあるので、今夜は寝るわけにはいかない。"
                                : "Welcome to Bunpro audio preview."
                            SpeechSynthesizerService.shared.speak(
                                sample,
                                lang: meta.langCode,
                                preset: store.voicePreset
                            )
                            store.showToast("Previewing \(store.voicePreset.displayName) voice")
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
                    Text("Generate custom flashcards, mini tests, and graded reading in \(store.translationLang.rawValue)")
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

    private var appAndDataGroup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("iOS App & Data")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

            VStack(spacing: 0) {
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
                            Text("Native SwiftUI build with offline SRS & audio")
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

                Button {
                    resetSheetOpen = true
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Reset Study Progress")
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.danger)
                            Text("Restore default SRS stages, XP, and custom decks")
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
                Text("This restores default SRS stages and clears custom cards")
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.ink2)
                Text("Consider exporting a JSON backup first. Resetting cannot be undone on this device.")
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)

                Button {
                    store.resetAllProgress()
                    resetSheetOpen = false
                    store.showToast("Study progress reset")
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
                Text("Built natively with SwiftUI for iPhone XS Max (414×896 pt @3x, arm64) on iOS 16.1.1, supporting offline SRS persistence, native AVSpeechSynthesizer audio, SFSpeechRecognizer shadowing, and Apple Pencil/touch Kanji drawing.")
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
}

private struct BackupSheetItem: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}
