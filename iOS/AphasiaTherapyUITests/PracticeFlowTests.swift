//
//  PracticeFlowTests.swift
//  AphasiaTherapyUITests
//
//  Uses the app the way a person would. Every test starts from a clean state and
//  leaves screenshots in the test results.
//

import XCTest

final class PracticeFlowTests: XCTestCase {
    private var app: XCUIApplication!

    /// How long something may take that should appear at once. The machines that run these
    /// tests can be very slow; on a fast one, nothing waits this long.
    private let patience: TimeInterval = 30

    /// For a few minutes after it was started, a simulator is slow and taps get lost. This
    /// opens the list of exercises until it works, so that no test has to wait for that.
    override class func setUp() {
        let app = XCUIApplication()
        app.launchEnvironment = ["UITEST_RESET": "1"]
        let end = Date().addingTimeInterval(300)
        var isReady = false
        while !isReady, Date() < end {
            app.launch()
            for name in ["practice-without-account", "browse"] {
                let button = app.buttons[name].firstMatch
                if button.waitForExistence(timeout: 60), button.isHittable { button.tap() }
            }
            let sessions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'session-'"))
            isReady = sessions.firstMatch.waitForExistence(timeout: 20)
        }
        app.terminate()
    }

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    // MARK: - Practicing

    func testNamingAPictureWithAHint() {
        launch()
        capture("1 First screen")
        enterWithoutAccount()
        capture("2 Home")

        open(session: "pl-naming-beginner-1")
        XCTAssertEqual(text("prompt").label, "Co to jest?")
        XCTAssertEqual(app.images["picture"].label, "Do nazwania", "VoiceOver must not give the answer away")
        capture("3 Naming")

        type("stół")
        XCTAssertTrue(text("retry").waitForExistence(timeout: patience), "a wrong answer leaves room for another attempt")
        XCTAssertTrue(any("cue").label.contains("To zwierzę domowe."))
        settle(any("cue"))
        capture("4 Second attempt with a hint")
        XCTAssertTrue(any("cue").isHittable, "the cue must be in view without scrolling")
        XCTAssertTrue(app.textFields["answer-field"].isHittable, "and so must the answer field")
        XCTAssertTrue(button("hint").isHittable, "and the button for the next hint")

        type("kot")
        expectResult("Dobrze!")
        XCTAssertTrue(app.staticTexts["kot"].exists, "the word belongs with the picture")
        capture("5 Right")

        // One tap can become two, and "Skip" appears right where "Next" was.
        waitUntilTapsCount()
        button("next").coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)).doubleTap()
        waitUntilTapsCount()
        XCTAssertTrue(app.staticTexts["Pytanie 2 z 6"].exists, "the second tap must not skip a question")

        skip(2...6, of: 6)
        XCTAssertTrue(text("session-complete").waitForExistence(timeout: patience))
        capture("6 Session complete")

        press("done")
        openTab("Postępy")
        XCTAssertTrue(app.staticTexts["Wyniki w czasie"].waitForExistence(timeout: patience))
        capture("7 Progress")
    }

    func testAnsweringByVoice() {
        launch(speech: "to jest kot")
        enterWithoutAccount()
        open(session: "pl-naming-beginner-1")
        button("say-it").tap()
        XCTAssertTrue(button("stop-recording").waitForExistence(timeout: patience))
        capture("Speaking")
        expectResult("Dobrze!")
    }

    func testSilenceIsNotAWrongAnswer() {
        launch(speech: "")
        enterWithoutAccount()
        open(session: "pl-naming-beginner-1")
        button("say-it").tap()
        XCTAssertTrue(text("voice-note").waitForExistence(timeout: patience))
        XCTAssertEqual(text("voice-note").label, "Nic nie było słychać. Spróbuj ponownie.")
        XCTAssertFalse(text("retry").exists)
        XCTAssertTrue(button("say-it").exists)
    }

    func testRepeatingAPhraseAndCheckingYourself() {
        launch()
        enterWithoutAccount()
        open(session: "pl-repetition-intermediate-1", level: "Średnie")
        XCTAssertEqual(text("prompt").label, "Dzień dobry.")
        XCTAssertFalse(app.textFields["answer-field"].exists, "repeating is about speaking")
        capture("Repeating")
        button("self-check").tap()
        capture("Checking yourself")
        reach(button("self_check_almost")).tap()
        expectResult("Prawie!")
    }

    func testListeningKeepsTheTextHidden() {
        launch()
        enterWithoutAccount()
        open(session: "pl-listening-beginner-1")
        XCTAssertTrue(button("option-3").waitForExistence(timeout: patience))
        XCTAssertFalse(text("prompt").exists, "the word would turn listening into reading")
        capture("Listening")

        let options = (0..<4).map { button("option-\($0)") }
        let wrong = options.first { $0.label != "kot" }!
        reach(wrong).tap()
        press("check")
        XCTAssertTrue(text("retry").waitForExistence(timeout: patience))
        XCTAssertFalse(wrong.isEnabled, "a wrong picture is ruled out")

        reach(options.first { $0.label == "kot" }!).tap()
        press("check")
        expectResult("Dobrze!")
        XCTAssertEqual(text("prompt").label, "kot")
        capture("Listening result")
    }

    func testStoppingAndContinuingLater() {
        launch()
        enterWithoutAccount()
        reach(button("start-daily")).tap()
        XCTAssertTrue(app.staticTexts["Pytanie 1 z 8"].waitForExistence(timeout: patience))
        capture("Daily practice")
        skip(1...2, of: 8)
        XCTAssertTrue(app.staticTexts["Pytanie 3 z 8"].waitForExistence(timeout: patience))
        button("leave").tap()
        XCTAssertTrue(button("resume").waitForExistence(timeout: patience))

        // Also after the app was closed.
        app.terminate()
        launch(reset: false)
        XCTAssertTrue(button("resume").waitForExistence(timeout: patience), "no need to choose guest mode again")
        capture("Continue where you stopped")
        button("resume").tap()
        XCTAssertTrue(app.staticTexts["Pytanie 3 z 8"].waitForExistence(timeout: patience))
    }

    func testStoppingAtTheLastResultLosesNothing() {
        launch()
        enterWithoutAccount()
        open(session: "pl-naming-beginner-1")

        // Someone starts to type and then prefers to check themselves.
        write("ko")
        settle(button("self-check"))
        capture("Typing")
        XCTAssertTrue(button("self-check").isHittable, "all ways to answer must stay above the keyboard")
        #if !targetEnvironment(macCatalyst)
        XCTAssertGreaterThanOrEqual(app.images["picture"].frame.minY, app.navigationBars["Nazwij obrazek 1"].frame.maxY - 8,
                                    "and so must what is to be named")
        #endif
        button("self-check").tap()
        XCTAssertTrue(button("self_check_yes").waitForExistence(timeout: patience))
        XCTAssertFalse(button("check").exists, "what was typed before is not an answer")
        XCTAssertFalse(button("skip").exists)
        capture("Checking yourself after typing")
        reach(button("self_check_yes")).tap()
        expectResult("Dobrze!")
        press("next")

        skip(2...5, of: 6)
        XCTAssertTrue(app.staticTexts["Pytanie 6 z 6"].waitForExistence(timeout: patience))
        type("slonce")
        expectResult("Dobrze!")
        button("leave").tap()
        openTab("Start")
        XCTAssertTrue(app.staticTexts["Ostatnie sesje"].waitForExistence(timeout: patience), "the session counts")
        XCTAssertFalse(button("resume").exists, "nothing is left to do")
        capture("Home after a session")
    }

    // MARK: - Finding an exercise

    func testTheListScrolls() {
        launch()
        enterWithoutAccount()
        openList()
        let first = button("session-pl-naming-beginner-1")
        let start = first.frame.minY
        capture("List")
        for _ in 0..<3 { scrollDown() }
        capture("List after scrolling")
        XCTAssertTrue(!first.exists || first.frame.minY < start - 50,
                      "still at \(first.frame.minY), started at \(start), window \(app.windows.firstMatch.frame)")
    }

    func testTheTabsShowWhereYouAre() {
        launch()
        enterWithoutAccount()
        var selected = [selectedTab()]
        openList()
        selected.append(selectedTab())
        capture("Tabs after opening the list")

        openTab("Start")
        let isBackHome = button("start-daily").waitForExistence(timeout: patience)
        selected.append(selectedTab())
        capture("Tabs after going back")
        XCTAssertEqual(selected, ["Start", "Ćwiczenia", "Start"])
        XCTAssertTrue(isBackHome)
    }

    func testTheListCanBeFiltered() {
        launch()
        enterWithoutAccount()
        openList()
        button("Trudne").tap()
        XCTAssertTrue(button("session-pl-naming-advanced-1").waitForExistence(timeout: patience))
        XCTAssertFalse(button("session-pl-naming-beginner-1").exists)
        capture("Filtered list")
    }

    // MARK: - Languages and settings

    func testEnglish() {
        launch(language: "en")
        enterWithoutAccount()
        open(session: "en-reading-beginner-1")
        XCTAssertEqual(text("prompt").label, "bread")
        XCTAssertTrue(app.staticTexts["Read. Tap the picture."].exists)
        XCTAssertFalse(button("listen").exists, "hearing the word would do the reading")
        capture("English")
    }

    func testSettingsAreRemembered() {
        launch()
        enterWithoutAccount()
        openTab("Ustawienia")
        let largeText = app.switches["large-text"]
        XCTAssertTrue(largeText.waitForExistence(timeout: patience))
        capture("Settings")
        XCTAssertEqual(largeText.value as? String, "0")
        largeText.switches.firstMatch.exists ? largeText.switches.firstMatch.tap() : largeText.tap()
        XCTAssertEqual(app.switches["large-text"].value as? String, "1")

        app.terminate()
        launch(reset: false)
        openTab("Ustawienia")
        XCTAssertTrue(app.switches["large-text"].waitForExistence(timeout: patience))
        XCTAssertEqual(app.switches["large-text"].value as? String, "1")
        capture("Settings with large text")
    }

    /// The exercise opens in a layer of its own that does not take over the text size.
    func testLargeTextAlsoAppliesToExercises() {
        func promptHeight(_ preferences: String) -> CGFloat {
            launch(preferences: preferences)
            enterWithoutAccount()
            open(session: "pl-naming-beginner-1")
            return text("prompt").frame.height
        }
        let normal = promptHeight("{}")
        let large = promptHeight(#"{"largeText": true}"#)
        capture("Exercise with large text")
        XCTAssertGreaterThan(large, normal * 1.15)
    }

    // MARK: - Accessibility

    func testLightModeIsAccessible() throws {
        try auditMainScreens(preferences: "{}", name: "Light")
    }

    func testDarkModeWithLargeTextIsAccessible() throws {
        try auditMainScreens(preferences: #"{"appearance": "dark", "largeText": true}"#, name: "Dark, large text")
    }

    func testHighContrastIsAccessible() throws {
        try auditMainScreens(preferences: #"{"appearance": "light", "highContrast": true}"#, name: "High contrast")
    }

    private func auditMainScreens(preferences: String, name: String) throws {
        launch(preferences: preferences)
        continueAfterFailure = true
        try audit("\(name): first screen")
        enterWithoutAccount()
        try audit("\(name): home")
        open(session: "pl-naming-beginner-1")
        XCTAssertTrue(button("hint").waitForExistence(timeout: patience))
        reach(button("hint")).tap()
        try audit("\(name): exercise")
        type("kot")
        expectResult("Dobrze!")
        try audit("\(name): result")
    }

    /// Apple's own checks for contrast, the size of controls, and missing labels.
    private func audit(_ screen: String) throws {
        capture(screen)
        #if !targetEnvironment(macCatalyst)
        // On a Mac the audit also reports parts of the window that belong to the system,
        // and what is hidden behind an exercise.
        guard #available(iOS 17.0, *) else { return }
        try app.performAccessibilityAudit(for: [.contrast, .hitRegion, .sufficientElementDescription, .trait]) { issue in
            let element = issue.element.map { "\($0.elementType.rawValue) \"\($0.label)\" \($0.frame)" } ?? "unknown element"
            XCTFail("\(screen): \(issue.compactDescription) – \(element)")
            return true // reported above, with more detail
        }
        #endif
    }

    // MARK: - Helpers

    private func launch(
        language: String = "pl",
        reset: Bool = true,
        speech: String? = nil,
        preferences: String? = nil
    ) {
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
        app.launchEnvironment = ["UITEST_RESET": reset ? "1" : "0"]
        app.launchEnvironment["UITEST_SPEECH"] = speech
        app.launchEnvironment["UITEST_PREFERENCES"] = preferences
        app.launch()
    }

    private func enterWithoutAccount() {
        XCTAssertTrue(button("practice-without-account").waitForExistence(timeout: patience))
        button("practice-without-account").tap()
        XCTAssertTrue(button("start-daily").waitForExistence(timeout: 60))
    }

    /// Opens the list of all exercises.
    private func openList(language: String = "pl") {
        let first = button("session-\(language)-naming-beginner-1")
        reach(button("browse")).tap()
        // On a busy machine a tap can come to nothing. A person would tap once more.
        if !first.waitForExistence(timeout: patience), button("browse").isHittable { button("browse").tap() }
        XCTAssertTrue(first.waitForExistence(timeout: 60))
    }

    /// Opens a session from the list, after choosing a level if one is given.
    private func open(session: String, level: String? = nil) {
        openList(language: String(session.prefix(2)))
        if let level { button(level).tap() }
        reach(button("session-\(session)")).tap()
        XCTAssertTrue(button("skip").waitForExistence(timeout: 60))
    }

    /// Scrolls down until the element can be tapped.
    @discardableResult
    private func reach(_ element: XCUIElement) -> XCUIElement {
        for _ in 0..<40 where !(element.exists && element.isHittable) { scrollDown() }
        if !(element.exists && element.isHittable) { capture("Cannot reach it") }
        XCTAssertTrue(element.exists && element.isHittable, "cannot reach \(element)")
        settle(element)
        return element
    }

    private func scrollDown() {
        #if targetEnvironment(macCatalyst)
        // Has to be sent to the list; the window does not pass it on.
        let lists = app.scrollViews.allElementsBoundByIndex + app.collectionViews.allElementsBoundByIndex
        lists.filter(\.isHittable).max { $0.frame.height < $1.frame.height }?.scroll(byDeltaX: 0, deltaY: -200)
        #else
        app.swipeUp(velocity: .slow)
        #endif
    }

    /// Waits until the element has stopped moving, or a tap could land next to it.
    private func settle(_ element: XCUIElement) {
        var last = CGRect.null
        for _ in 0..<20 {
            let frame = element.frame
            if frame == last { return }
            last = frame
            Thread.sleep(forTimeInterval: 0.2)
        }
    }

    private func type(_ answer: String) {
        write(answer)
        XCTAssertTrue(button("check").waitForExistence(timeout: patience))
        settle(button("check"))
        press("check")
    }

    /// Types one letter after the other, like a person. All at once, a busy machine loses
    /// some of them.
    private func write(_ answer: String) {
        let field = reach(app.textFields["answer-field"])
        field.tap()
        var typed = ""
        for letter in answer.map(String.init) {
            if typed.isEmpty {
                // A tap can come to nothing. Then there is no cursor, and a person would tap
                // once more.
                tolerating("the first tap may come to nothing") { field.typeText(letter) }
                if !wait(for: 5, until: { field.value as? String == letter }) {
                    field.tap()
                    field.typeText(letter)
                }
            } else {
                field.typeText(letter)
            }
            typed += letter
            XCTAssertTrue(wait(for: patience, until: { field.value as? String == typed }),
                          "typed \"\(typed)\", but the field says \"\(field.value ?? "")\"")
        }
    }

    private func wait(for seconds: TimeInterval, until condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while !condition() {
            guard Date() < end else { return false }
            Thread.sleep(forTimeInterval: 0.1)
        }
        return true
    }

    /// Goes on when something fails that says nothing about the app.
    private func tolerating(_ reason: String, _ action: () -> Void) {
        let continues = continueAfterFailure
        continueAfterFailure = true
        XCTExpectFailure(reason, options: .nonStrict(), failingBlock: action)
        continueAfterFailure = continues
    }

    /// Taps a button at the bottom of an exercise.
    private func press(_ identifier: String) {
        XCTAssertTrue(button(identifier).waitForExistence(timeout: patience))
        waitUntilTapsCount()
        button(identifier).tap()
    }

    /// For a moment after they change, the buttons at the bottom ignore taps.
    private func waitUntilTapsCount() { Thread.sleep(forTimeInterval: 0.8) }

    private func skip(_ questions: ClosedRange<Int>, of total: Int) {
        for question in questions {
            XCTAssertTrue(app.staticTexts["Pytanie \(question) z \(total)"].waitForExistence(timeout: patience))
            press("skip")
        }
    }

    private func expectResult(_ expected: String) {
        XCTAssertTrue(text("result").waitForExistence(timeout: patience))
        XCTAssertEqual(text("result").label, expected)
    }

    private func openTab(_ name: String) {
        XCTAssertTrue(tabs(name).firstMatch.waitForExistence(timeout: patience))
        tabs(name).firstMatch.tap()
    }

    /// The tab that is shown as selected, or several if they contradict each other.
    private func selectedTab() -> String {
        ["Start", "Ćwiczenia", "Postępy", "Ustawienia"].filter { name in
            tabs(name).allElementsBoundByIndex.contains { $0.isSelected || "\($0.value ?? "")" == "1" }
        }.joined(separator: " ")
    }

    /// On a Mac the tabs are a control in the title bar and not buttons.
    private func tabs(_ name: String) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name))
    }

    private func button(_ identifier: String) -> XCUIElement { app.buttons[identifier].firstMatch }
    private func text(_ identifier: String) -> XCUIElement { app.staticTexts[identifier].firstMatch }
    private func any(_ identifier: String) -> XCUIElement { app.descendants(matching: .any)[identifier].firstMatch }

    private func capture(_ name: String) {
        tolerating("a busy machine may not be able to take a picture") {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
