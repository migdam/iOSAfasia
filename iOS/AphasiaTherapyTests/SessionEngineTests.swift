//
//  SessionEngineTests.swift
//  AphasiaTherapyTests
//

import XCTest
@testable import AphasiaTherapy

final class SessionEngineTests: XCTestCase {

    private func session(_ language: String, _ id: String) throws -> TherapySession {
        try XCTUnwrap(SampleContent.sessions(language: language).first { $0.id == "\(language)-\(id)" }, id)
    }

    private func answer(_ engine: SessionEngine) -> String { engine.exercise?.correctAnswer ?? "" }

    private func wrongOption(_ engine: SessionEngine) -> String {
        engine.exercise?.options?.first {
            $0 != engine.exercise?.correctAnswer && !engine.eliminatedOptions.contains($0)
        } ?? ""
    }

    func testAnsweringEverythingUnaided() throws {
        var engine = SessionEngine(session: try session("pl", "naming-beginner-1"))
        while engine.phase != .finished {
            XCTAssertEqual(engine.submit(answer(engine), timeSpent: 5), .correct)
            XCTAssertEqual(engine.phase, .feedback)
            engine.advance()
        }
        XCTAssertEqual(engine.score, 100)
        XCTAssertEqual(engine.independentCount, 6)
        XCTAssertEqual(engine.cuesUsed, 0)
        XCTAssertEqual(engine.activeSeconds, 30)
        XCTAssertNil(engine.exercise)
    }

    /// The cue used to appear together with a locked answer field.
    func testAfterAMistakeThereIsACueAndAnotherAttempt() throws {
        var engine = SessionEngine(session: try session("pl", "naming-beginner-1"))
        XCTAssertEqual(engine.submit("stół", timeSpent: 3), .incorrect)
        XCTAssertEqual(engine.phase, .answering)
        XCTAssertTrue(engine.isRetrying)
        XCTAssertEqual(engine.revealedCueCount, 1)

        XCTAssertEqual(engine.submit(answer(engine), timeSpent: 9), .correct)
        XCTAssertEqual(engine.phase, .feedback)
        let response = try XCTUnwrap(engine.responses.first)
        XCTAssertEqual(response.attempts, 2)
        XCTAssertEqual(response.cuesUsed, 1)
        XCTAssertFalse(response.isIndependent)
        XCTAssertEqual(response.outcome, .cued)
        XCTAssertEqual(engine.creditedCount, 1, "an answer found with help still counts")
    }

    func testAfterThreeAttemptsTheExerciseEnds() throws {
        var engine = SessionEngine(session: try session("en", "naming-beginner-1"))
        for attempt in 1...3 {
            XCTAssertEqual(engine.phase, .answering, "attempt \(attempt)")
            engine.submit("table", timeSpent: 1)
        }
        XCTAssertEqual(engine.phase, .feedback)
        XCTAssertEqual(engine.responses.map(\.outcome), [.missed])
        XCTAssertEqual(engine.submit("cat", timeSpent: 1), .incorrect, "no more answers once it is over")
        XCTAssertEqual(engine.responses.count, 1)
    }

    func testAWrongChoiceIsRuledOutAndOneMoreIsAllowed() throws {
        var engine = SessionEngine(session: try session("en", "listening-beginner-1"))
        let first = wrongOption(engine)
        engine.submit(first, timeSpent: 1)
        XCTAssertEqual(engine.eliminatedOptions, [first])
        XCTAssertEqual(engine.phase, .answering)
        engine.submit(wrongOption(engine), timeSpent: 1)
        XCTAssertEqual(engine.phase, .feedback)
        XCTAssertEqual(engine.creditedCount, 0)
    }

    func testAskingForCuesStopsAtTheLastOne() throws {
        var engine = SessionEngine(session: try session("en", "naming-beginner-1"))
        var kinds: [Cue.Kind] = []
        while let cue = engine.revealNextCue() { kinds.append(cue.kind) }
        XCTAssertEqual(kinds, engine.cues().map(\.kind))
        XCTAssertEqual(kinds.last, .wholeWord)
        XCTAssertNil(engine.revealNextCue())
        engine.submit(answer(engine), timeSpent: 1)
        XCTAssertEqual(engine.responses.first?.outcome, .cued)
    }

