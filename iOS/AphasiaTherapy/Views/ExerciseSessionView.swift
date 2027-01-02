//
//  ExerciseSessionView.swift
//  AphasiaTherapy
//
//  Runs a therapy session, one exercise at a time and full screen.
//
//  Designed around how aphasia is actually treated:
//   - prompts and options can be read aloud (alexia / comprehension support),
//   - answers can be spoken, typed or judged by the person themselves,
//   - after a mistake a cue appears and there is another attempt,
//   - stopping halfway loses nothing.
//

import SwiftUI
import UIKit

/// A session that is shown full screen.
struct ActiveSession: Identifiable {
    let id = UUID()
    let engine: SessionEngine

    init(starting session: TherapySession) {
        engine = SessionEngine(session: session)
    }

    init(resuming draft: SessionDraft) {
        var engine = draft.engine
        // The result of the last exercise has been seen already.
        engine.advance()
        self.engine = engine
    }
}

extension View {
    /// Shows a session full screen.
    func session(_ active: Binding<ActiveSession?>, onClose: @escaping () -> Void = {}) -> some View {
        fullScreenCover(item: active, onDismiss: onClose) { ExerciseSessionView($0) }
            // On a Mac the tabs are part of the window and would stay within reach.
            #if targetEnvironment(macCatalyst)
            .toolbar(active.wrappedValue == nil ? .automatic : .hidden, for: .tabBar)
            #endif
    }
}

