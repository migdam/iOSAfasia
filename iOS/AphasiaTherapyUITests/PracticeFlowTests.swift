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
        XCTAssertTrue(text("retry").waitForExistence(timeout: 5), "a wrong answer leaves room for another attempt")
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
        button("next").tap()

        XCTAssertTrue(app.staticTexts["Pytanie 2 z 6"].waitForExistence(timeout: 5))
        for _ in 2...6 { button("skip").tap() }
        XCTAssertTrue(text("session-complete").waitForExistence(timeout: 5))
        capture("6 Session complete")

        button("done").tap()
        openTab("Postępy")
        XCTAssertTrue(app.staticTexts["Wyniki w czasie"].waitForExistence(timeout: 5))
        capture("7 Progress")
    }

    func testAnsweringByVoice() {
        launch(speech: "to jest kot")
        enterWithoutAccount()
        open(session: "pl-naming-beginner-1")
        button("say-it").tap()
        XCTAssertTrue(button("stop-recording").waitForExistence(timeout: 5))
        capture("Speaking")
        expectResult("Dobrze!")
    }

    func testSilenceIsNotAWrongAnswer() {
        launch(speech: "")
        enterWithoutAccount()
        open(session: "pl-naming-beginner-1")
        button("say-it").tap()
        XCTAssertTrue(text("voice-note").waitForExistence(timeout: 10))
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
        XCTAssertTrue(button("option-3").waitForExistence(timeout: 5))
        XCTAssertFalse(text("prompt").exists, "the word would turn listening into reading")
        capture("Listening")

        let options = (0..<4).map { button("option-\($0)") }
        let wrong = options.first { $0.label != "kot" }!
        reach(wrong).tap()
        button("check").tap()
        XCTAssertTrue(text("retry").waitForExistence(timeout: 5))
        XCTAssertFalse(wrong.isEnabled, "a wrong picture is ruled out")

        reach(options.first { $0.label == "kot" }!).tap()
        button("check").tap()
        expectResult("Dobrze!")
        XCTAssertEqual(text("prompt").label, "kot")
        capture("Listening result")
    }

    func testStoppingAndContinuingLater() {
        launch()
        enterWithoutAccount()
        reach(button("start-daily")).tap()
        XCTAssertTrue(app.staticTexts["Pytanie 1 z 8"].waitForExistence(timeout: 5))
        capture("Daily practice")
        button("skip").tap()
        button("skip").tap()
        XCTAssertTrue(app.staticTexts["Pytanie 3 z 8"].waitForExistence(timeout: 5))
        button("leave").tap()
        XCTAssertTrue(button("resume").waitForExistence(timeout: 5))

        // Also after the app was closed.
        app.terminate()
        launch(reset: false)
        XCTAssertTrue(button("resume").waitForExistence(timeout: 10), "no need to choose guest mode again")
        capture("Continue where you stopped")
        button("resume").tap()
        XCTAssertTrue(app.staticTexts["Pytanie 3 z 8"].waitForExistence(timeout: 5))
    }

    // MARK: - Finding an exercise

    func testTheListScrolls() {
        launch()
        enterWithoutAccount()
        reach(button("browse")).tap()
        let first = button("session-pl-naming-beginner-1")
        XCTAssertTrue(first.waitForExistence(timeout: 120))
        let start = first.frame.minY
        capture("List")
        for _ in 0..<3 { scrollDown() }
        capture("List after scrolling")
        XCTAssertTrue(!first.exists || first.frame.minY < start - 50,
                      "still at \(first.frame.minY), started at \(start), window \(app.windows.firstMatch.frame)")
    }

    /// TEMPORARY: compares ways to make the tabs in the title bar of a Mac follow. The
    /// result is in the names of the screenshots.
    func testTabsFollow() {
        func states() -> String {
            ["Start", "Ćwiczenia"].map { name in
                let found = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name))
                return name + " " + found.allElementsBoundByIndex.map {
                    "\($0.elementType.rawValue)=\($0.isSelected)=\($0.value.map { "\($0)" } ?? "nil")"
                }.joined(separator: " ")
            }.joined(separator: ", ")
        }
        for (index, mode) in ["none", "later", "rebuild", "rebuild later"].enumerated() {
            launch(tabs: mode)
            enterWithoutAccount()
            capture("T\(index)a \(mode), home, \(states())")
            reach(button("browse")).tap()
            XCTAssertTrue(button("session-pl-naming-beginner-1").waitForExistence(timeout: 60))
            Thread.sleep(forTimeInterval: 1.5)
            capture("T\(index)b \(mode), list, \(states())")
            openTab("Start")
            Thread.sleep(forTimeInterval: 1.5)
            let isHome = button("start-daily").exists && button("start-daily").isHittable
            capture("T\(index)c \(mode), back home \(isHome), \(states())")
        }

        // An exercise hides the tabs and shows them again.
        launch()
        enterWithoutAccount()
        openTab("Ćwiczenia")
        reach(button("session-pl-naming-beginner-1")).tap()
        XCTAssertTrue(button("skip").waitForExistence(timeout: 60))
        capture("T8a in an exercise, \(states())")
        button("leave").tap()
        XCTAssertTrue(button("session-pl-naming-beginner-1").waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 1.5)
        capture("T8b after an exercise, \(states())")
        openTab("Start")
        Thread.sleep(forTimeInterval: 1.5)
        capture("T8c home, \(button("start-daily").isHittable), \(states())")
    }

    func testTheListCanBeFiltered() {
        launch()
        enterWithoutAccount()
        reach(button("browse")).tap()
        XCTAssertTrue(button("session-pl-naming-beginner-1").waitForExistence(timeout: 120))
        button("Trudne").tap()
        XCTAssertTrue(button("session-pl-naming-advanced-1").waitForExistence(timeout: 10))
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
        XCTAssertTrue(largeText.waitForExistence(timeout: 5))
        capture("Settings")
        XCTAssertEqual(largeText.value as? String, "0")
        largeText.switches.firstMatch.exists ? largeText.switches.firstMatch.tap() : largeText.tap()
        XCTAssertEqual(app.switches["large-text"].value as? String, "1")

        app.terminate()
        launch(reset: false)
        openTab("Ustawienia")
        XCTAssertTrue(app.switches["large-text"].waitForExistence(timeout: 5))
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
        XCTAssertTrue(button("hint").waitForExistence(timeout: 5))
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
        preferences: String? = nil,
        tabs: String? = nil
    ) {
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
        app.launchEnvironment = ["UITEST_RESET": reset ? "1" : "0"]
        app.launchEnvironment["UITEST_SPEECH"] = speech
        app.launchEnvironment["UITEST_PREFERENCES"] = preferences
        app.launchEnvironment["UITEST_TABS"] = tabs
        app.launch()
    }

    private func enterWithoutAccount() {
        XCTAssertTrue(button("practice-without-account").waitForExistence(timeout: 20))
        button("practice-without-account").tap()
        // A simulator that has just started can take more than a minute to settle.
        XCTAssertTrue(button("start-daily").waitForExistence(timeout: 120))
    }

    /// Opens a session from the list, after choosing a level if one is given.
    private func open(session: String, level: String? = nil) {
        reach(button("browse")).tap()
        let card = button("session-\(session)")
        XCTAssertTrue(button("session-\(session.prefix(2))-naming-beginner-1").waitForExistence(timeout: 120))
        if let level { button(level).tap() }
        reach(card).tap()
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
        let field = reach(app.textFields["answer-field"])
        field.tap()
        field.typeText(answer)
        XCTAssertEqual(field.value as? String, answer, "every letter typed must arrive")
        XCTAssertTrue(button("check").waitForExistence(timeout: 5))
        settle(button("check"))
        button("check").tap()
    }

    private func expectResult(_ expected: String) {
        XCTAssertTrue(text("result").waitForExistence(timeout: 10))
        XCTAssertEqual(text("result").label, expected)
    }

    private func openTab(_ name: String) {
        // On a Mac the tabs are a control in the title bar and not buttons.
        let tab = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name)).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
    }

    private func button(_ identifier: String) -> XCUIElement { app.buttons[identifier].firstMatch }
    private func text(_ identifier: String) -> XCUIElement { app.staticTexts[identifier].firstMatch }
    private func any(_ identifier: String) -> XCUIElement { app.descendants(matching: .any)[identifier].firstMatch }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
