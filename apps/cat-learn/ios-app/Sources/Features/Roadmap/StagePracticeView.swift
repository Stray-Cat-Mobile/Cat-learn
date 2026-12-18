// Port of src/views/StagePracticeView.tsx
// Evidence: apps/Cat-learn/src/views/StagePracticeView.tsx, apps/Cat-learn/src/utils/gamificationEngine.ts

import SwiftUI

public struct StagePracticeView: View {
    @ObservedObject var store: AppStore
    let palette: TrackPalette

    @State private var exercises: [StageExercise] = []
    @State private var initialExerciseCount: Int = 0
    @State private var currentIndex: Int = 0
    @State private var heartsLeft: Int = GamificationEngine.stageDefaultHearts
    @State private var combo: Int = 0
    @State private var maxCombo: Int = 0
    @State private var correctCount: Int = 0
    @State private var totalAttempts: Int = 0
    @State private var exerciseSummary: [StageExerciseSummary] = []
    @State private var completedUniqueIds: Set<String> = []

    @State private var selectedOption: String? = nil
    @State private var selectedTokenIndices: [Int] = []
    @State private var typedAnswer: String = ""
    @State private var showHint: Bool = false

    @State private var feedbackCorrect: Bool? = nil
    @State private var outOfHearts: Bool = false

    @State private var sessionStage: LessonStage? = nil
    @State private var completionReward: StageRewardResult? = nil
    @State private var completionStreakUpdate: StreakUpdateResult? = nil
    @State private var autoUnlockedLevel: String? = nil
    @State private var didRecordCompletion: Bool = false

    private func resolveStageFromStore() -> LessonStage? {
        if let stageId = store.activeStageId, let found = store.findStage(stageId) {
            return found
        }
        let levelStages = store.stages(for: store.activeTrack, level: store.currentTrackLevel)
        if let next = GamificationEngine.findNextPlayableStage(
            levelStages: levelStages,
            completedStages: store.completedStages,
            currentTrackLevel: store.currentTrackLevel
        ) {
            return next
        }
        return levelStages.first
    }

    private var activeStage: LessonStage? {
        sessionStage ?? resolveStageFromStore()
    }

    private var currentExercise: StageExercise? {
        guard exercises.indices.contains(currentIndex) else { return nil }
        return exercises[currentIndex]
    }

    private var progressFraction: Double {
        return min(1.0, max(0.0, Double(completedUniqueIds.count) / Double(max(1, initialExerciseCount))))
    }

    private var canSubmitCurrent: Bool {
        guard let ex = currentExercise, feedbackCorrect == nil else { return false }
        switch ex.kind {
        case .meaningChoice, .fillBlank, .listenMatch:
            return selectedOption != nil
        case .sentenceBuild:
            return !selectedTokenIndices.isEmpty
        case .typeAnswer:
            return !typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var currentUserAnswer: String {
        guard let ex = currentExercise else { return "" }
        switch ex.kind {
        case .meaningChoice, .fillBlank, .listenMatch:
            return selectedOption ?? ""
        case .sentenceBuild:
            let bank = ex.wordBank ?? []
            let tokens = selectedTokenIndices.compactMap { idx -> String? in
                bank.indices.contains(idx) ? bank[idx] : nil
            }
            return GamificationEngine.joinWordBankTokens(tokens, langCode: ex.langCode)
        case .typeAnswer:
            return typedAnswer
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            if let stage = activeStage {
                if let reward = completionReward {
                    celebrationView(stage: stage, reward: reward)
                } else if outOfHearts {
                    outOfHeartsView(stage: stage)
                } else {
                    lessonHeader(stage: stage)

                    if let ex = currentExercise {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 18) {
                                exerciseHeaderCard(ex)
                                exerciseBody(ex)
                            }
                            .padding(16)
                            .padding(.bottom, 12)
                        }

                        bottomActionDock(stage: stage, exercise: ex)
                    } else {
                        emptyStageView
                    }
                }
            } else {
                emptyStageView
            }
        }
        .background(palette.background.ignoresSafeArea())
        .onAppear {
            loadStageSession()
        }
        .onDisappear {
            SpeechSynthesizerService.shared.stop()
        }
        .onChange(of: store.activeStageId) { _ in
            loadStageSession()
        }
        .onChange(of: currentIndex) { _ in
            autoPlayIfListening()
        }
    }

