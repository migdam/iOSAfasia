//
//  InterfaceTests.swift
//  AphasiaTherapyTests
//
//  Texts, colors and sounds
//

import XCTest
@testable import AphasiaTherapy

final class InterfaceTests: XCTestCase {

    // MARK: Texts

    func testBothLanguagesHaveTheSameTexts() {
        let english = Set(Translations.english.keys), polish = Set(Translations.polish.keys)
        XCTAssertEqual(english.subtracting(polish), [], "missing in Polish")
        XCTAssertEqual(polish.subtracting(english), [], "missing in English")
    }

    func testBothLanguagesFillInTheSameValues() throws {
        let pattern = try NSRegularExpression(pattern: "\\{[a-z]+\\}")
        func values(_ text: String) -> Set<String> {
            Set(pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
                Range($0.range, in: text).map { String(text[$0]) }
            })
        }
        for (key, english) in Translations.english {
            XCTAssertEqual(values(english), values(Translations.polish[key] ?? ""), key)
            XCTAssertFalse(english.isEmpty, key)
        }
    }

    /// Every text key used in the source must exist, or the person sees "speak_now".
    func testEveryTextUsedInTheAppExists() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("AphasiaTherapy")
        try XCTSkipUnless(FileManager.default.isReadableFile(atPath: app.path), "the sandbox hides the source code")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        XCTAssertGreaterThan(files.count, 20, "looked in the wrong place")

        let pattern = try NSRegularExpression(pattern: #"(?:localize|text|fill)\("([a-z_0-9]+)""#)
        var used: Set<String> = []
        for file in files {
            let source = try String(contentsOf: file, encoding: .utf8)
            for match in pattern.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                let key = String(source[try XCTUnwrap(Range(match.range(at: 1), in: source))])
                used.insert(key)
                XCTAssertNotNil(Translations.english[key], "\(file.lastPathComponent) uses \"\(key)\"")
            }
        }
        XCTAssertGreaterThan(used.count, 50, "the pattern no longer matches the code")
    }

    func testEveryKindOfSessionLevelAndSettingHasAName() {
        let keys = SessionType.allCases.map(\.localizationKey) + Difficulty.allCases.map(\.localizationKey)
            + AppPreferences.Appearance.allCases.map(\.localizationKey)
            + AppPreferences.SpeechRate.allCases.map(\.localizationKey)
        for key in keys { XCTAssertNotNil(Translations.polish[key], key) }
    }

    func testPolishPlurals() {
        let phrases = Phrasebook(language: "pl")
        let expected = [0: "0 ćwiczeń", 1: "1 ćwiczenie", 2: "2 ćwiczenia", 4: "4 ćwiczenia", 5: "5 ćwiczeń",
                        11: "11 ćwiczeń", 12: "12 ćwiczeń", 14: "14 ćwiczeń", 21: "21 ćwiczeń", 22: "22 ćwiczenia",
                        25: "25 ćwiczeń", 112: "112 ćwiczeń", 123: "123 ćwiczenia"]
        for (number, text) in expected { XCTAssertEqual(phrases.counted(number, "exercise"), text) }
        XCTAssertEqual(Phrasebook(language: "en").counted(1, "exercise"), "1 exercise")
        XCTAssertEqual(Phrasebook(language: "en").counted(2, "exercise"), "2 exercises")
    }

    func testValuesAreFilledIn() {
        XCTAssertEqual(Phrasebook(language: "pl").fill("question_progress", ["current": "3", "total": "6"]), "Pytanie 3 z 6")
        XCTAssertEqual(Phrasebook(language: "xx").text("next"), "Next", "falls back to English")
    }

    func testTheAppStartsInTheLanguageOfTheDevice() {
        XCTAssertEqual(Language.preferred(from: ["pl-PL", "en-US"]), .polish)
        XCTAssertEqual(Language.preferred(from: ["en-GB"]), .english)
        XCTAssertEqual(Language.preferred(from: ["nb-NO"]), .norwegian)
        XCTAssertEqual(Language.preferred(from: ["xx", "de_DE"]), .german)
        XCTAssertEqual(Language.preferred(from: []), .english)
        XCTAssertEqual(Language.preferred(from: ["uk-UA", "pl-PL", "en-US"]), .polish, "it has exercises")
    }

    // MARK: Colors

    func testTextIsReadableInEveryAppearance() {
        for dark in [false, true] {
            for highContrast in [false, true] {
                let palette = Palette.make(dark: dark, highContrast: highContrast)
                let required = highContrast ? 7 : 4.5
                let name = "\(dark ? "dark" : "light")\(highContrast ? ", high contrast" : "")"
                let colors = ["text": palette.text, "secondary": palette.secondaryText, "accent": palette.accent,
                              "success": palette.success, "warning": palette.warning, "error": palette.error]
                for (role, color) in colors {
                    for (place, surface) in ["background": palette.background, "card": palette.card,
                                             "tinted card": palette.tinted(color), "accent tint": palette.tinted(palette.accent)] {
                        XCTAssertGreaterThanOrEqual(color.contrast(with: surface), required, "\(name): \(role) on \(place)")
                    }
                }
                XCTAssertGreaterThanOrEqual(palette.onAccent.contrast(with: palette.accent), required, "\(name): button")
                XCTAssertGreaterThanOrEqual(palette.border.contrast(with: palette.card), 3, "\(name): border")
                XCTAssertGreaterThanOrEqual(palette.border.contrast(with: palette.background), 3, "\(name): border")
            }
        }
    }

    func testContrastFormula() {
        XCTAssertEqual(RGB(0x000000).contrast(with: RGB(0xFFFFFF)), 21, accuracy: 0.01)
        XCTAssertEqual(RGB(0x777777).contrast(with: RGB(0xFFFFFF)), 4.48, accuracy: 0.01)
    }

    // MARK: Sounds

    func testSoundsAreValidWaveFiles() {
        for notes in [ToneSynthesizer.success, ToneSynthesizer.tryAgain] {
            let data = [UInt8](ToneSynthesizer.wav(notes))
            func integer(at offset: Int) -> Int {
                (0..<4).reduce(0) { $0 | Int(data[offset + $1]) << (8 * $1) }
            }
            XCTAssertEqual(String(decoding: data[0..<4], as: UTF8.self), "RIFF")
            XCTAssertEqual(String(decoding: data[8..<16], as: UTF8.self), "WAVEfmt ")
            XCTAssertEqual(integer(at: 4), data.count - 8)
            XCTAssertEqual(integer(at: 40), data.count - 44)
            XCTAssertEqual(Array(data[44..<46]), [0, 0], "starts in silence")
            XCTAssertEqual(Array(data.suffix(2)), [0, 0], "ends in silence")
        }
    }
}
