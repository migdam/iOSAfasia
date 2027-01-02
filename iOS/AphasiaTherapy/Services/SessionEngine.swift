//
//  SessionEngine.swift
//  AphasiaTherapy
//
//  The course of one session, independent of how it is shown: which exercise is on,
//  how many attempts and cues were used, and what the result is.
//
//  After a wrong answer the next cue appears and the person can try again. That is
//  the point of a cueing hierarchy: the cue should bring out the word, not follow
//  a verdict. Only after a few attempts is the answer modelled.
//

import Foundation

/// The result of one exercise.
struct ExerciseResponse: Codable, Equatable {
    let exerciseId: String
    let answer: String
    let accuracy: AnswerAccuracy
    let attempts: Int
    let cuesUsed: Int
    let timeSpent: Int // in seconds

    /// Answered at the first attempt and without a cue.
    var isIndependent: Bool { accuracy.isCredited && attempts == 1 && cuesUsed == 0 }

    /// What the result says about how well the word is known.
    var outcome: PracticeOutcome {
        guard accuracy.isCredited else { return .missed }
        return isIndependent && accuracy == .correct ? .unaided : .cued
    }

    var asAnswer: ExerciseAnswer {
        ExerciseAnswer(exerciseId: exerciseId, userAnswer: answer, isCorrect: accuracy.isCredited, timeSpent: timeSpent)
    }
}

/// Measures the time spent on an exercise, leaving out the time the app was not in use.
struct Stopwatch {
    private var collected: TimeInterval = 0
    private var runningSince: Date?

    mutating func restart(at now: Date = Date()) {
        collected = 0
        runningSince = now
    }

    mutating func pause(at now: Date = Date()) {
        collected = elapsed(at: now)
        runningSince = nil
    }

    mutating func resume(at now: Date = Date()) {
        if runningSince == nil { runningSince = now }
    }

    func seconds(at now: Date = Date()) -> Int { Int(elapsed(at: now).rounded()) }

    private func elapsed(at now: Date) -> TimeInterval {
        collected + (runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }
}

/// A value type, so a session can be saved and resumed at any point.
struct SessionEngine: Codable, Equatable {
    enum Phase: String, Codable {
        case answering
        /// The exercise is over and its result is shown.
        case feedback
        case finished
    }

    static let maxAttempts = 3
    /// With four options, a third attempt would be little more than elimination.
    static let maxChoiceAttempts = 2

    let session: TherapySession
    private(set) var index = 0
    private(set) var phase: Phase
    private(set) var responses: [ExerciseResponse] = []

    // The exercise that is on:
    private(set) var attempts = 0
    private(set) var revealedCueCount = 0
    /// Options already tried and found wrong.
    private(set) var eliminatedOptions: [String] = []
    /// Accuracy of the latest attempt, nil before the first one.
    private(set) var lastAccuracy: AnswerAccuracy?

    init(session: TherapySession) {
        self.session = session
        phase = session.exercises.isEmpty ? .finished : .answering
    }

    var exercise: Exercise? {
        phase == .finished ? nil : session.exercises[index]
    }

    var isLastExercise: Bool { index == session.exercises.count - 1 }

    /// Whether every exercise has a result, although the last one may still be shown.
    var isComplete: Bool { responses.count == session.exercises.count }

    /// Whether the latest attempt was wrong and another one is possible.
    var isRetrying: Bool { phase == .answering && lastAccuracy == .incorrect }

    func cues(phrasebook: Phrasebook? = nil) -> [Cue] {
        guard let exercise else { return [] }
        return CueGenerator.cues(for: exercise, skill: session.type, language: session.language, phrasebook: phrasebook)
    }

    // MARK: - Answering

    @discardableResult
    mutating func submit(_ answer: String, timeSpent: Int) -> AnswerAccuracy {
        guard phase == .answering, let exercise else { return .incorrect }
        let accuracy = AnswerEvaluator.evaluate(answer, for: exercise, language: session.language)
        attempts += 1
        lastAccuracy = accuracy

        let limit = exercise.isChoice ? Self.maxChoiceAttempts : Self.maxAttempts
        if accuracy.isCredited || attempts >= limit {
            finishExercise(answer: answer, accuracy: accuracy, timeSpent: timeSpent)
        } else {
            if exercise.isChoice { eliminatedOptions.append(answer) }
            revealNextCue()
        }
        return accuracy
    }

    /// Takes the person's own judgement, for when speech cannot be recognised. They
    /// have heard the answer by then, so there is nothing left to retry.
    mutating func rateOwnAnswer(_ accuracy: AnswerAccuracy, timeSpent: Int) {
        guard phase == .answering else { return }
        attempts += 1
        lastAccuracy = accuracy
        finishExercise(answer: "", accuracy: accuracy, timeSpent: timeSpent)
    }

    @discardableResult
    mutating func revealNextCue() -> Cue? {
        let cues = cues()
        guard phase == .answering, revealedCueCount < cues.count else { return nil }
        revealedCueCount += 1
        return cues[revealedCueCount - 1]
    }

    /// Moves on without an answer.
    mutating func skip(timeSpent: Int) {
        guard phase == .answering else { return }
        finishExercise(answer: "", accuracy: .incorrect, timeSpent: timeSpent)
        advance()
    }

    /// Goes to the next exercise once the result has been seen.
    mutating func advance() {
        guard phase == .feedback else { return }
        guard !isLastExercise else { phase = .finished; return }
        index += 1
        phase = .answering
        attempts = 0
        revealedCueCount = 0
        eliminatedOptions = []
        lastAccuracy = nil
    }

    private mutating func finishExercise(answer: String, accuracy: AnswerAccuracy, timeSpent: Int) {
        guard let exercise else { return }
        responses.append(ExerciseResponse(
            exerciseId: exercise.id,
            answer: answer,
            accuracy: accuracy,
            attempts: attempts,
            cuesUsed: revealedCueCount,
            timeSpent: max(0, timeSpent)
        ))
        phase = .feedback
    }

    // MARK: - Results

    var creditedCount: Int { responses.filter(\.accuracy.isCredited).count }
    var independentCount: Int { responses.filter(\.isIndependent).count }
    var cuesUsed: Int { responses.map(\.cuesUsed).reduce(0, +) }

    /// Time spent on the exercises, without the breaks between them.
    var activeSeconds: Int { responses.map(\.timeSpent).reduce(0, +) }

    /// Percentage of exercises answered, with or without help.
    var score: Double {
        session.exercises.isEmpty ? 0 : Double(creditedCount) / Double(session.exercises.count) * 100
    }

    var submission: ProgressSubmission {
        ProgressSubmission(
            sessionId: session.id,
            score: score,
            completedExercises: responses.count,
            totalExercises: session.exercises.count,
            timeSpent: activeSeconds,
            answers: responses.map(\.asAnswer)
        )
    }
}