    // MARK: - Session Lifecycle

    private func loadStageSession() {
        SpeechSynthesizerService.shared.stop()
        let resolved = resolveStageFromStore()
        sessionStage = resolved
        guard let stage = resolved else {
            exercises = []
            initialExerciseCount = 0
            totalAttempts = 0
            exerciseSummary = []
            completedUniqueIds = []
            return
        }
        let built = GamificationEngine.buildExercisesForStage(
            stage: stage,
            curriculum: store.stageCurriculumInput
        )
        exercises = built
        initialExerciseCount = built.count
        currentIndex = 0
        heartsLeft = GamificationEngine.stageDefaultHearts
        combo = 0
        maxCombo = 0
        correctCount = 0
        totalAttempts = 0
        exerciseSummary = []
        completedUniqueIds = []
        selectedOption = nil
        selectedTokenIndices = []
        typedAnswer = ""
        showHint = false
        feedbackCorrect = nil
        outOfHearts = false
        completionReward = nil
        completionStreakUpdate = nil
        autoUnlockedLevel = nil
        didRecordCompletion = false
        autoPlayIfListening()
    }

    private func autoPlayIfListening() {
        guard let ex = currentExercise, ex.kind == .listenMatch, let speech = ex.targetSpeech else {
            return
        }
        SpeechSynthesizerService.shared.speak(
            speech,
            lang: ex.langCode,
            preset: store.voicePreset
        )
    }

    private func submitAnswer(exercise: StageExercise) {
        guard feedbackCorrect == nil else { return }
        let isCorrect = GamificationEngine.checkStageExerciseAnswer(
            exercise: exercise,
            userAnswer: currentUserAnswer
        )

        totalAttempts += 1
        exerciseSummary.append(StageExerciseSummary(grammarId: exercise.grammarId, correct: isCorrect))

        withAnimation(.easeOut(duration: 0.2)) {
            feedbackCorrect = isCorrect
            if isCorrect {
                correctCount += 1
                combo += 1
                maxCombo = max(maxCombo, combo)
                completedUniqueIds.insert(exercise.id)
            } else {
                combo = 0
                let nextHearts = max(0, heartsLeft - 1)
                heartsLeft = nextHearts
                if nextHearts > 0 && exercises.count < max(1, initialExerciseCount) * 3 {
                    exercises.append(exercise)
                }
            }
        }

        if isCorrect {
            store.haptic(.success)
            if let speech = exercise.targetSpeech, !speech.isEmpty, exercise.kind != .meaningChoice {
                SpeechSynthesizerService.shared.speak(
                    speech,
                    lang: exercise.langCode,
                    preset: store.voicePreset
                )
            }
        } else {
            store.haptic(.error)
        }
    }

    private func advanceOrFinish(stage: LessonStage) {
        guard feedbackCorrect != nil, completionReward == nil else { return }
        SpeechSynthesizerService.shared.stop()

        if heartsLeft <= 0 {
            withAnimation(.easeInOut(duration: 0.2)) {
                outOfHearts = true
            }
            return
        }

        if currentIndex + 1 < exercises.count {
            withAnimation(.easeInOut(duration: 0.2)) {
                currentIndex += 1
                selectedOption = nil
                selectedTokenIndices = []
                typedAnswer = ""
                showHint = false
                feedbackCorrect = nil
            }
            return
        }

        finalizeStage(stage: stage)
    }

