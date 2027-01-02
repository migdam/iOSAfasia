//
//  AppTests.swift
//  AphasiaTherapyTests
//
//  The parts that need Apple frameworks: the network, the interface language and
//  speech. These run in Xcode only.
//

#if canImport(UIKit)
import AVFoundation
import UIKit
import XCTest
@testable import AphasiaTherapy

/// Answers requests in place of the server.
private final class ServerStub: URLProtocol {
    struct Request { let method: String, path: String, authorization: String?, body: Data }

    /// Status and body for a path, or nil when there is no connection.
    static var respond: (Request) -> (status: Int, body: String)? = { _ in nil }
    static var received: [Request] = []

    static func client() -> APIClient {
        received = []
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ServerStub.self]
        return APIClient(baseURL: "http://server.test", configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let received = Request(
            method: request.httpMethod ?? "", path: request.url?.path ?? "",
            authorization: request.value(forHTTPHeaderField: "Authorization"), body: Self.body(of: request)
        )
        Self.received.append(received)
        guard let answer = Self.respond(received), let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: answer.status, httpVersion: nil, headerFields: nil) else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(answer.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    /// By the time a request gets here, its body has become a stream.
    private static func body(of request: URLRequest) -> Data {
        guard let stream = request.httpBodyStream else { return request.httpBody ?? Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(contentsOf: buffer[0..<count])
        }
        return data
    }
}

@MainActor
final class AppTests: XCTestCase {
    private let userId = "test-\(UUID().uuidString)"

    private let emptyProgress = """
    {"total_sessions": 2, "completed_sessions": 2, "average_score": 75, "total_time_spent": 300, "streak": 1,
     "last_session_date": "2026-01-05T10:00:00.123Z", "session_history": [], "performance_by_type": {}}
    """

    override func setUp() async throws {
        PendingProgressQueue.shared.clear()
    }

    override func tearDown() async throws {
        PendingProgressQueue.shared.clear()
    }

    private func loggedIn(_ client: APIClient) -> AuthenticationManager {
        let manager = AuthenticationManager(apiClient: client)
        manager.authToken = "token"
        manager.currentUser = User(id: userId, email: "", name: "Anna", preferredLanguage: "pl", createdAt: Date(), updatedAt: Date())
        return manager
    }

    private func finishSessionOffline() {
        var engine = SessionEngine(session: TherapySession(
            id: "42", name: "Z serwera", description: "", type: .reading, difficulty: .beginner,
            exercises: SampleContent.sessions(language: "pl")[0].exercises, estimatedDuration: 5, language: "pl", imageURL: nil
        ))
        while engine.phase != .finished { engine.skip(timeSpent: 1) }
        PendingProgressQueue.shared.add(engine.submission, userId: userId)
    }

    // MARK: Results

    func testAResultFinishedOfflineReachesTheServerLater() async throws {
        let client = ServerStub.client()
        let results = ProgressModel()
        finishSessionOffline()

        ServerStub.respond = { _ in nil }
        await results.load(using: loggedIn(client), client)
        XCTAssertEqual(results.status, .offline)
        XCTAssertEqual(results.waitingCount, 1)
        XCTAssertNotNil(results.progress, "there is always something to show")

        ServerStub.received = []
        ServerStub.respond = { [emptyProgress] in $0.method == "POST" ? (201, "{}") : (200, emptyProgress) }
        await results.load(using: loggedIn(client), client)
        XCTAssertEqual(results.status, .upToDate)
        XCTAssertEqual(results.waitingCount, 0)

        let sent = ServerStub.received.filter { $0.method == "POST" }
        XCTAssertEqual(sent.map(\.path), ["/therapy/sessions/42/progress"])
        XCTAssertEqual(sent.first?.authorization, "Bearer token")
        let body = try XCTUnwrap(sent.first).body
        let submission = try JSONDecoder().decode(ProgressSubmission.self, from: body)
        XCTAssertEqual(submission.totalExercises, 6)
    }

    func testAnExpiredLoginKeepsTheResultAndSaysSo() async {
        let client = ServerStub.client()
        let results = ProgressModel()
        finishSessionOffline()
        ServerStub.respond = { _ in (401, "") }
        await results.load(using: loggedIn(client), client)
        XCTAssertEqual(results.status, .loginNeeded)
        XCTAssertEqual(results.waitingCount, 1)
    }

    func testGuestsNeverContactTheServer() async {
        let client = ServerStub.client()
        let manager = loggedIn(client)
        manager.authToken = nil
        let results = ProgressModel()
        await results.load(using: manager, client)
        XCTAssertTrue(ServerStub.received.isEmpty)
        XCTAssertEqual(results.status, .upToDate)
    }

    func testSavingTheProfileReportsFailure() async {
        let client = ServerStub.client()
        let profile = UserProfile(name: "A", email: "a@b.pl", preferredLanguage: "pl", settings: .default)
        ServerStub.respond = { _ in (500, "") }
        let saved = await loggedIn(client).updateProfile(profile)
        XCTAssertFalse(saved, "it used to say \"Profile Updated\" whatever happened")
    }

    // MARK: Language and speech