    func testANearMissIsCreditedButNotCountedAsKnown() throws {
        var engine = SessionEngine(session: try session("pl", "naming-intermediate-1"))
        XCTAssertEqual(engine.exercise?.correctAnswer, "jabłko")
        XCTAssertEqual(engine.submit("jabko", timeSpent: 1), .approximate)
        XCTAssertEqual(engine.phase, .feedback)
        XCTAssertEqual(engine.creditedCount, 1)
        XCTAssertEqual(engine.independentCount, 1)
        XCTAssertEqual(engine.responses.first?.outcome, .cued)
    }

    func testSelfRatingAndSkipping() throws {
        var engine = SessionEngine(session: try session("pl", "repetition-beginner-1"))
        engine.rateOwnAnswer(.correct, timeSpent: 4)
        XCTAssertEqual(engine.responses.last?.outcome, .unaided)
        engine.advance()
        engine.rateOwnAnswer(.incorrect, timeSpent: 4)
        XCTAssertEqual(engine.phase, .feedback)
        XCTAssertEqual(engine.responses.last?.outcome, .missed)
        engine.advance()
        engine.skip(timeSpent: 2)
        XCTAssertEqual(engine.index, 3, "skipping goes straight to the next exercise")
        XCTAssertEqual(engine.phase, .answering)
        XCTAssertEqual(engine.responses.map(\.outcome), [.unaided, .missed, .missed])
    }

    func testEachExerciseStartsClean() throws {
        var engine = SessionEngine(session: try session("en", "listening-beginner-1"))
        engine.submit(wrongOption(engine), timeSpent: 1)
        engine.submit(answer(engine), timeSpent: 1)
        engine.advance()
        XCTAssertEqual(engine.attempts, 0)
        XCTAssertEqual(engine.revealedCueCount, 0)
        XCTAssertTrue(engine.eliminatedOptions.isEmpty)
        XCTAssertNil(engine.lastAccuracy)
    }

    func testSkippingTheLastExerciseFinishesTheSession() throws {
        var engine = SessionEngine(session: try session("en", "naming-beginner-1"))
        for _ in 0..<6 { engine.skip(timeSpent: 1) }
        XCTAssertEqual(engine.phase, .finished)
        XCTAssertEqual(engine.score, 0)
        XCTAssertEqual(engine.responses.count, 6)
    }

    func testASessionIsCompleteOnceTheLastResultIsShown() throws {
        var engine = SessionEngine(session: try session("en", "naming-beginner-1"))
        for _ in 0..<5 { engine.skip(timeSpent: 1) }
        XCTAssertTrue(engine.isLastExercise)
        XCTAssertFalse(engine.isComplete)
        engine.submit(engine.exercise?.correctAnswer ?? "", timeSpent: 1)
        XCTAssertEqual(engine.phase, .feedback)
        XCTAssertTrue(engine.isComplete, "nothing is missing, whether or not \"Finish\" is pressed")
    }

    func testASessionWithoutExercisesIsFinished() throws {
        var empty = try session("en", "naming-beginner-1")
        empty.exercises = []
        let engine = SessionEngine(session: empty)
        XCTAssertEqual(engine.phase, .finished)
        XCTAssertNil(engine.exercise)
        XCTAssertEqual(engine.score, 0)
    }

    func testTimeInTheBackgroundIsNotCounted() {
        let start = Date()
        var stopwatch = Stopwatch()
        stopwatch.restart(at: start)
        stopwatch.pause(at: start.addingTimeInterval(10))
        stopwatch.pause(at: start.addingTimeInterval(20)) // pausing twice changes nothing
        stopwatch.resume(at: start.addingTimeInterval(3600))
        stopwatch.resume(at: start.addingTimeInterval(3601))
        XCTAssertEqual(stopwatch.seconds(at: start.addingTimeInterval(3605)), 15)
        stopwatch.restart(at: start.addingTimeInterval(4000))
        XCTAssertEqual(stopwatch.seconds(at: start.addingTimeInterval(4003)), 3)
    }

    func testSubmissionForTheServer() throws {
        var engine = SessionEngine(session: try session("en", "naming-beginner-1"))
        engine.submit(answer(engine), timeSpent: 7)
        engine.advance()
        while engine.phase != .finished { engine.skip(timeSpent: 1) }
        let submission = engine.submission
        XCTAssertEqual(submission.totalExercises, 6)
        XCTAssertEqual(submission.completedExercises, 6)
        XCTAssertEqual(submission.timeSpent, 12)
        XCTAssertEqual(submission.score, 100 / 6, accuracy: 0.001)
        XCTAssertEqual(submission.answers.filter(\.isCorrect).count, 1)
    }
}
