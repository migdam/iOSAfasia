//
//  PhonologyAndCueTests.swift
//  AphasiaTherapyTests
//

import XCTest
@testable import AphasiaTherapy

final class PhonologyAndCueTests: XCTestCase {

    // MARK: Syllables

    func testEnglishSyllables() {
        let expected = [
            "cat": 1, "dog": 1, "house": 1, "cheese": 1, "shoe": 1, "cake": 1, "knife": 1, "apple": 2, "table": 2,
            "bottle": 2, "water": 2, "banana": 3, "umbrella": 3, "bicycle": 3, "elephant": 3, "watermelon": 4,
            "thermometer": 4, "whale": 1, "candle": 2, "grapes": 1, "glasses": 2, "boxes": 2, "watches": 2,
            "tables": 2, "washed": 1, "wanted": 2, "three": 1
        ]
        for (word, count) in expected {
            XCTAssertEqual(Phonology.syllableCount(word, language: "en"), count, word)
        }
    }

    func testPolishSyllables() {
        let expected = [
            "kot": 1, "pies": 1, "koń": 1, "ryba": 2, "morze": 2, "łóżko": 2, "ręka": 2, "ciasto": 2, "niebo": 2,
            "ziemia": 2, "kwiat": 1, "auto": 2, "autobus": 3, "kakao": 3, "nauka": 3, "muzeum": 3, "Europa": 3,
            "radio": 2, "jabłko": 2, "ośmiornica": 4, "truskawka": 3, "hydraulik": 3, "nożyczki": 3
        ]
        for (word, count) in expected {
            XCTAssertEqual(Phonology.syllableCount(word, language: "pl"), count, word)
        }
    }

    func testSyllablesOfAPhrase() {
        XCTAssertEqual(Phonology.syllableCount("Dzień dobry.", language: "pl"), 3)
        XCTAssertEqual(Phonology.syllableCount("w domu", language: "pl"), 2, "„w” has no syllable")
        XCTAssertEqual(Phonology.syllableCount("Good morning.", language: "en"), 3)
    }

    func testNoSyllableCountIsBetterThanAWrongOne() {
        XCTAssertNil(Phonology.syllableCount("Katze", language: "de"))
        XCTAssertNil(Phonology.syllableCount("猫", language: "zh"))
        XCTAssertNil(Phonology.syllableCount("123", language: "en"))
    }

    // MARK: First sound

    func testPolishFirstSounds() {
        let expected = ["szafa": "sz", "czapka": "cz", "rzeka": "rz", "chleb": "ch", "dżem": "dż", "dzwon": "dz",
                        "siatka": "ś", "ciasto": "ć", "ziemniak": "ź", "niebo": "ń", "dziadek": "dź",
                        "kot": "k", "silnik": "s", "żaba": "ż"]
        for (word, sound) in expected {
            XCTAssertEqual(Phonology.initialSound(word, language: "pl"), sound, word)
        }
    }

    func testEnglishFirstSounds() {
        for (word, sound) in ["shoe": "sh", "cheese": "ch", "thermometer": "th", "knife": "kn", "cat": "c"] {
            XCTAssertEqual(Phonology.initialSound(word, language: "en"), sound, word)
        }
    }

    func testSpokenOnsetIsASyllableStartAndNeverTheWholeWord() {
        XCTAssertEqual(Phonology.spokenOnset("szafa", language: "pl"), "sza")
        XCTAssertEqual(Phonology.spokenOnset("ciasto", language: "pl"), "cia")
        XCTAssertEqual(Phonology.spokenOnset("okulary", language: "pl"), "o")
        XCTAssertNil(Phonology.spokenOnset("nie", language: "pl"), "would say the whole word")
        XCTAssertNil(Phonology.spokenOnset("cat", language: "en"), "English spelling does not tell the sound")
    }

    // MARK: Cues

    private func exercise(_ language: String, _ id: String) throws -> Exercise {
        try XCTUnwrap(SampleContent.exercises(language: language).first { $0.id == "\(language)-\(id)" }, id)
    }

