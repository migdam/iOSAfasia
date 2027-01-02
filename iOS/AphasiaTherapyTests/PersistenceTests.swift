//
//  PersistenceTests.swift
//  AphasiaTherapyTests
//

import XCTest
@testable import AphasiaTherapy

final class PersistenceTests: XCTestCase {
    private var suite = ""
    private var defaults: UserDefaults!

    override func setUp() {
        suite = "tests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    private var session: TherapySession { SampleContent.sessions(language: "pl")[0] }

    // MARK: Unfinished session

    func testAnUnfinishedSessionContinuesWhereItStopped() throws {
        var engine = SessionEngine(session: session)
        engine.submit(engine.exercise?.correctAnswer ?? "", timeSpent: 4)
        engine.advance()
        engine.submit("nie wiem", timeSpent: 4)
        SessionDraftStore(defaults: defaults).save(engine)

        // A new store, as after the app was closed.
        var resumed = try XCTUnwrap(SessionDraftStore(defaults: defaults).latest()).engine
        XCTAssertEqual(resumed, engine)
        XCTAssertEqual(resumed.index, 1)
        XCTAssertEqual(resumed.revealedCueCount, 1, "cues already shown stay visible")
        resumed.submit(resumed.exercise?.correctAnswer ?? "", timeSpent: 4)
        XCTAssertEqual(resumed.responses.count, 2)
    }

    func testNothingIsSavedBeforeTheFirstAnswerOrAfterTheEnd() {
        let store = SessionDraftStore(defaults: defaults)
        var engine = SessionEngine(session: session)
        store.save(engine)
        XCTAssertNil(store.latest())

        engine.skip(timeSpent: 1)
        store.save(engine)
        XCTAssertNotNil(store.latest())

        while engine.phase != .finished { engine.skip(timeSpent: 1) }
        store.save(engine)
        XCTAssertNil(store.latest(), "a finished session is not offered again")
    }

    func testAnOldDraftExpires() {
        let store = SessionDraftStore(defaults: defaults)
        var engine = SessionEngine(session: session)
        engine.skip(timeSpent: 1)
        let now = Date()
        store.save(engine, now: now)
        XCTAssertNotNil(store.latest(now: now.addingTimeInterval(6 * 24 * 3600)))
        XCTAssertNil(store.latest(now: now.addingTimeInterval(8 * 24 * 3600)))
    }

    private func started(_ index: Int) -> SessionEngine {
        var engine = SessionEngine(session: SampleContent.sessions(language: "pl")[index])
        engine.skip(timeSpent: 1)
        return engine
    }

    func testTryingAnotherSessionDoesNotCostTheUnfinishedOne() {
        let store = SessionDraftStore(defaults: defaults)
        store.save(started(0))
        store.save(started(1))
        XCTAssertEqual(store.latest()?.engine, started(1), "the one left last comes first")
        XCTAssertEqual(store.draft(sessionId: started(0).session.id)?.engine, started(0))

        store.remove(sessionId: started(1).session.id)
        XCTAssertEqual(store.latest()?.engine, started(0))
        store.save(started(0))
        store.remove(sessionId: started(0).session.id)
        XCTAssertNil(store.latest(), "the same session is kept only once")
    }

    func testOnlyAFewUnfinishedSessionsAreKept() {
        let store = SessionDraftStore(defaults: defaults)
        for index in 0...SessionDraftStore.maxEntries { store.save(started(index)) }
        for index in (1...SessionDraftStore.maxEntries).reversed() {
            XCTAssertEqual(store.latest()?.engine, started(index))
            store.remove(sessionId: started(index).session.id)
        }
        XCTAssertNil(store.latest(), "the oldest one had to go")
    }

    // MARK: On a shared device

    private func practice() {
        PracticeStore(defaults: defaults).markDailyPracticeDone()
        LocalProgressStore(defaults: defaults).record(sessionName: "A", type: .mixed, score: 80, timeSpent: 60, exercisesCompleted: 8)
        SessionDraftStore(defaults: defaults).save(started(0))
    }

    private var hasResults: [Bool] {
        [PracticeStore(defaults: defaults).profile.lastDailyPractice != nil,
         LocalProgressStore(defaults: defaults).userProgress().completedSessions > 0,
         SessionDraftStore(defaults: defaults).latest() != nil]
    }

    func testEveryoneSeesOnlyTheirOwnResults() {
        ResultsOwner.change(to: "anna", in: defaults)
        practice()
        XCTAssertEqual(hasResults, [true, true, true])

        ResultsOwner.change(to: nil, in: defaults)
        XCTAssertEqual(hasResults, [false, false, false], "logged out")
        ResultsOwner.change(to: "piotr", in: defaults)
        XCTAssertEqual(hasResults, [false, false, false])
        ResultsOwner.change(to: "anna", in: defaults)
        XCTAssertEqual(hasResults, [true, true, true], "nothing was lost")
    }

    func testLoggingInKeepsWhatWasPracticedWithoutAnAccount() {
        practice()
        ResultsOwner.change(to: "anna", in: defaults)
        XCTAssertEqual(hasResults, [true, true, true])
        ResultsOwner.change(to: nil, in: defaults)
        XCTAssertEqual(hasResults, [false, false, false], "it belongs to Anna now")

        // Later practice without an account is not mixed with hers.
        practice()
        ResultsOwner.change(to: "anna", in: defaults)
        XCTAssertEqual(LocalProgressStore(defaults: defaults).userProgress().completedSessions, 1)
    }

    // MARK: Results waiting to be sent

    private func submission(_ id: String) -> ProgressSubmission {
        ProgressSubmission(sessionId: id, score: 50, completedExercises: 2, totalExercises: 2, timeSpent: 9, answers: [])
    }

    func testResultsWaitForAConnectionAndAreSentInOrder() async {
        let queue = PendingProgressQueue(defaults: defaults)
        queue.add(submission("a"), userId: "u1")
        queue.add(submission("b"), userId: "u1")

        let offline = await queue.sendAll(userId: "u1") { _ in throw URLError(.notConnectedToInternet) }
        XCTAssertEqual(offline, 0)
        XCTAssertEqual(queue.entries(userId: "u1").count, 2, "nothing is lost while offline")

        var received: [String] = []
        let reopened = PendingProgressQueue(defaults: defaults)
        let online = await reopened.sendAll(userId: "u1") { received.append($0.sessionId) }
        XCTAssertEqual(online, 2)
        XCTAssertEqual(received, ["a", "b"])
        XCTAssertTrue(reopened.entries(userId: "u1").isEmpty)
    }

    func testAResultIsNeverSentForAnotherPerson() async {
        let queue = PendingProgressQueue(defaults: defaults)
        queue.add(submission("a"), userId: "u1")
        let sent = await queue.sendAll(userId: "u2") { _ in XCTFail("sent someone else's result") }
        XCTAssertEqual(sent, 0)
        XCTAssertEqual(queue.entries(userId: "u1").count, 1)
    }

    func testAResultTheServerRefusesDoesNotBlockTheOthers() async {
        let queue = PendingProgressQueue(defaults: defaults)
        ["bad", "good"].forEach { queue.add(submission($0), userId: "u1") }
        let sent = await queue.sendAll(userId: "u1") {
            if $0.sessionId == "bad" { throw APIError.httpError(statusCode: 422) }
        }
        XCTAssertEqual(sent, 1)
        XCTAssertTrue(queue.entries(userId: "u1").isEmpty)
    }

    func testWhatHappensAfterEachKindOfError() {
        let verdicts: [(Error, SubmissionVerdict)] = [
            (APIError.httpError(statusCode: 500), .retryLater),
            (APIError.httpError(statusCode: 503), .retryLater),
            (APIError.httpError(statusCode: 429), .retryLater),
            (APIError.httpError(statusCode: 404), .rejected),
            (APIError.unauthorized, .retryLater),
            (URLError(.timedOut), .retryLater),
            (APIError.decodingError(URLError(.unknown)), .sent)
        ]
        for (error, verdict) in verdicts { XCTAssertEqual(SubmissionVerdict(error: error), verdict, "\(error)") }
    }

    func testAResultAddedWhileSendingIsSentAsWell() async {
        let queue = PendingProgressQueue(defaults: defaults)
        queue.add(submission("a"), userId: "u1")
        var received: [String] = []
        await queue.sendAll(userId: "u1") {
            if received.isEmpty { queue.add(self.submission("b"), userId: "u1") }
            received.append($0.sessionId)
        }
        XCTAssertEqual(received, ["a", "b"])
        XCTAssertTrue(queue.entries(userId: "u1").isEmpty)
    }

    /// Home and Progress both ask for this when the app opens.
    func testNothingIsSentTwiceWhenAskedTwice() async {
        let queue = PendingProgressQueue(defaults: defaults)
        queue.add(submission("a"), userId: "u1")
        var received = 0
        await queue.sendAll(userId: "u1") { _ in
            received += 1
            let nested = await queue.sendAll(userId: "u1") { _ in received += 1 }
            XCTAssertEqual(nested, 0)
        }
        XCTAssertEqual(received, 1)
    }

    // MARK: Server and device together

    func testServerAndLocalResultsAreCombined() {
        let now = Date()
        func entry(_ id: String, daysAgo: Double, score: Double) -> SessionHistory {
            SessionHistory(id: id, sessionName: id, score: score, completedAt: now.addingTimeInterval(-daysAgo * 86_400),
                           timeSpent: 60, exercisesCompleted: 6, sessionType: "reading")
        }
        func progress(_ history: [SessionHistory], count: Int, score: Double, streak: Int) -> UserProgress {
            UserProgress(totalSessions: count, completedSessions: count, averageScore: score, totalTimeSpent: count * 60,
                         streak: streak, lastSessionDate: history.first?.completedAt, sessionHistory: history,
                         performanceByType: ["reading": TypePerformance(sessionsCompleted: count, averageScore: score,
                                                                       totalTimeSpent: count * 60, improvement: 0)])
        }
        let remote = progress([entry("server", daysAgo: 1, score: 90)], count: 3, score: 90, streak: 1)
        let local = progress([entry("local", daysAgo: 0, score: 50)], count: 1, score: 50, streak: 1)
        let both = remote.combined(with: local, now: now)
        XCTAssertEqual(both.completedSessions, 4)
        XCTAssertEqual(both.averageScore, 80, accuracy: 0.001)
        XCTAssertEqual(both.streak, 2, "practice on the device continues the streak on the server")
        XCTAssertEqual(both.sessionHistory.map(\.id), ["local", "server"])
        XCTAssertEqual(both.performanceByType["reading"]?.averageScore ?? 0, 80, accuracy: 0.001)

        let nothing = progress([], count: 0, score: 0, streak: 0)
        XCTAssertEqual(nothing.combined(with: nothing, now: now).averageScore, 0)
    }

    func testBuiltInSessionsAreRecognised() {
        let daily = PracticePlanner.dailySession(language: "pl", profile: PracticeProfile())
        XCTAssertTrue(SampleContent.isBuiltIn(daily))
        XCTAssertTrue(SampleContent.isBuiltIn(session))
        let server = TherapySession(id: "42", name: "", description: "", type: .reading, difficulty: .beginner, exercises: [],
                                    estimatedDuration: 5, language: "pl", imageURL: nil)
        XCTAssertFalse(SampleContent.isBuiltIn(server))
    }

    func testLoginErrorsAreExplained() {
        XCTAssertEqual(APIError.messageKey(for: APIError.httpError(statusCode: 401), isRegistering: false), "error_login")
        XCTAssertEqual(APIError.messageKey(for: APIError.httpError(statusCode: 409), isRegistering: true), "error_register")
        XCTAssertEqual(APIError.messageKey(for: APIError.httpError(statusCode: 500), isRegistering: false), "error_general")
        XCTAssertEqual(APIError.messageKey(for: URLError(.cannotConnectToHost), isRegistering: false), "error_connection")
    }

    // MARK: Practice profile

    func testThePracticeProfileIsKept() throws {
        let exercise = session.exercises[0]
        PracticeStore(defaults: defaults).record(.missed, for: exercise, language: "pl")
        PracticeStore(defaults: defaults).markDailyPracticeDone()
        let profile = PracticeStore(defaults: defaults).profile
        XCTAssertEqual(profile.items[exercise.id]?.box, 1)
        XCTAssertEqual(profile.inPracticeCount, 1)
        XCTAssertTrue(profile.isDailyPracticeDone(now: Date()))
    }

    // MARK: Local results

    func testLocalResults() {
        let store = LocalProgressStore(defaults: defaults)
        let now = Date()
        for (daysAgo, score) in [(3, 40.0), (2, 50.0), (1, 70.0), (0, 80.0)] {
            store.record(sessionName: "Co to jest?", type: .wordNaming, score: score, timeSpent: 60, exercisesCompleted: 6,
                         now: Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)!)
        }
        let progress = store.userProgress(now: now)
        XCTAssertEqual(progress.completedSessions, 4)
        XCTAssertEqual(progress.averageScore, 60, accuracy: 0.001)
        XCTAssertEqual(progress.totalTimeSpent, 240)
        XCTAssertEqual(progress.streak, 4)
        XCTAssertEqual(progress.sessionHistory.first?.score, 80, "the latest comes first")
        XCTAssertEqual(progress.performanceByType["word_naming"]?.improvement ?? 0, 30, accuracy: 0.001)
    }