    private func finalizeStage(stage: LessonStage) {
        guard !didRecordCompletion else { return }
        let isFirstClear = (store.completedStages[stage.id]?.stars ?? 0) == 0
        let reward = GamificationEngine.calculateStageReward(
            StageRewardInput(
                baseXp: stage.baseXp,
                correctCount: correctCount,
                totalCount: max(1, totalAttempts),
                maxCombo: maxCombo,
                heartsLeft: heartsLeft,
                isFirstClear: isFirstClear,
                isBoss: stage.isBoss
            )
        )

        guard let result = store.completeStagePractice(
            stage: stage,
            reward: reward,
            exerciseSummary: exerciseSummary
        ) else {
            store.haptic(.error)
            store.showToast("Could not save stage progress. Please try again.")
            return
        }

        didRecordCompletion = true
        completionStreakUpdate = result.streakUpdate
        autoUnlockedLevel = result.autoUnlockedLevel

        withAnimation(.easeInOut(duration: 0.24)) {
            completionReward = reward
        }
    }

    private func nextStageAfter(_ stage: LessonStage) -> LessonStage? {
        if let unlockedLvl = autoUnlockedLevel {
            let nextLvlStages = store.stages(for: stage.track, level: unlockedLvl)
            if let first = nextLvlStages.first {
                return first
            }
        }
        let sameLevelStages = store.stages(for: stage.track, level: stage.level)
        if let nextInLevel = sameLevelStages.first(where: {
            $0.order > stage.order && store.isStageUnlocked($0, in: sameLevelStages)
        }) {
            return nextInLevel
        }
        if let nextLevel = TrackRoadmap.getNextLevel(stage.track, currentLevel: stage.level),
           store.isLevelUnlocked(track: stage.track, itemLevel: nextLevel) {
            return store.stages(for: stage.track, level: nextLevel).first
        }
        return nil
    }

    // MARK: - Top Lesson HUD