    func testNamingCuesGoFromLeastToMostRevealing() throws {
        let cues = CueGenerator.cues(for: try exercise("en", "name-cat"), language: "en")
        XCTAssertEqual(cues.map(\.kind), [.semantic, .semantic, .phonemic, .syllable, .partialSpelling, .wholeWord])
        XCTAssertEqual(cues.last?.spoken, "cat")
        for cue in cues.dropLast() {
            XCTAssertFalse(cue.text.lowercased().contains("cat"), "\"\(cue.text)\" gives the word away")
        }
    }

    func testPolishCuesArePolish() {
        let wardrobe = Exercise(id: "x", prompt: "?", type: .fillInBlank, options: nil, correctAnswer: "szafa",
                                imageURL: nil, audioURL: nil, hints: ["To mebel."])
        let cues = CueGenerator.cues(for: wardrobe, language: "pl")
        XCTAssertEqual(cues.map(\.text), ["To mebel.", "Zaczyna się na „sz”.", "Ma 2 sylaby.", "s z _ _ _",
                                          "To słowo to „szafa”. Powiedz je na głos."])
        XCTAssertEqual(cues[1].spoken, "sza…", "the sound, not the names of the letters")
    }

    func testListeningCuesDoNotPointAtTheAnswer() throws {
        let cues = CueGenerator.cues(for: try exercise("pl", "listen-cat"), language: "pl")
        XCTAssertEqual(cues.map(\.kind), [.semantic, .writtenPrompt])
        XCTAssertFalse(cues.contains(where: \.isMeantToBeHeard), "these are for reading")
    }

    func testReadingCanBeSupportedByHearingTheWord() throws {
        let cues = CueGenerator.cues(for: try exercise("en", "read-bread"), language: "en")
        XCTAssertEqual(cues.map(\.kind), [.semantic, .spokenPrompt])
        XCTAssertEqual(cues.last?.spoken, "bread")
        XCTAssertEqual(cues.last?.isMeantToBeHeard, true)
    }

    func testRepetitionOffersASlowerModel() throws {
        let cues = CueGenerator.cues(for: try exercise("pl", "repeat-morning"), language: "pl")
        XCTAssertEqual(cues.map(\.kind), [.slowModel, .syllable])
        XCTAssertEqual(cues.first?.spoken, "Dzień dobry.")
        XCTAssertEqual(cues.first?.isMeantToBeHeard, true, "\"slower\" says nothing on paper")
    }

    func testCuesWithoutAnAnswerKeyAreTheHints() {
        let open = Exercise(id: "x", prompt: "?", type: .fillInBlank, options: nil, correctAnswer: nil, imageURL: nil,
                            audioURL: nil, hints: ["One", " ", "Two"])
        XCTAssertEqual(CueGenerator.cues(for: open).map(\.text), ["One", "Two"])
    }

    func testCueIdentifiersAreUnique() {
        for language in SampleContent.languages {
            for exercise in SampleContent.exercises(language: language) {
                let ids = CueGenerator.cues(for: exercise, language: language).map(\.id)
                XCTAssertEqual(ids.count, Set(ids).count, exercise.id)
            }
        }
    }

    // MARK: Reading aloud

    func testBlanksAreReadAsAPause() {
        XCTAssertEqual(SpokenText.prepare("I write with a ___."), "I write with a…")
        XCTAssertEqual(SpokenText.prepare("Kup ___ i mleko."), "Kup … i mleko.")
        XCTAssertEqual(SpokenText.prepare("Co to jest?"), "Co to jest?")
    }

    func testAFinishedSentenceShowsTheWordInItsPlace() throws {
        XCTAssertEqual(try exercise("pl", "finish-night").completedPrompt, "Dzień i noc.")
        XCTAssertEqual(try exercise("en", "finish-spoon").completedPrompt, "We eat soup with a spoon.")
        XCTAssertNil(try exercise("pl", "name-cat").completedPrompt)
    }
}