    /// The totals used to stop at 100 sessions, and the days in a row with them.
    func testTotalsKeepGrowing() {
        let store = LocalProgressStore(defaults: defaults)
        let now = Date()
        for day in (0..<150).reversed() {
            for _ in 0..<2 {
                store.record(sessionName: "A", type: .mixed, score: 100, timeSpent: 10, exercisesCompleted: 8,
                             now: Calendar.current.date(byAdding: .day, value: -day, to: now) ?? now)
            }
        }
        let progress = store.userProgress(now: now)
        XCTAssertEqual(progress.completedSessions, 300)
        XCTAssertEqual(progress.streak, 150)
        XCTAssertEqual(progress.totalTimeSpent, 3000)
    }

    func testAStreakSurvivesUntilTheEndOfTheNextDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 3, day: 30, hour: 9))!
        func daysAgo(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: now)! }
        XCTAssertEqual(LocalProgressStore.streak([daysAgo(1), daysAgo(2)], now: now, calendar: calendar), 2,
                       "also across the change to summer time")
        XCTAssertEqual(LocalProgressStore.streak([daysAgo(2), daysAgo(3)], now: now, calendar: calendar), 0)
        XCTAssertEqual(LocalProgressStore.streak([], now: now, calendar: calendar), 0)
    }

    func testResultsSavedByTheFirstVersionStillLoad() throws {
        let old = """
        [{"id": "1", "session_name": "Everyday Naming", "score": 66.7, "completed_at": 700000000, "time_spent": 80,
          "exercises_completed": 3}]
        """
        defaults.set(Data(old.utf8), forKey: "local_progress_history")
        let progress = LocalProgressStore(defaults: defaults).userProgress()
        XCTAssertEqual(progress.completedSessions, 1)
        XCTAssertTrue(progress.performanceByType.isEmpty)
    }

    // MARK: Settings

    func testSettingsAreKept() {
        var preferences = AppPreferences()
        preferences.appearance = .dark
        preferences.speechRate = .verySlow
        preferences.hapticFeedback = false
        preferences.reminderHour = 18
        preferences.save(to: defaults)
        XCTAssertEqual(AppPreferences.load(from: defaults), preferences)
    }

    func testMissingOrBrokenSettingsFallBackOneByOne() throws {
        let stored = #"{"largeText": true, "speechRate": "warp", "someFutureSetting": 1}"#
        defaults.set(Data(stored.utf8), forKey: AppPreferences.storageKey)
        var expected = AppPreferences()
        expected.largeText = true
        XCTAssertEqual(AppPreferences.load(from: defaults), expected)
    }
}