    func testTheInterfaceAndTheExerciseCanUseDifferentLanguages() {
        let manager = LocalizationManager()
        let saved = manager.currentLanguage
        defer { manager.currentLanguage = saved }

        manager.currentLanguage = .english
        XCTAssertEqual(manager.localize("next"), "Next")
        XCTAssertEqual(manager.contentPhrasebook(for: "pl").text("cue_syllables"), "Sylaby")
        manager.currentLanguage = .polish
        XCTAssertEqual(manager.localize("next"), "Dalej")
        manager.currentLanguage = .spanish
        XCTAssertEqual(manager.localize("next"), "Next", "English until it is translated")
    }

    func testEveryLanguageHasASpeechTag() {
        for language in Language.withBuiltInContent {
            XCTAssertTrue(SpeechService.bcp47(for: language.rawValue).hasPrefix("\(language.rawValue)-"), language.rawValue)
        }
    }

    /// Through the audio session and the synthesizer, and back.
    @MainActor
    func testReadingAloudStartsAndEnds() async throws {
        let speech = SpeechService.shared
        try XCTSkipUnless(speech.canSpeak("pl"), "no Polish voice here")
        // On some test machines there is nothing to hear it with, and it never ends.
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs.map(\.portType)
        try XCTSkipIf(outputs.allSatisfy { $0 == .virtual }, "no real audio output here")
        speech.speak("kot", languageCode: "pl")
        XCTAssertTrue(speech.isSpeaking)
        for _ in 0..<400 where speech.isSpeaking { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertFalse(speech.isSpeaking, "still reading after 40 s, through \(outputs.map(\.rawValue))")
    }

    /// The microphone would hear the app itself and might take that for the answer.
    @MainActor
    func testReadingAloudEndsListening() throws {
        try XCTSkipUnless(SpeechService.shared.canSpeak("pl"), "no Polish voice here")
        setenv("UITEST_SPEECH", "kot", 1)
        defer {
            unsetenv("UITEST_SPEECH")
            SpeechService.shared.stop()
        }
        let recognizer = SpeechRecognitionService()
        recognizer.start(language: "pl", expected: ["kot"], isExpected: { _ in true }, onResult: { XCTFail("heard \($0)") })
        XCTAssertEqual(recognizer.state, .listening)
        SpeechService.shared.speak("kot", languageCode: "pl")
        XCTAssertEqual(recognizer.state, .idle)
    }

    func testPermissionTextsExistInBothLanguages() throws {
        for language in Language.withBuiltInContent {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"), language.rawValue)
            let bundle = try XCTUnwrap(Bundle(path: path))
            for key in ["NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription"] {
                XCTAssertNotNil(Bundle.main.object(forInfoDictionaryKey: key), key)
                XCTAssertNotEqual(bundle.localizedString(forKey: key, value: key, table: "InfoPlist"), key, language.rawValue)
            }
        }
    }

    // MARK: Icon

    /// Without one the App Store refuses the app, and it is hard to find on the device.
    func testTheAppHasAnIcon() throws {
        #if targetEnvironment(macCatalyst)
        let file = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") as? String)
        let name = (file as NSString).deletingPathExtension
        XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "icns"), file)
        #else
        let icons = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let primary = try XCTUnwrap(icons["CFBundlePrimaryIcon"] as? [String: Any])
        let file = try XCTUnwrap((primary["CFBundleIconFiles"] as? [String])?.last)
        XCTAssertNotNil(UIImage(named: file), file)
        #endif
    }

    // MARK: Days

    func testTheNextMorningIsANewDayEvenIfTheAppStayedOpen() throws {
        let notifications = NotificationCenter()
        let evening = try XCTUnwrap(DateComponents(calendar: .current, year: 2026, month: 3, day: 3, hour: 23).date)
        var now = evening
        let clock = DayClock(notifications: notifications, now: { now })
        func expectNewDay(after change: Notification.Name, _ line: UInt = #line) {
            notifications.post(name: change, object: nil)
            let delivered = expectation(description: "delivered on the main thread")
            DispatchQueue.main.async { delivered.fulfill() }
            wait(for: [delivered], timeout: 10)
            XCTAssertEqual(clock.today, Calendar.current.startOfDay(for: now), line: line)
        }
        expectNewDay(after: UIApplication.didBecomeActiveNotification)
        now = evening.addingTimeInterval(10 * 3600)
        expectNewDay(after: UIApplication.didBecomeActiveNotification)
        now = evening.addingTimeInterval(34 * 3600)
        expectNewDay(after: .NSCalendarDayChanged)
    }

    func testTimeRanges() {
        let now = Date()
        func daysAgo(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }
        XCTAssertTrue(TimeRange.week.contains(daysAgo(6), now: now))
        XCTAssertFalse(TimeRange.week.contains(daysAgo(8), now: now))
        XCTAssertTrue(TimeRange.month.contains(daysAgo(29), now: now))
        XCTAssertFalse(TimeRange.year.contains(daysAgo(400), now: now))
        XCTAssertTrue(TimeRange.all.contains(daysAgo(4000), now: now))
    }
}
#endif
