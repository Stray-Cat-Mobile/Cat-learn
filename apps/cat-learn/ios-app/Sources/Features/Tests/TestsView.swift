// Port of src/views/TestsView.tsx
// Evidence: apps/Cat-learn/src/views/TestsView.tsx

import SwiftUI
import Combine

private struct ActiveQuiz {
    let quizKey: String
    let title: String
    let isMock: Bool
    let questions: [QuizQuestion]
    let startedAt: Date
}

private enum QuizKind: String {
    case daily, mini, mock, verbs, particles, nuance, ai
}

public struct TestsView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var activeQuiz: ActiveQuiz? = nil
    @State private var qIdx: Int = 0
    @State private var score: Int = 0
    @State private var selectedOpt: Int? = nil
    @State private var secsLeft: Int = 180
    @State private var recordedAttempt: Bool = false

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var meta: TrackMeta { store.currentTrackMeta }
    private var streakDays: Int { store.streakDays }

    private func filterQuestions(_ list: [QuizQuestion]) -> [QuizQuestion] {
        let unlocked = list.filter {
            store.isLevelUnlocked(track: store.activeTrack, itemLevel: $0.level)
        }
        return unlocked.isEmpty ? list : unlocked
    }

    private var baseQuizzes: TrackQuizzes {
        let raw = store.curriculumQuizzes(for: store.activeTrack)
        return TrackQuizzes(
            daily: filterQuestions(raw.daily),
            mini: filterQuestions(raw.mini),
            sectionQuizzes: SectionQuizzes(
                verbs: filterQuestions(raw.sectionQuizzes.verbs),
                particles: filterQuestions(raw.sectionQuizzes.particles),
                nuance: filterQuestions(raw.sectionQuizzes.nuance)
            )
        )
    }

    private var trackCustomSets: [CustomQuizSet] {
        store.customQuizSets.filter { $0.track == store.activeTrack }.compactMap { set in
            let unlocked = set.questions.filter {
                store.isLevelUnlocked(track: store.activeTrack, itemLevel: $0.level)
            }
            guard !unlocked.isEmpty else { return nil }
            return CustomQuizSet(
                id: set.id,
                track: set.track,
                title: set.title,
                questions: unlocked,
                createdAt: set.createdAt
            )
        }
    }

    private var aiQuestions: [QuizQuestion] {
        (store.customQuizzes[store.activeTrack] ?? []).filter {
            store.isLevelUnlocked(track: store.activeTrack, itemLevel: $0.level)
        }
    }

    private var trackAttempts: [QuizAttempt] {
        store.quizAttempts.filter { $0.track == store.activeTrack }
    }

    private func bestScore(for quizKey: String) -> QuizBestScore? {
        store.quizBestScores["\(store.activeTrack.rawValue):\(quizKey)"]
    }

    public var body: some View {
        ScrollView {
            if let quiz = activeQuiz {
                activeQuizView(quiz)
                    .padding(16)
            } else {
                landingView
                    .padding(16)
            }
        }
        .background(palette.background.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            SubPageHeaderView(
                title: "Daily & Mini Tests",
                subtitle: "\(store.currentTrackLevel) Practice & Section Checks",
                store: store,
                palette: palette
            ) {
                Text("Day \(streakDays)")
                    .font(CatFont.labelMd)
                    .monospacedDigit()
                    .foregroundColor(palette.onSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.secondary))
            }
        }
        .onChange(of: store.activeTrack) { _ in
            activeQuiz = nil
        }
        .onChange(of: store.currentLevelByTrack) { _ in
            activeQuiz = nil
        }
        .onReceive(ticker) { _ in
            guard let quiz = activeQuiz, quiz.isMock, qIdx < quiz.questions.count else { return }
            if secsLeft <= 1 {
                secsLeft = 0
                finishAndRecordQuiz(quiz, finalScore: score)
                qIdx = quiz.questions.count
            } else {
                secsLeft -= 1
            }
        }
    }

    private var landingView: some View {
        let dailyBest = bestScore(for: "daily")
        let miniBest = bestScore(for: "mini")
        let mockBest = bestScore(for: "mock")

        return VStack(spacing: 20) {
            TrackSwitcherView(store: store, palette: palette)

            // 1. Daily Test Featured Card
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Today's Challenge")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.onPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(palette.primary))
                        Text(meta.dailyTestTitle)
                            .font(CatFont.headlineMd)
                            .foregroundColor(palette.onInverse)
                        Text(meta.dailyTestDesc)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.onInverse.opacity(0.88))
                    }
                    Spacer()
                    ZStack {
                        Circle()
                            .fill(palette.primary)
                            .frame(width: 44, height: 44)
                        Image(systemName: "checklist")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(palette.onPrimary)
                    }
                }

                HStack(spacing: 8) {
                    heroTile(label: "Questions", value: "\(baseQuizzes.daily.count)", valueColor: palette.ink)
                    heroTile(label: "Best Score", value: dailyBest != nil ? "\(dailyBest!.bestPct)%" : "—", valueColor: palette.success)
                    heroTile(label: "Bonus", value: "+50 XP", valueColor: palette.primary)
                }

                Button {
                    startQuiz(.daily)
                } label: {
                    Text("Start Daily Test")
                        .font(CatFont.labelLg)
                        .foregroundColor(palette.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(palette.inverse))

            // 2. Mini, Custom & Mock Tests
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Mini & Mock Tests")
                        .font(CatFont.headlineSm)
                        .foregroundColor(palette.ink)
                    Spacer()
                    Text("Sprint or timed exam")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                }

                if !trackCustomSets.isEmpty {
                    ForEach(trackCustomSets) { set in
                        let customBest = bestScore(for: "custom:\(set.id)")
                        customQuizRow(set: set, best: customBest)
                    }
                } else if !aiQuestions.isEmpty {
                    quizActionRow(
                        icon: "sparkles",
                        iconBg: palette.primary,
                        iconFg: palette.onPrimary,
                        title: "AI Generated Mini Test",
                        subtitle: "\(aiQuestions.count) custom questions ready",
                        cta: "Start",
                        ctaBg: palette.primary,
                        ctaFg: palette.onPrimary,
                        borderColor: palette.primary
                    ) {
                        startQuiz(.ai)
                    }
                }

                quizActionRow(
                    icon: "bolt.fill",
                    iconBg: palette.primarySoft,
                    iconFg: palette.onPrimarySoft,
                    title: "Rapid Mini Test",
                    subtitle: "\(baseQuizzes.mini.count) questions · \(miniBest != nil ? "Best \(miniBest!.bestPct)%" : "Quick weak points")",
                    cta: "Start",
                    ctaBg: palette.primarySoft,
                    ctaFg: palette.onPrimarySoft
                ) {
                    startQuiz(.mini)
                }

                quizActionRow(
                    icon: "timer",
                    iconBg: palette.secondary,
                    iconFg: palette.onSecondary,
                    title: "Timed Mock Exam",
                    subtitle: "3-minute countdown · \(mockBest != nil ? "Best \(mockBest!.bestPct)%" : "Exam mode")",
                    cta: "Exam",
                    ctaBg: palette.primary,
                    ctaFg: palette.onPrimary
                ) {
                    startQuiz(.mock)
                }
            }

            // 3. Section Quizzes
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Section Quizzes")
                        .font(CatFont.headlineSm)
                        .foregroundColor(palette.ink)
                    Spacer()
                    Text("3 parts")
                        .font(CatFont.labelMd)
                        .foregroundColor(palette.onSurface2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(palette.surface2))
                }

                sectionQuizRow(
                    icon: "arrow.left.arrow.right",
                    iconBg: palette.secondary,
                    iconFg: palette.onSecondary,
                    title: "Part 1 · Core Structures",
                    subtitle: sectionSummary(key: "verbs", questionCount: baseQuizzes.sectionQuizzes.verbs.count)
                ) {
                    startQuiz(.verbs)
                }

                sectionQuizRow(
                    icon: "puzzlepiece.extension",
                    iconBg: palette.tertiary,
                    iconFg: palette.onTertiary,
                    title: "Part 2 · Connectors & Clauses",
                    subtitle: sectionSummary(key: "particles", questionCount: baseQuizzes.sectionQuizzes.particles.count)
                ) {
                    startQuiz(.particles)
                }

                sectionQuizRow(
                    icon: "brain.head.profile",
                    iconBg: palette.primarySoft,
                    iconFg: palette.onPrimarySoft,
                    title: "Part 3 · Nuance & Usage",
                    subtitle: sectionSummary(key: "nuance", questionCount: baseQuizzes.sectionQuizzes.nuance.count)
                ) {
                    startQuiz(.nuance)
                }
            }

            // 4. Score History
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("\(meta.shortName) Score History")
                        .font(CatFont.headlineSm)
                        .foregroundColor(palette.ink)
                    Spacer()
                    Text("\(trackAttempts.count) \(trackAttempts.count == 1 ? "attempt" : "attempts")")
                        .font(CatFont.labelSm)
                        .monospacedDigit()
                        .foregroundColor(palette.ink2)
                }

                if trackAttempts.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 24))
                            .foregroundColor(palette.ink2)
                        Text("No attempts recorded yet for \(store.currentTrackLevel). Complete any quiz to save your score history.")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink2)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .catCard(palette: palette, padding: 20)
                } else {
                    VStack(spacing: 8) {
                        ForEach(trackAttempts.prefix(6)) { attempt in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(attempt.title)
                                        .font(CatFont.titleMd)
                                        .foregroundColor(palette.ink)
                                        .lineLimit(1)
                                    Text("\(attempt.score)/\(attempt.total) correct · \(formatDuration(attempt.durationSec)) · \(formatAttemptDate(attempt.completedAt))")
                                        .font(CatFont.bodySm)
                                        .foregroundColor(palette.ink2)
                                }
                                Spacer()
                                Text("\(attempt.pct)%")
                                    .font(CatFont.labelMd)
                                    .monospacedDigit()
                                    .foregroundColor(attemptBadgeFg(attempt.pct))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(attemptBadgeBg(attempt.pct)))
                            }
                            .catCard(palette: palette, cornerRadius: 18, padding: 14)
                        }
                    }
                }
            }
        }
    }

    private func customQuizRow(set: CustomQuizSet, best: QuizBestScore?) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(palette.primary).frame(width: 44, height: 44)
                Image(systemName: "sparkles").font(.system(size: 18, weight: .semibold)).foregroundColor(palette.onPrimary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(set.title)
                    .font(CatFont.titleLg)
                    .foregroundColor(palette.ink)
                    .lineLimit(1)
                Text("\(set.questions.count) custom questions\(best != nil ? " · Best \(best!.bestPct)%" : "")")
                    .font(CatFont.bodySm)
                    .foregroundColor(palette.ink2)
            }
            Spacer()
            HStack(spacing: 6) {
                Button {
                    store.deleteCustomQuiz(set.id)
                    store.showToast("Deleted custom quiz")
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15))
                        .foregroundColor(palette.danger)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Delete custom quiz \(set.title)")

                Button {
                    startQuiz(.ai, customSet: set)
                } label: {
                    Text("Start")
                        .font(CatFont.labelMd)
                        .foregroundColor(palette.onPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .catCard(palette: palette, borderColor: palette.primary)
    }

    private func sectionSummary(key: String, questionCount: Int) -> String {
        let best = bestScore(for: key)
        let matching = trackAttempts.filter { $0.quizKey == key }
        if !matching.isEmpty {
            let sum = matching.reduce(0) { $0 + $1.pct }
            let avgPct = Int((Double(sum) / Double(matching.count)).rounded())
            return "\(questionCount) questions · Best \(best?.bestPct ?? avgPct)% · Avg \(avgPct)%"
        }
        if let best = best, best.attempts > 0 {
            return "\(questionCount) questions · Best \(best.bestPct)%"
        }
        return "\(questionCount) questions · Not taken yet"
    }

    private func attemptBadgeBg(_ pct: Int) -> Color {
        if pct >= 80 { return palette.success }
        if pct >= 50 { return palette.primarySoft }
        return palette.surface2
    }

    private func attemptBadgeFg(_ pct: Int) -> Color {
        if pct >= 80 { return palette.onSuccess }
        if pct >= 50 { return palette.onPrimarySoft }
        return palette.ink
    }

    private func formatDuration(_ sec: Int) -> String {
        let safe = max(0, sec)
        if safe < 60 { return "\(safe)s" }
        let mins = safe / 60
        let rem = safe % 60
        return rem == 0 ? "\(mins)m" : "\(mins)m \(rem)s"
    }

    private func formatAttemptDate(_ iso: String) -> String {
        guard let date = SRSEngine.parseISO8601(iso) else { return "Recent" }
        let cal = Calendar.current
        let fmt = DateFormatter()
        if cal.isDateInToday(date) {
            fmt.timeStyle = .short
            fmt.dateStyle = .none
        } else {
            fmt.dateFormat = "MMM d"
        }
        return fmt.string(from: date)
    }

    private func heroTile(label: String, value: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(CatFont.labelSm)
                .foregroundColor(palette.ink2)
            Text(value)
                .font(CatFont.titleLg)
                .monospacedDigit()
                .foregroundColor(valueColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.surface))
    }

    private func quizActionRow(
        icon: String,
        iconBg: Color,
        iconFg: Color,
        title: String,
        subtitle: String,
        cta: String,
        ctaBg: Color,
        ctaFg: Color,
        borderColor: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(iconBg).frame(width: 44, height: 44)
                Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundColor(iconFg)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(CatFont.titleLg).foregroundColor(palette.ink)
                Text(subtitle).font(CatFont.bodySm).foregroundColor(palette.ink2)
            }
            Spacer()
            Button(action: action) {
                Text(cta)
                    .font(CatFont.labelMd)
                    .foregroundColor(ctaFg)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(ctaBg))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .catCard(palette: palette, borderColor: borderColor)
    }

    private func sectionQuizRow(
        icon: String,
        iconBg: Color,
        iconFg: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(iconBg).frame(width: 40, height: 40)
                    Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundColor(iconFg)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(CatFont.titleMd).foregroundColor(palette.ink)
                    Text(subtitle).font(CatFont.bodySm).foregroundColor(palette.ink2)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundColor(palette.ink2)
            }
            .catCard(palette: palette)
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private func activeQuizView(_ quiz: ActiveQuiz) -> some View {
        VStack(spacing: 16) {
            HStack {
                Button {
                    activeQuiz = nil
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.left").font(.system(size: 13, weight: .semibold))
                        Text("All Tests").font(CatFont.labelSm)
                    }
                    .foregroundColor(palette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(palette.surface))
                    .overlay(Capsule().stroke(palette.line, lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())

                Spacer()

                Text(quiz.title)
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.onPrimarySoft)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(palette.primarySoft))

                Spacer()

                HStack(spacing: 6) {
                    if quiz.isMock && qIdx < quiz.questions.count {
                        Text(formatTimer(secsLeft))
                            .font(CatFont.labelMd)
                            .monospacedDigit()
                            .foregroundColor(palette.onInverse)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(palette.inverse))
                    }
                    Text("\(min(qIdx + 1, quiz.questions.count)) / \(quiz.questions.count)")
                        .font(CatFont.labelMd)
                        .monospacedDigit()
                        .foregroundColor(palette.ink)
                }
            }

            if qIdx < quiz.questions.count {
                let q = quiz.questions[qIdx]
                VStack(alignment: .leading, spacing: 14) {
                    Text(q.cat.uppercased())
                        .font(CatFont.labelSm)
                        .tracking(0.8)
                        .foregroundColor(palette.primary)

                    Text(q.prompt)
                        .font(CatFont.headlineSm)
                        .foregroundColor(palette.ink)

                    Text(q.en)
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)

                    VStack(spacing: 8) {
                        ForEach(Array(q.options.enumerated()), id: \.offset) { optIdx, opt in
                            let isAnswered = selectedOpt != nil
                            let isChosen = selectedOpt == optIdx
                            let isCorrect = optIdx == q.answer

                            let bg: Color = {
                                if isAnswered && isChosen { return isCorrect ? palette.success : palette.danger }
                                if isAnswered && isCorrect { return palette.primarySoft }
                                return palette.surface2
                            }()
                            let fg: Color = {
                                if isAnswered && isChosen { return isCorrect ? palette.onSuccess : palette.onDanger }
                                if isAnswered && isCorrect { return palette.onPrimarySoft }
                                return palette.ink
                            }()
                            let border: Color = {
                                if isAnswered && isChosen { return isCorrect ? palette.success : palette.danger }
                                if isAnswered && isCorrect { return palette.primary }
                                return palette.line
                            }()

                            Button {
                                handleAnswer(optIdx, quiz: quiz)
                            } label: {
                                Text(opt)
                                    .font(CatFont.titleMd)
                                    .foregroundColor(fg)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 13)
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

                    if let chosen = selectedOpt {
                        let rightAnswer = q.options.indices.contains(q.answer) ? q.options[q.answer] : ""
                        HStack {
                            Text(chosen == q.answer ? "Correct! Great job." : "Answer: \(rightAnswer)")
                                .font(CatFont.labelMd)
                                .foregroundColor(palette.ink)
                            Spacer()
                            Button {
                                handleNext(quiz: quiz)
                            } label: {
                                Text(qIdx + 1 >= quiz.questions.count ? "Finish" : "Next")
                                    .font(CatFont.labelMd)
                                    .foregroundColor(palette.onPrimary)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(palette.primary))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(chosen == q.answer ? palette.primarySoft : palette.surface2)
                        )
                    }
                }
                .catCard(palette: palette, padding: 20)
            } else {
                let pct = Int(((Double(score) / Double(max(1, quiz.questions.count))) * 100.0).rounded())
                VStack(spacing: 14) {
                    ZStack {
                        Circle().fill(palette.secondary).frame(width: 56, height: 56)
                        Image(systemName: "trophy.fill").font(.system(size: 24)).foregroundColor(palette.onSecondary)
                    }
                    Text("Test Complete!")
                        .font(CatFont.headlineMd)
                        .foregroundColor(palette.ink)
                    Text("Score: \(score) / \(quiz.questions.count) (\(pct)%)")
                        .font(CatFont.titleLg)
                        .monospacedDigit()
                        .foregroundColor(palette.primary)
                    Button {
                        activeQuiz = nil
                    } label: {
                        Text("Back to Tests")
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.onPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Capsule().fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
                .frame(maxWidth: .infinity)
                .catCard(palette: palette, padding: 24)
            }
        }
    }

    private func startQuiz(_ kind: QuizKind, customSet: CustomQuizSet? = nil) {
        var quizKey = kind.rawValue
        var title = "\(meta.shortName) Daily Test"
        var questions = baseQuizzes.daily
        var isMock = false

        switch kind {
        case .daily:
            break
        case .mini:
            title = "\(meta.shortName) Mini Test"
            questions = baseQuizzes.mini
        case .mock:
            title = "\(meta.shortName) Mock Exam"
            questions = baseQuizzes.daily + baseQuizzes.mini
            isMock = true
        case .verbs:
            title = "Part 1 · Core Structures"
            questions = baseQuizzes.sectionQuizzes.verbs
        case .particles:
            title = "Part 2 · Connectors & Clauses"
            questions = baseQuizzes.sectionQuizzes.particles
        case .nuance:
            title = "Part 3 · Nuance & Usage"
            questions = baseQuizzes.sectionQuizzes.nuance
        case .ai:
            if let set = customSet {
                quizKey = "custom:\(set.id)"
                title = set.title
                questions = set.questions
            } else if !aiQuestions.isEmpty {
                quizKey = "ai"
                title = "\(meta.shortName) AI Mini Test"
                questions = aiQuestions
            } else {
                questions = []
            }
        }

        guard !questions.isEmpty else {
            store.showToast("No questions available for this quiz yet")
            return
        }

        recordedAttempt = false
        activeQuiz = ActiveQuiz(
            quizKey: quizKey,
            title: title,
            isMock: isMock,
            questions: questions,
            startedAt: Date()
        )
        qIdx = 0
        score = 0
        selectedOpt = nil
        secsLeft = 180
    }

    private func formatTimer(_ s: Int) -> String {
        let m = s / 60
        let rem = s % 60
        return String(format: "%02d:%02d", m, rem)
    }

    private func handleAnswer(_ optIdx: Int, quiz: ActiveQuiz) {
        guard selectedOpt == nil, qIdx < quiz.questions.count else { return }
        selectedOpt = optIdx
        if optIdx == quiz.questions[qIdx].answer {
            store.haptic(.success)
            score += 1
        } else {
            store.haptic(.error)
        }
    }

    private func finishAndRecordQuiz(_ quiz: ActiveQuiz, finalScore: Int) {
        guard !recordedAttempt else { return }
        recordedAttempt = true
        let durationSec = max(1, Int(Date().timeIntervalSince(quiz.startedAt).rounded()))
        _ = store.recordQuizAttempt(
            track: store.activeTrack,
            quizKey: quiz.quizKey,
            title: quiz.title,
            score: finalScore,
            total: quiz.questions.count,
            durationSec: durationSec
        )
        store.haptic(.success)
        store.showToast("Test complete! +50 XP")
    }

    private func handleNext(quiz: ActiveQuiz) {
        let nextIdx = qIdx + 1
        if nextIdx >= quiz.questions.count {
            finishAndRecordQuiz(quiz, finalScore: score)
        } else {
            store.haptic(.selection)
        }
        qIdx = nextIdx
        selectedOpt = nil
    }
}