struct ExerciseSessionView: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    @EnvironmentObject private var apiClient: APIClient
    @EnvironmentObject private var localizationManager: LocalizationManager
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.theme) private var theme

    @StateObject private var recognizer = SpeechRecognitionService()
    @State private var engine: SessionEngine
    @State private var stopwatch = Stopwatch()
    @State private var isPrepared = false
    @State private var isRecorded = false
    @State private var isAskingToLeave = false

    // The answer being given:
    @State private var answer = ""
    @State private var spokenAnswer: SpokenAnswer?
    @State private var isSelfChecking = false
    /// When the buttons at the bottom last changed. With an unsteady hand, one tap can
    /// become two, and the second would hit whatever has just appeared there.
    @State private var barChangedAt = Date.distantPast
    /// On a phone it takes half of the screen.
    @State private var isKeyboardShown = false

    init(_ active: ActiveSession) {
        _engine = State(initialValue: active.engine)
    }

    private var session: TherapySession { engine.session }
    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.background.ignoresSafeArea())
                .navigationTitle(session.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        if engine.phase != .finished {
                            Button(phrases.text("leave_session"), action: leave)
                                .accessibilityIdentifier("leave")
                        }
                    }
                }
        }
        .task { await prepare() }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                stopwatch.resume()
            } else {
                stopwatch.pause()
            }
            // Nothing is recorded in the background. Someone who went to Settings to allow
            // the microphone finds the button again afterwards.
            if phase == .background { recognizer.cancel() }
        }
        .onDisappear {
            SpeechService.shared.stop()
            recognizer.cancel()
            AudioSession.release()
        }
        .alert(phrases.text("leave_question"), isPresented: $isAskingToLeave) {
            Button(phrases.text("leave_confirm"), role: .destructive, action: close)
            Button(phrases.text("cancel"), role: .cancel) {}
        } message: {
            Text(phrases.text("leave_desc"))
        }
        // A full-screen cover does not take over the text size of the app by itself.
        .modifier(AppAppearance(settings: settings))
    }

    @ViewBuilder
    private var content: some View {
        if !isPrepared {
            ProgressView()
        } else if let exercise = engine.exercise {
            exerciseScreen(exercise)
        } else {
            SessionCompletionView(engine: engine, onClose: close)
        }
    }

    // MARK: - Exercise

    private func exerciseScreen(_ exercise: Exercise) -> some View {
        let cues = engine.cues(phrasebook: localizationManager.contentPhrasebook(for: session.language))
        return ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 16) {
                    SessionProgressBar(current: engine.index + 1, total: session.exercises.count)

                    ExercisePromptView(
                        exercise: exercise,
                        skill: exercise.skill ?? session.type,
                        language: session.language,
                        showsText: showsPromptText(of: exercise),
                        isFinished: engine.phase == .feedback,
                        isCompact: engine.phase == .feedback || engine.revealedCueCount > 0 || isKeyboardShown
                    )

                    // The result, or what helps with the next attempt, sits right above
                    // the answer, where it is seen.
                    VStack(spacing: 12) {
                        if engine.phase == .feedback {
                            AnswerFeedbackView(exercise: exercise, accuracy: engine.lastAccuracy ?? .incorrect)
                        } else {
                            if engine.isRetrying { RetryBanner(isChoice: exercise.isChoice) }
                            RevealedCuesView(cues: Array(cues.prefix(engine.revealedCueCount)), language: session.language)
                        }
                    }
                    .id(Anchor.help)

                    answerArea(for: exercise)
                        .id(Anchor.answer)
                }
                .padding(16)
                .readableWidth(720)
            }
            .onChange(of: engine.revealedCueCount) { _ in keepInView(exercise, scroll) }
            .onChange(of: engine.phase) { _ in keepInView(exercise, scroll) }
            .onChange(of: isSelfChecking) { _ in keepInView(exercise, scroll) }
            .onReceive(keyboard(UIResponder.keyboardWillShowNotification)) { _ in isKeyboardShown = true }
            .onReceive(keyboard(UIResponder.keyboardDidShowNotification)) { _ in keepInView(exercise, scroll) }
            .onReceive(keyboard(UIResponder.keyboardWillHideNotification)) { _ in isKeyboardShown = false }
        }
        // A new exercise starts at the top, with a fresh answer field.
        .id(engine.index)
        .safeAreaInset(edge: .bottom) {
            // Once the answer was heard, only the person's own judgement counts.
            if !isSelfChecking { actionBar(hasMoreCues: engine.revealedCueCount < cues.count) }
        }
    }

    private func keyboard(_ change: Notification.Name) -> NotificationCenter.Publisher {
        NotificationCenter.default.publisher(for: change)
    }

    private enum Anchor { case help, answer }

    /// On a small screen a new cue pushes the answer down, and the keyboard covers it.
    /// Scrolls so that all ways to answer stay in view, with the cues right above them,
    /// or shows the result.
    private func keepInView(_ exercise: Exercise, _ scroll: ScrollViewProxy) {
        // Once the new layout is known.
        DispatchQueue.main.async {
            withAnimation {
                if engine.phase == .answering {
                    scroll.scrollTo(Anchor.answer, anchor: .bottom)
                } else {
                    scroll.scrollTo(Anchor.help, anchor: exercise.isChoice ? .top : .bottom)
                }
            }
        }
    }

    @ViewBuilder
    private func answerArea(for exercise: Exercise) -> some View {
        if exercise.isChoice {
            AnswerChoicesView(
                exercise: exercise,
                language: session.language,
                eliminated: engine.eliminatedOptions,
                isFinished: engine.phase == .feedback,
                selection: $answer
            )
        } else if engine.phase == .answering {
            if isSelfChecking {
                SelfCheckView(
                    // When repeating, the phrase is on the screen already.
                    answer: exercise.isRepetition(in: session) ? nil : exercise.correctAnswer,
                    onListen: { speakAnswer(of: exercise) },
                    onRate: rateOwnAnswer
                )
            } else {
                ProducedAnswerView(
                    recognizer: recognizer,
                    allowsTyping: !exercise.isRepetition(in: session),
                    allowsVoice: SpeechRecognitionService.isSupported(for: session.language),
                    spokenAnswer: spokenAnswer,
                    answer: $answer,
                    onSpeak: { listen(for: exercise) },
                    onSubmit: { submit(answer) },
                    onSelfCheck: { startSelfCheck(of: exercise) }
                )
            }
        }
    }

    /// Always in view: a hint that has to be scrolled to is a hint that is not found.
    private func actionBar(hasMoreCues: Bool) -> some View {
        let hasAnswer = !answer.trimmingCharacters(in: .whitespaces).isEmpty
        return HStack(spacing: 12) {
            if engine.phase == .feedback {
                Button(phrases.text(engine.isLastExercise ? "finish_session" : "next"), action: once(next))
                    .buttonStyle(.primary)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("next")
            } else {
                if hasMoreCues, !recognizer.isActive {
                    // Makes way for "Check" once there is an answer.
                    Button(action: once(revealCue)) {
                        if hasAnswer {
                            Image(systemName: "lightbulb.fill").textStyle(.title2)
                        } else {
                            // Never broken in the middle of the word.
                            Label(phrases.text("hint"), systemImage: "lightbulb.fill")
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle(fillsWidth: !hasAnswer))
                    .accessibilityLabel(phrases.text("hint"))
                    .accessibilityIdentifier("hint")
                }
                if hasAnswer {
                    Button(phrases.text("check_answer"), action: once { submit(answer) })
                        .buttonStyle(.primary)
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("check")
                } else {
                    Button(phrases.text("skip"), action: once(skip))
                        .buttonStyle(.secondary)
                        .accessibilityIdentifier("skip")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .readableWidth(720)
        .background(theme.background.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Divider() }
    }

    private func once(_ action: @escaping () -> Void) -> () -> Void {
        {
            guard Date().timeIntervalSince(barChangedAt) > 0.7 else { return }
            barChangedAt = Date()
            action()
        }
    }

    /// In a listening task the text would take away what is being practiced, so it
    /// appears only as a cue, with the result, or when nothing can be read aloud.
    private func showsPromptText(of exercise: Exercise) -> Bool {
        guard exercise.isAudioFirst else { return true }
        return engine.phase == .feedback
            || engine.cues().prefix(engine.revealedCueCount).contains { $0.kind == .writtenPrompt }
            || !SpeechService.shared.canSpeak(session.language)
    }

    // MARK: - Starting

    private func prepare() async {
        guard !isPrepared else { return }
        // Sessions from the server may arrive without their exercises.
        if let token = authManager.authToken, engine.responses.isEmpty, !SampleContent.isBuiltIn(session),
           let exercises = try? await apiClient.getSessionExercises(token: token, sessionId: session.id),
           !exercises.isEmpty {
            var complete = session
            complete.exercises = exercises
            engine = SessionEngine(session: complete)
        }
        isPrepared = true
        startExercise()
    }

    private func startExercise() {
        answer = ""
        spokenAnswer = nil
        isSelfChecking = false
        guard let exercise = engine.exercise else {
            recordSession()
            return
        }
        stopwatch.restart()

        let skill = exercise.skill ?? session.type
        let needsSound = exercise.isAudioFirst || skill == .repetition
        // Reading aloud would do the work in a reading task.
        // With VoiceOver on, two voices would speak at once.
        let readsAlong = settings.preferences.autoReadAloud && skill != .reading && !UIAccessibility.isVoiceOverRunning
        if needsSound || readsAlong {
            SpeechService.shared.speak(exercise.prompt, languageCode: session.language, delay: 0.4)
        }
    }

    // MARK: - Answering

    private func submit(_ text: String, isSpoken: Bool = false) {
        guard engine.phase == .answering, !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        hideKeyboard()
        recognizer.cancel()
        SpeechService.shared.stop()
        spokenAnswer = isSpoken ? .heard(text) : nil
        let cuesBefore = engine.revealedCueCount
        let accuracy = engine.submit(text, timeSpent: stopwatch.seconds())
        FeedbackService.shared.answered(accuracy)
        barChangedAt = Date()
        answer = engine.phase == .feedback ? text : ""

        if engine.phase == .feedback {
            finishExercise(accuracy)
        } else {
            announce(phrases.text(engine.exercise?.isChoice == true ? "try_another" : "try_with_hint"))
            if engine.revealedCueCount > cuesBefore, !UIAccessibility.isVoiceOverRunning {
                speakLatestCue(delay: 0.7)
            }
        }
    }

    private func listen(for exercise: Exercise) {
        spokenAnswer = nil
        answer = ""
        recognizer.start(
            language: session.language,
            expected: [exercise.correctAnswer].compactMap { $0 } + (exercise.acceptedAnswers ?? []),
            isExpected: { readings in
                AnswerEvaluator.best(of: readings, for: exercise, language: session.language).accuracy == .correct
            },
            onResult: { readings in
                guard engine.exercise?.id == exercise.id, engine.phase == .answering else { return }
                guard !readings.isEmpty else {
                    // Silence is not a wrong answer.
                    spokenAnswer = .nothing
                    return
                }
                let best = AnswerEvaluator.best(of: readings, for: exercise, language: session.language)
                submit(best.text, isSpoken: true)
            }
        )
    }

    private func startSelfCheck(of exercise: Exercise) {
        hideKeyboard()
        recognizer.cancel()
        answer = ""
        isSelfChecking = true
        speakAnswer(of: exercise)
    }

    private func rateOwnAnswer(_ accuracy: AnswerAccuracy) {
        SpeechService.shared.stop()
        engine.rateOwnAnswer(accuracy, timeSpent: stopwatch.seconds())
        FeedbackService.shared.answered(accuracy)
        barChangedAt = Date()
        isSelfChecking = false
        finishExercise(accuracy, isAnswerKnown: true)
    }

    private func revealCue() {
        if engine.revealNextCue() != nil { speakLatestCue(delay: 0.1) }
    }

    private func speakLatestCue(delay: TimeInterval) {
        guard let cue = engine.cues().prefix(engine.revealedCueCount).last, cue.isMeantToBeHeard,
              let spoken = cue.spoken else { return }
        SpeechService.shared.speak(
            spoken, languageCode: session.language, slower: cue.kind == .slowModel, delay: delay
        )
    }

    private func finishExercise(_ accuracy: AnswerAccuracy, isAnswerKnown: Bool = false) {
        recordExercise()
        let result = phrases.text(accuracy.localizationKey)
        guard accuracy != .correct, !isAnswerKnown, let exercise = engine.exercise,
              let correct = exercise.correctAnswer else {
            announce(result)
            return
        }
        announce("\(result) \(phrases.fill("answer_is", ["answer": correct]))")
        // Let the right word, in its sentence if there is one, be the last thing heard.
        if !UIAccessibility.isVoiceOverRunning {
            SpeechService.shared.speak(exercise.completedPrompt ?? correct, languageCode: session.language, delay: 0.7)
        }
    }

    private func speakAnswer(of exercise: Exercise) {
        SpeechService.shared.speak(exercise.correctAnswer ?? "", languageCode: session.language)
    }

    private func announce(_ text: String) {
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    // MARK: - Moving on

    private func next() {
        SpeechService.shared.stop()
        engine.advance()
        startExercise()
    }

    private func skip() {
        SpeechService.shared.stop()
        recognizer.cancel()
        hideKeyboard()
        engine.skip(timeSpent: stopwatch.seconds())
        recordExercise()
        startExercise()
    }

    private func leave() {
        if settings.preferences.autoSave || engine.responses.isEmpty || isRecorded {
            close()
        } else {
            isAskingToLeave = true
        }
    }

    private func close() {
        dismiss()
    }

    // MARK: - Recording

    private func recordExercise() {
        guard let response = engine.responses.last,
              let exercise = session.exercises.first(where: { $0.id == response.exerciseId }) else { return }
        if exercise.skill != nil {
            PracticeStore.shared.record(response.outcome, for: exercise, language: session.language)
        }
        if engine.isComplete {
            // Not only after "Finish": the person may well stop at the last result.
            recordSession()
        } else if settings.preferences.autoSave {
            SessionDraftStore.shared.save(engine)
        }
    }

    private func recordSession() {
        guard !isRecorded, !engine.responses.isEmpty else { return }
        isRecorded = true
        SessionDraftStore.shared.remove(sessionId: session.id)
        if session.id == PracticePlanner.dailySessionId(language: session.language) {
            PracticeStore.shared.markDailyPracticeDone()
        }

        if let token = authManager.authToken, let userId = authManager.currentUser?.id, !SampleContent.isBuiltIn(session) {
            // Stored first and removed once sent, so it survives a lost connection.
            PendingProgressQueue.shared.add(engine.submission, userId: userId)
            Task { await apiClient.sendPendingProgress(userId: userId, token: token) }
        } else {
            LocalProgressStore.shared.record(
                sessionName: session.name,
                type: session.type,
                score: engine.score,
                timeSpent: engine.activeSeconds,
                exercisesCompleted: engine.responses.count
            )
        }
    }
}

extension AnswerAccuracy {
    /// Key of the text shown as the result.
    var localizationKey: String {
        switch self {
        case .correct: return "correct"
        case .approximate: return "almost"
        case .incorrect: return "incorrect"
        }
    }
}

struct ExerciseSessionView_Previews: PreviewProvider {
    static var previews: some View {
        ExerciseSessionView(ActiveSession(starting: SampleContent.sessions(language: "pl")[0]))
            .environmentObject(AuthenticationManager())
            .environmentObject(APIClient())
            .environmentObject(LocalizationManager())
            .environmentObject(SettingsStore.shared)
    }
}
