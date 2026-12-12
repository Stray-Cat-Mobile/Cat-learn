// Port of src/views/GrammarPointView.tsx
// Evidence: apps/Cat-learn/src/views/GrammarPointView.tsx

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public struct GrammarPointView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var showShareSheet = false

    private var gp: GrammarPointItem { store.selectedGrammar }
    private var meta: TrackMeta { TracksData.trackMeta[gp.track] ?? store.currentTrackMeta }
    private var isSaved: Bool { store.savedGrammarIds.contains(gp.id) }
    private var progressEntry: GrammarProgressEntry? { store.grammarProgress[gp.id] }
    private var correctCount: Int { progressEntry?.correctCount ?? gp.correctCount ?? 0 }
    private var isLocked: Bool { !store.isGrammarUnlocked(gp) }
    private var currentLevelForPointTrack: String { store.currentLevel(for: gp.track) }

    private var dueDisplay: String {
        if store.vacationMode { return "Paused (Vacation Mode)" }
        let dueAt = progressEntry?.dueAt ?? gp.dueAt
        let nextLabel = progressEntry?.nextDueLabel
        guard let dueAt = dueAt, !dueAt.isEmpty else {
            return gp.status == .mastered ? "Scheduled" : "Due now"
        }
        if SRSEngine.isItemDue(dueAt: dueAt, now: Date(), vacationMode: false) {
            return "Due now"
        }
        guard let dueDate = SRSEngine.parseISO8601(dueAt) else {
            return nextLabel ?? "Scheduled"
        }
        let diffSec = dueDate.timeIntervalSince(Date())
        let mins = max(1, Int((diffSec / 60.0).rounded()))
        let formatted: String
        if mins < 60 {
            formatted = "In \(mins)m"
        } else {
            let hours = Int((diffSec / 3600.0).rounded())
            if hours < 24 {
                formatted = "In \(hours)h"
            } else {
                let days = ((diffSec / 86400.0) * 10.0).rounded() / 10.0
                formatted = days.truncatingRemainder(dividingBy: 1.0) == 0.0
                    ? "In \(Int(days))d"
                    : String(format: "In %.1fd", days)
            }
        }
        if let nextLabel = nextLabel, !nextLabel.isEmpty {
            return "\(formatted) (\(nextLabel))"
        }
        return formatted
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if isLocked {
                    lockedBannerCard
                }
                detailHeaderCard
                propertiesSection
                usageConstructionCard
            }
            .padding(16)
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            MainAppBarView(
                title: "Grammar Point",
                showBack: true,
                store: store,
                palette: palette
            )
        }
        .sheet(isPresented: $showShareSheet) {
            let shareText = "\(gp.title) (\(gp.level)) — \(gp.nuance)"
            #if canImport(UIKit)
            ActivityShareSheet(activityItems: [shareText])
            #else
            Text(shareText)
            #endif
        }
    }

    private var lockedBannerCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(palette.ink2)
                .frame(width: 36, height: 36)
                .background(Circle().fill(palette.surface2))

            VStack(alignment: .leading, spacing: 2) {
                Text("Locked · Requires \(gp.level)")
                    .font(CatFont.titleMd)
                    .foregroundColor(palette.ink)
                Text("Your current \(meta.shortName) level is \(currentLevelForPointTrack). Advance in Roadmap to practice.")
                    .font(CatFont.bodySm)
                    .foregroundColor(palette.ink2)
            }

            Spacer()

            Button {
                store.navigate(to: .roadmap)
            } label: {
                Text("Roadmap")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(palette.primary))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .catCard(palette: palette, cornerRadius: 18, padding: 14)
    }

    private var detailHeaderCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(gp.badge)
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.primary)
                Text(gp.title)
                    .font(CatFont.displayLgMobile)
                    .foregroundColor(palette.ink)
            }

            HStack(spacing: 8) {
                Button {
                    store.haptic(.light)
                    let added = store.toggleSavedGrammar(gp.id)
                    store.showToast(added ? "Saved to bookmarks" : "Removed from Saved")
                } label: {
                    Image(systemName: isSaved ? "heart.fill" : "heart")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(isSaved ? palette.primary : palette.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(palette.surface))
                        .overlay(Circle().stroke(palette.line, lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Save grammar point")

                Button {
                    playAudio(gp.examples.first ?? gp.title)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 16))
                        .foregroundColor(palette.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(palette.surface))
                        .overlay(Circle().stroke(palette.line, lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Play audio")

                Button {
                    handleShare()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16))
                        .foregroundColor(palette.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(palette.surface))
                        .overlay(Circle().stroke(palette.line, lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Share grammar point")

                Spacer()

                Button {
                    guard !isLocked else {
                        store.showToast("Advance to \(gp.level) in Roadmap to practice")
                        return
                    }
                    store.haptic(.medium)
                    store.navigate(to: .srsSession, grammarId: gp.id)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isLocked ? "lock.fill" : "play.fill").font(.system(size: 13))
                        Text(isLocked ? "Locked" : "Practice").font(CatFont.labelMd)
                    }
                    .foregroundColor(isLocked ? palette.ink2 : palette.onPrimary)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(Capsule().fill(isLocked ? palette.surface2 : palette.primary))
                }
                .disabled(isLocked)
                .buttonStyle(PressScaleButtonStyle())
            }

            HStack(spacing: 8) {
                statBlock(value: "\(gp.reviewsCount)", label: "Reviews", color: palette.ink)
                statBlock(value: "\(correctCount)", label: "Correct", color: palette.ink)
                statBlock(value: "\(gp.score)%", label: "Score · \(gp.retention)", color: palette.primary)
            }
            .padding(.top, 12)
            .overlay(Rectangle().fill(palette.line).frame(height: 1), alignment: .top)
        }
        .catCard(palette: palette)
    }

    private func statBlock(value: String, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(CatFont.headlineSm)
                .monospacedDigit()
                .foregroundColor(color)
            Text(label)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var propertiesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Grammar Properties")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)

            VStack(spacing: 0) {
                propertyRow("Exam Level", value: gp.level)
                DividerLine(palette: palette)
                propertyRow("Structure", value: gp.pos)
                DividerLine(palette: palette)
                propertyRow("SRS Stage", value: gp.srsStage, valueColor: gp.status == .mastered ? palette.success : palette.primary)
                DividerLine(palette: palette)
                propertyRow("Next Review", value: dueDisplay)
                DividerLine(palette: palette)
                propertyRow("Nuance", value: gp.nuance)
                DividerLine(palette: palette)
                propertyRow("Formality", value: gp.formality)
            }
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(palette.line, lineWidth: 1))
        }
    }

    private func propertyRow(_ label: String, value: String, valueColor: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
            Text(value)
                .font(CatFont.titleMd)
                .foregroundColor(valueColor ?? palette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }

    private var usageConstructionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Usage and Nuance")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Text(gp.usage)
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)
            }

            DividerLine(palette: palette)

            VStack(alignment: .leading, spacing: 6) {
                Text("Construction Rules")
                    .font(CatFont.headlineSm)
                    .foregroundColor(palette.ink)
                Text(gp.construction)
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)
            }

            DividerLine(palette: palette)

            VStack(alignment: .leading, spacing: 8) {
                Text("Example Sentences")
                    .font(CatFont.titleMd)
                    .foregroundColor(palette.ink)

                ForEach(gp.examples, id: \.self) { ex in
                    Button {
                        playAudio(ex)
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: 15))
                                .foregroundColor(palette.primary)
                                .padding(.top, 2)
                            Text(ex)
                                .font(CatFont.bodyMd)
                                .foregroundColor(palette.ink)
                                .multilineTextAlignment(.leading)
                            Spacer()
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface2))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
        .catCard(palette: palette)
    }

    private func playAudio(_ text: String) {
        store.haptic(.selection)
        SpeechSynthesizerService.shared.speak(text, lang: meta.langCode, preset: store.voicePreset)
        store.showToast("Playing \(meta.langCode) audio…")
    }

    private func handleShare() {
        store.haptic(.light)
        let shareText = "\(gp.title) (\(gp.level)) — \(gp.nuance)"
        #if canImport(UIKit)
        UIPasteboard.general.string = shareText
        #endif
        store.showToast("Grammar link copied")
        showShareSheet = true
    }
}

private struct DividerLine: View {
    let palette: TrackPalette

    var body: some View {
        Rectangle()
            .fill(palette.line)
            .frame(height: 1)
    }
}