    private func lessonHeader(stage: LessonStage) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    SpeechSynthesizerService.shared.stop()
                    store.goBack()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(palette.ink2)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(palette.surface))
                        .overlay(Circle().stroke(palette.line, lineWidth: 1))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Exit stage practice")

                ProgressBarView(
                    progress: progressFraction,
                    palette: palette,
                    trackColor: palette.surface2,
                    height: 11
                )

                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(heartsLeft > 1 ? palette.danger : palette.warning)
                    Text("\(heartsLeft)")
                        .font(CatFont.labelLg)
                        .monospacedDigit()
                        .foregroundColor(palette.ink)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(palette.surface))
                .overlay(Capsule().stroke(palette.line, lineWidth: 1))
            }

            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: stage.sfSymbol)
                        .font(.system(size: 11, weight: .bold))
                    Text(stage.isBoss ? "\(stage.level) Boss" : "Stage \(stage.order) · \(stage.level)")
                        .font(CatFont.labelSm)
                }
                .foregroundColor(stage.isBoss ? palette.onSecondary : palette.onPrimarySoft)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(stage.isBoss ? palette.secondary : palette.primarySoft))

                Text("\(min(currentIndex + 1, max(1, exercises.count)))/\(max(1, exercises.count))")
                    .font(CatFont.labelSm)
                    .monospacedDigit()
                    .foregroundColor(palette.ink2)

                Spacer()

                if combo >= 2 {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("\(combo)x Combo")
                            .font(CatFont.labelSm)
                            .monospacedDigit()
                    }
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(palette.primary))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(palette.background.opacity(0.95))
        .overlay(Rectangle().fill(palette.line.opacity(0.6)).frame(height: 1), alignment: .bottom)
    }

    // MARK: - Exercise Views (All 5 Kinds)

    private func exerciseHeaderCard(_ ex: StageExercise) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(kindLabel(ex.kind).uppercased())
                .font(.system(size: 10, weight: .heavy))
                .tracking(0.8)
                .foregroundColor(palette.primary)

            Text(ex.prompt)
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)
                .fixedSize(horizontal: false, vertical: true)

            if let subtitle = ex.subtitle, !subtitle.isEmpty, ex.kind != .fillBlank, ex.kind != .typeAnswer {
                Text(subtitle)
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func kindLabel(_ kind: StageExerciseKind) -> String {
        switch kind {
        case .meaningChoice: return "Meaning Match"
        case .fillBlank: return "Fill in the Blank"
        case .sentenceBuild: return "Sentence Builder"
        case .listenMatch: return "Listen & Match"
        case .typeAnswer: return "Type the Pattern"
        }
    }

    @ViewBuilder
    private func exerciseBody(_ ex: StageExercise) -> some View {
        switch ex.kind {
        case .meaningChoice:
            meaningChoiceBody(ex)
        case .fillBlank:
            fillBlankBody(ex)
        case .sentenceBuild:
            sentenceBuildBody(ex)
        case .listenMatch:
            listenMatchBody(ex)
        case .typeAnswer:
            typeAnswerBody(ex)
        }
    }

    private func meaningChoiceBody(_ ex: StageExercise) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let speech = ex.targetSpeech, !speech.isEmpty {
                HStack(spacing: 12) {
                    Button {
                        SpeechSynthesizerService.shared.speak(
                            speech,
                            lang: ex.langCode,
                            preset: store.voicePreset
                        )
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(palette.onPrimary)
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(palette.primary))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Play example sentence")

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Example in context")
                            .font(CatFont.labelSm)
                            .foregroundColor(palette.ink2)
                        Text(speech)
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .catCard(palette: palette, cornerRadius: 20, padding: 14)
            }

            multipleChoiceOptionsList(ex)
        }
    }

    private func fillBlankBody(_ ex: StageExercise) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sentenceBlankCard(
                before: ex.sentenceBefore ?? "",
                filled: selectedOption,
                after: ex.sentenceAfter ?? "",
                translation: ex.subtitle,
                speech: feedbackCorrect != nil ? ex.targetSpeech : nil,
                langCode: ex.langCode
            )

            multipleChoiceOptionsList(ex)
        }
    }

    private func listenMatchBody(_ ex: StageExercise) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Button {
                    if let speech = ex.targetSpeech {
                        SpeechSynthesizerService.shared.speak(
                            speech,
                            lang: ex.langCode,
                            preset: store.voicePreset
                        )
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 18, weight: .bold))
                        Text("Play Audio")
                            .font(CatFont.labelLg)
                    }
                    .foregroundColor(palette.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(palette.primary)
                            .shadow(color: palette.primary.opacity(0.28), radius: 6, x: 0, y: 3)
                    )
                }
                .buttonStyle(PressScaleButtonStyle())

                Button {
                    if let speech = ex.targetSpeech {
                        SpeechSynthesizerService.shared.speak(
                            speech,
                            lang: ex.langCode,
                            preset: store.voicePreset,
                            rateOverride: 0.72
                        )
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: "tortoise.fill")
                            .font(.system(size: 17, weight: .semibold))
                        Text("0.7x")
                            .font(CatFont.labelSm)
                    }
                    .foregroundColor(palette.onPrimarySoft)
                    .frame(width: 72, height: 54)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(palette.primarySoft)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(palette.primary.opacity(0.35), lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Play audio slowly")
            }

            multipleChoiceOptionsList(ex)
        }
    }

    private func sentenceBuildBody(_ ex: StageExercise) -> some View {
        let bank = ex.wordBank ?? []
        let usedSet = Set(selectedTokenIndices)

        return VStack(alignment: .leading, spacing: 16) {
            // Answer Tray
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Your Sentence")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                    Spacer()
                    if !selectedTokenIndices.isEmpty && feedbackCorrect == nil {
                        Button {
                            store.haptic(.light)
                            withAnimation(.easeOut(duration: 0.15)) {
                                selectedTokenIndices = []
                            }
                        } label: {
                            Text("Clear")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.primary)
                        }
                    }
                }

                if selectedTokenIndices.isEmpty {
                    Text("Tap the word tiles below in the right order…")
                        .font(CatFont.bodyMd)
                        .foregroundColor(palette.ink2.opacity(0.8))
                        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                } else {
                    FlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(selectedTokenIndices, id: \.self) { bankIdx in
                            if bank.indices.contains(bankIdx) {
                                Button {
                                    guard feedbackCorrect == nil, selectedTokenIndices.contains(bankIdx) else { return }
                                    store.haptic(.selection)
                                    withAnimation(.easeOut(duration: 0.15)) {
                                        if let i = selectedTokenIndices.firstIndex(of: bankIdx) {
                                            selectedTokenIndices.remove(at: i)
                                        }
                                    }
                                } label: {
                                    Text(bank[bankIdx])
                                        .font(CatFont.titleMd)
                                        .foregroundColor(palette.onPrimary)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .background(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(palette.primary)
                                        )
                                }
                                .disabled(feedbackCorrect != nil)
                                .buttonStyle(PressScaleButtonStyle())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 54, alignment: .topLeading)
                }
            }
            .catCard(
                palette: palette,
                cornerRadius: 20,
                padding: 14,
                borderColor: selectedTokenIndices.isEmpty ? palette.line : palette.primary.opacity(0.6)
            )

            // Tappable Word-Bank Pool
            VStack(alignment: .leading, spacing: 10) {
                Text("Word Bank")
                    .font(CatFont.labelSm)
                    .foregroundColor(palette.ink2)

                FlowLayout(spacing: 8, lineSpacing: 10) {
                    ForEach(Array(bank.enumerated()), id: \.offset) { idx, token in
                        let isUsed = usedSet.contains(idx)
                        Button {
                            guard feedbackCorrect == nil, !selectedTokenIndices.contains(idx) else { return }
                            store.haptic(.selection)
                            withAnimation(.easeOut(duration: 0.15)) {
                                selectedTokenIndices.append(idx)
                            }
                        } label: {
                            Text(token)
                                .font(CatFont.titleMd)
                                .foregroundColor(isUsed ? Color.clear : palette.ink)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(isUsed ? palette.surface2 : palette.surface)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(isUsed ? palette.line.opacity(0.6) : palette.line, lineWidth: isUsed ? 1 : 1.5)
                                )
                                .shadow(color: isUsed ? Color.clear : Color.black.opacity(0.06), radius: 2, x: 0, y: 2)
                        }
                        .disabled(isUsed || feedbackCorrect != nil)
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
        }
    }

    private func typeAnswerBody(_ ex: StageExercise) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sentenceBlankCard(
                before: ex.sentenceBefore ?? "",
                filled: typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : typedAnswer,
                after: ex.sentenceAfter ?? "",
                translation: ex.subtitle,
                speech: feedbackCorrect != nil ? ex.targetSpeech : nil,
                langCode: ex.langCode
            )

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Type the missing pattern")
                        .font(CatFont.labelSm)
                        .foregroundColor(palette.ink2)
                    Spacer()
                    if let hint = ex.hint, !hint.isEmpty {
                        Button {
                            store.haptic(.light)
                            withAnimation(.easeOut(duration: 0.15)) {
                                showHint.toggle()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.system(size: 11))
                                Text(showHint ? "Hide Hint" : "Hint")
                                    .font(CatFont.labelSm)
                            }
                            .foregroundColor(palette.primary)
                        }
                    }
                }

                TextField("Type answer here…", text: $typedAnswer)
                    .font(CatFont.titleLg)
                    .foregroundColor(palette.ink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .disabled(feedbackCorrect != nil)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(palette.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(
                                        feedbackCorrect == true ? palette.success
                                            : (feedbackCorrect == false ? palette.danger : palette.primary.opacity(0.6)),
                                        lineWidth: 2
                                    )
                            )
                    )
                    .onSubmit {
                        if canSubmitCurrent {
                            submitAnswer(exercise: ex)
                        }
                    }

                if showHint, let hint = ex.hint, !hint.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .font(.system(size: 13))
                            .foregroundColor(palette.warning)
                        Text(hint)
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.ink)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(palette.surface2)
                    )
                }
            }
        }
    }

    private func sentenceBlankCard(
        before: String,
        filled: String?,
        after: String,
        translation: String?,
        speech: String?,
        langCode: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    let blankDisplay = (filled?.isEmpty == false) ? filled! : " ____ "
                    let blankColor: Color = {
                        if let checked = feedbackCorrect {
                            return checked ? palette.success : palette.danger
                        }
                        return palette.primary
                    }()
                    (
                        Text(before).foregroundColor(palette.ink)
                        + Text(blankDisplay)
                            .foregroundColor(blankColor)
                            .bold()
                            .underline()
                        + Text(after).foregroundColor(palette.ink)
                    )
                    .font(CatFont.headlineSm)
                    .fixedSize(horizontal: false, vertical: true)

                    if let trans = translation, !trans.isEmpty {
                        Text(trans)
                            .font(CatFont.bodyMd)
                            .foregroundColor(palette.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 4)
                if let speech = speech, !speech.isEmpty {
                    Button {
                        SpeechSynthesizerService.shared.speak(
                            speech,
                            lang: langCode,
                            preset: store.voicePreset
                        )
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.onPrimarySoft)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(palette.primarySoft))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Play audio")
                }
            }
        }
        .catCard(palette: palette, cornerRadius: 20, padding: 16)
    }

    private func multipleChoiceOptionsList(_ ex: StageExercise) -> some View {
        let opts = ex.options ?? []
        let labels = ["A", "B", "C", "D"]

        return VStack(spacing: 10) {
            ForEach(Array(opts.enumerated()), id: \.offset) { idx, opt in
                let isSelected = selectedOption == opt
                let isCorrectOpt = opt == ex.correctAnswer
                let borderCol: Color = {
                    if let checked = feedbackCorrect {
                        if isCorrectOpt { return palette.success }
                        if isSelected && !checked { return palette.danger }
                        return palette.line
                    }
                    return isSelected ? palette.primary : palette.line
                }()
                let bgCol: Color = {
                    if let checked = feedbackCorrect {
                        if isCorrectOpt { return palette.success.opacity(0.14) }
                        if isSelected && !checked { return palette.danger.opacity(0.14) }
                        return palette.surface
                    }
                    return isSelected ? palette.primarySoft.opacity(0.55) : palette.surface
                }()

                Button {
                    guard feedbackCorrect == nil else { return }
                    store.haptic(.selection)
                    selectedOption = opt
                } label: {
                    HStack(spacing: 12) {
                        Text(labels.indices.contains(idx) ? labels[idx] : "\(idx + 1)")
                            .font(CatFont.labelMd)
                            .foregroundColor(isSelected ? palette.onPrimary : palette.ink2)
                            .frame(width: 28, height: 28)
                            .background(
                                Circle().fill(isSelected ? palette.primary : palette.surface2)
                            )

                        Text(opt)
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 4)

                        if let checked = feedbackCorrect {
                            if isCorrectOpt {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(palette.success)
                            } else if isSelected && !checked {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18))
                                    .foregroundColor(palette.danger)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(bgCol)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(borderCol, lineWidth: isSelected || (feedbackCorrect != nil && isCorrectOpt) ? 2 : 1)
                    )
                }
                .disabled(feedbackCorrect != nil)
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    // MARK: - Bottom Action Dock & Instant Feedback Sheet

    private func bottomActionDock(stage: LessonStage, exercise: StageExercise) -> some View {
        VStack(spacing: 12) {
            if let isCorrect = feedbackCorrect {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(isCorrect ? palette.success : palette.danger)
                        Text(isCorrect ? (combo >= 3 ? "Awesome! \(combo)x Streak!" : "Correct!") : "Not quite")
                            .font(CatFont.headlineSm)
                            .foregroundColor(isCorrect ? palette.success : palette.danger)
                        Spacer()
                    }

                    if !isCorrect {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Correct answer:")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.ink2)
                            Text(exercise.correctAnswer)
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.ink)
                        }
                    }

                    Text(exercise.explanation)
                        .font(CatFont.bodySm)
                        .foregroundColor(palette.ink2)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        advanceOrFinish(stage: stage)
                    } label: {
                        Text(currentIndex + 1 < exercises.count && heartsLeft > 0 ? "Continue" : "See Results")
                            .font(CatFont.labelLg)
                            .foregroundColor(isCorrect ? palette.onSuccess : palette.onDanger)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                Capsule().fill(isCorrect ? palette.success : palette.danger)
                            )
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
                .padding(16)
                .background(isCorrect ? palette.success.opacity(0.12) : palette.danger.opacity(0.12))
                .background(palette.surface)
                .overlay(
                    Rectangle()
                        .fill(isCorrect ? palette.success.opacity(0.45) : palette.danger.opacity(0.45))
                        .frame(height: 1.5),
                    alignment: .top
                )
            } else {
                VStack(spacing: 8) {
                    Button {
                        submitAnswer(exercise: exercise)
                    } label: {
                        Text("Check Answer")
                            .font(CatFont.labelLg)
                            .foregroundColor(canSubmitCurrent ? palette.onPrimary : palette.ink2)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                Capsule().fill(canSubmitCurrent ? palette.primary : palette.surface2)
                            )
                    }
                    .disabled(!canSubmitCurrent)
                    .buttonStyle(PressScaleButtonStyle())
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(palette.surface.opacity(0.95))
                .overlay(Rectangle().fill(palette.line).frame(height: 1), alignment: .top)
            }
        }
    }

    // MARK: - Out of Hearts View

    private func outOfHeartsView(stage: LessonStage) -> some View {
        VStack(spacing: 20) {
            Spacer()

            ZStack {
                Circle()
                    .fill(palette.danger.opacity(0.14))
                    .frame(width: 96, height: 96)
                Image(systemName: "heart.slash.fill")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundColor(palette.danger)
            }

            VStack(spacing: 6) {
                Text("Out of Hearts!")
                    .font(CatFont.headlineLg)
                    .foregroundColor(palette.ink)
                Text("You reached 0 hearts on \(stage.title). Refill your hearts and try again to earn stars & XP.")
                    .font(CatFont.bodyMd)
                    .foregroundColor(palette.ink2)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            VStack(spacing: 10) {
                Button {
                    loadStageSession()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.counterclockwise")
                        Text("Refill 5 Hearts & Retry")
                    }
                    .font(CatFont.labelLg)
                    .foregroundColor(palette.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(palette.primary))
                }
                .buttonStyle(PressScaleButtonStyle())

                Button {
                    store.navigate(to: .roadmap)
                } label: {
                    Text("Back to Roadmap")
                        .font(CatFont.labelMd)
                        .foregroundColor(palette.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(palette.surface2))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .padding(.horizontal, 24)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - End-of-Stage Celebration Screen

    private func celebrationView(stage: LessonStage, reward: StageRewardResult) -> some View {
        let nextStage = reward.passed ? nextStageAfter(stage) : nil

        return ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(reward.passed ? palette.primarySoft : palette.surface2)
                            .frame(width: 92, height: 92)
                        Image(systemName: reward.passed ? (stage.isBoss ? "trophy.fill" : "sparkles") : "arrow.clockwise")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(reward.passed ? palette.primary : palette.ink2)
                    }

                    // 1-3 Stars Row
                    HStack(spacing: 10) {
                        ForEach(1...3, id: \.self) { starIdx in
                            let earned = starIdx <= reward.stars
                            Image(systemName: earned ? "star.fill" : "star")
                                .font(.system(size: starIdx == 2 ? 36 : 28, weight: .bold))
                                .foregroundColor(earned ? Color(hex: "#F59E0B") : palette.line)
                                .offset(y: starIdx == 2 ? -6 : 0)
                        }
                    }
                    .padding(.top, 4)

                    Text(reward.passed ? (stage.isBoss ? "Boss Checkpoint Cleared!" : "Stage Complete!") : "Almost There!")
                        .font(CatFont.headlineLg)
                        .foregroundColor(palette.ink)

                    Text("\(stage.title) · \(reward.accuracyPct)% Accuracy")
                        .font(CatFont.bodyMd)
                        .foregroundColor(palette.ink2)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 20)

                if let unlockedLvl = autoUnlockedLevel {
                    HStack(spacing: 10) {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 20))
                            .foregroundColor(palette.onSecondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Level Up Unlocked!")
                                .font(CatFont.titleMd)
                                .foregroundColor(palette.onSecondary)
                            Text("You advanced to \(unlockedLvl) automatically.")
                                .font(CatFont.bodySm)
                                .foregroundColor(palette.onSecondary.opacity(0.9))
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(palette.secondary)
                    )
                }

                // XP Breakdown Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("XP Breakdown")
                            .font(CatFont.titleMd)
                            .foregroundColor(palette.ink)
                        Spacer()
                        Text("+\(reward.totalXp) XP")
                            .font(CatFont.headlineSm)
                            .monospacedDigit()
                            .foregroundColor(palette.primary)
                    }

                    xpRow("Base Stage XP", value: "+\(reward.baseXp)")
                    if reward.comboBonus > 0 {
                        xpRow("Combo Bonus (\(maxCombo)x max)", value: "+\(reward.comboBonus)")
                    }
                    if reward.accuracyBonus > 0 {
                        xpRow("Accuracy Bonus (\(reward.accuracyPct)%)", value: "+\(reward.accuracyBonus)")
                    }
                    if reward.firstClearBonus > 0 {
                        xpRow(stage.isBoss ? "Boss First Clear Bonus" : "First Clear Bonus", value: "+\(reward.firstClearBonus)")
                    }
                }
                .catCard(palette: palette, cornerRadius: 20, padding: 16)

                // Streak & Daily XP Progress Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "flame.fill")
                                .foregroundColor(palette.primary)
                            Text("\(store.streakDays)-Day Streak")
                                .font(CatFont.titleMd)
                                .monospacedDigit()
                                .foregroundColor(palette.ink)
                        }
                        Spacer()
                        if completionStreakUpdate?.streakExtendedToday == true {
                            Text("Extended!")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.onSuccess)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(palette.success))
                        }
                    }

                    if completionStreakUpdate?.freezeUsed == true {
                        Text("A Streak Freeze protected your streak yesterday (\(store.streakFreezes) remaining).")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.primary)
                    }

                    if completionStreakUpdate?.dailyGoalJustReached == true {
                        Text("Daily XP goal reached! Awesome consistency.")
                            .font(CatFont.bodySm)
                            .foregroundColor(palette.success)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("Today's XP Goal")
                                .font(CatFont.labelSm)
                                .foregroundColor(palette.ink2)
                            Spacer()
                            Text("\(store.xpToday) / \(store.dailyXpGoal) XP")
                                .font(CatFont.labelSm)
                                .monospacedDigit()
                                .foregroundColor(palette.primary)
                        }
                        ProgressBarView(
                            progress: Double(store.dailyXpProgressPct) / 100.0,
                            palette: palette,
                            trackColor: palette.surface2,
                            height: 8
                        )
                    }
                }
                .catCard(palette: palette, cornerRadius: 20, padding: 16)

                // Actions
                VStack(spacing: 10) {
                    if let next = nextStage {
                        Button {
                            store.startStagePractice(next.id)
                        } label: {
                            HStack(spacing: 6) {
                                Text("Next: \(next.title)")
                                    .lineLimit(1)
                                Image(systemName: "arrow.right")
                            }
                            .font(CatFont.labelLg)
                            .foregroundColor(palette.onPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(palette.primary))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }

                    if !reward.passed || reward.stars < 3 {
                        Button {
                            loadStageSession()
                        } label: {
                            Text(reward.passed ? "Replay for 3 Stars" : "Retry Stage")
                                .font(CatFont.labelMd)
                                .foregroundColor(palette.onPrimarySoft)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Capsule().fill(palette.primarySoft))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }

                    Button {
                        store.navigate(to: .roadmap)
                    } label: {
                        Text("Back to Roadmap")
                            .font(CatFont.labelMd)
                            .foregroundColor(palette.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Capsule().fill(palette.surface2))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
                .padding(.top, 4)
            }
            .padding(16)
        }
    }

    private func xpRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(CatFont.bodySm)
                .foregroundColor(palette.ink2)
            Spacer()
            Text(value)
                .font(CatFont.labelMd)
                .monospacedDigit()
                .foregroundColor(palette.ink)
        }
    }

    private var emptyStageView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "map.fill")
                .font(.system(size: 36))
                .foregroundColor(palette.primary)
            Text("No stage selected")
                .font(CatFont.headlineSm)
                .foregroundColor(palette.ink)
            Button {
                store.navigate(to: .roadmap)
            } label: {
                Text("Return to Roadmap")
                    .font(CatFont.labelMd)
                    .foregroundColor(palette.onPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(palette.primary))
            }
            .buttonStyle(PressScaleButtonStyle())
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
