//
//  ContentTests.swift
//  AphasiaTherapyTests
//
//  Checks every built-in exercise in every language, so that a slip in the content
//  is found here and not by a patient.
//

import XCTest
@testable import AphasiaTherapy

final class ContentTests: XCTestCase {
    private let languages = SampleContent.languages

    private func forEachExercise(_ check: (TherapySession, Exercise) throws -> Void) rethrows {
        for language in languages {
            for session in SampleContent.sessions(language: language) {
                for exercise in session.exercises { try check(session, exercise) }
            }
        }
    }

    func testEverySkillIsCoveredInEveryLanguage() {
        for language in languages {
            let sessions = SampleContent.sessions(language: language)
            for skill in PracticePlanner.skills {
                XCTAssertTrue(sessions.contains { $0.type == skill }, "\(language) has no \(skill)")
            }
            XCTAssertEqual(Set(sessions.map(\.difficulty)), Set(Difficulty.allCases), language)
        }
    }

    func testPolishUsersGetPolishExercises() {
        XCTAssertTrue(SampleContent.sessions(language: "pl").allSatisfy { $0.language == "pl" })
        let names = SampleContent.exercises(language: "pl").compactMap(\.correctAnswer)
        XCTAssertTrue(names.contains("kot"))
        XCTAssertFalse(names.contains("cat"))
    }

    func testOtherLanguagesFallBackToEnglishAndSaySo() {
        let sessions = SampleContent.sessions(language: "es")
        XCTAssertFalse(sessions.isEmpty)
        XCTAssertTrue(sessions.allSatisfy { $0.language == "en" }, "must be read aloud by an English voice")
    }

    func testIdentifiersAreUniqueAndLanguagesHaveTheSameContent() {
        for language in languages {
            let sessions = SampleContent.sessions(language: language)
            XCTAssertEqual(sessions.count, Set(sessions.map(\.id)).count)
            let ids = sessions.flatMap(\.exercises).map(\.id)
            XCTAssertEqual(ids.count, Set(ids).count)
        }
        func keys(_ language: String) -> [String] {
            SampleContent.exercises(language: language).map { String($0.id.dropFirst(3)) }
        }
        XCTAssertEqual(keys("en"), keys("pl"))
    }

    func testEveryPictureHasAWordInEveryLanguage() {
        for language in languages {
            XCTAssertEqual(WordBank.words(language: language).count, WordBank.pictures.count, language)
        }
    }

    func testSessionsAreShort() {
        for language in languages {
            for session in SampleContent.sessions(language: language) {
                XCTAssertTrue((3...6).contains(session.exercises.count), session.id)
                XCTAssertTrue((1...5).contains(session.estimatedDuration), session.id)
            }
        }
    }

    func testChoicesAreSound() throws {
        try forEachExercise { _, exercise in
            guard let options = exercise.options else { return }
            let answer = try XCTUnwrap(exercise.correctAnswer)
            XCTAssertEqual(options.count, 4, exercise.id)
            XCTAssertEqual(Set(options).count, 4, exercise.id)
            XCTAssertEqual(options.filter { $0 == answer }.count, 1, exercise.id)
            let pictures = try XCTUnwrap(exercise.optionEmojis, exercise.id)
            XCTAssertEqual(Set(options.compactMap { pictures[$0] }).count, 4, "\(exercise.id): pictures must differ")
        }
    }

    func testTheRightChoiceIsNotAlwaysInTheSamePlace() {
        for language in languages {
            let positions = SampleContent.exercises(language: language).compactMap { exercise -> Int? in
                exercise.correctAnswer.flatMap { exercise.options?.firstIndex(of: $0) }
            }
            for position in 0..<4 {
                let share = Double(positions.filter { $0 == position }.count) / Double(positions.count)
                XCTAssertTrue((0.05...0.5).contains(share), "\(language): \(share) at position \(position)")
            }
        }
    }

    func testHarderChoicesAreRelated() {
        let groups = Dictionary(uniqueKeysWithValues: WordBank.words(language: "en").map { ($0.text, $0.group) })
        for exercise in SampleContent.exercises(language: "en") where exercise.isChoice {
            let answer = groups[exercise.correctAnswer ?? ""]
            let related = (exercise.options ?? []).filter { $0 != exercise.correctAnswer && groups[$0] == answer }.count
            if exercise.level == .beginner {
                XCTAssertEqual(related, 0, "\(exercise.id) should have unrelated pictures")
            } else {
                XCTAssertEqual(related, 3, "\(exercise.id) should have pictures from one group")
            }
        }
    }

    /// A hint that contains the word is no hint.
    func testHintsDoNotContainTheAnswer() throws {
        try forEachExercise { _, exercise in
            let answer = AnswerEvaluator.normalize(try XCTUnwrap(exercise.correctAnswer))
            // Compare the start of the word, to catch inflected forms as well.
            let stem = String(answer.prefix(max(3, answer.count - 2)))
            for hint in exercise.hints ?? [] {
                let words = AnswerEvaluator.normalize(hint).split(separator: " ")
                XCTAssertFalse(words.contains { $0.hasPrefix(stem) }, "\(exercise.id): \"\(hint)\" contains \"\(answer)\"")
            }
        }
    }

    func testPromptsDoNotContainTheAnswerToProduce() throws {
        try forEachExercise { session, exercise in
            guard !exercise.isChoice, !exercise.isRepetition(in: session) else { return }
            let answer = AnswerEvaluator.normalize(try XCTUnwrap(exercise.correctAnswer))
            let prompt = AnswerEvaluator.normalize(exercise.prompt).split(separator: " ").map(String.init)
            XCTAssertFalse(prompt.contains(answer), exercise.id)
        }
    }

    func testEveryAnswerScoresAsCorrect() throws {
        try forEachExercise { session, exercise in
            for answer in [try XCTUnwrap(exercise.correctAnswer)] + (exercise.acceptedAnswers ?? []) {
                XCTAssertEqual(AnswerEvaluator.evaluate(answer, for: exercise, language: session.language), .correct,
                               "\(exercise.id): \(answer)")
            }
        }
    }

    /// Naming one picture must not pass for naming another.
    func testNoWordIsAcceptedForAnotherPicture() {
        for language in languages {
            let naming = SampleContent.exercises(language: language).filter { $0.emoji != nil }
            for exercise in naming {
                for other in naming where other.id != exercise.id {
                    let answer = other.correctAnswer ?? ""
                    XCTAssertEqual(AnswerEvaluator.evaluate(answer, for: exercise, language: language), .incorrect,
                                   "\"\(answer)\" for \(exercise.id)")
                }
            }
        }
    }

    func testEveryAnswerToProduceHasASyllableCueAndAMask() {
        forEachExercise { session, exercise in
            guard !exercise.isChoice else { return }
            let cues = CueGenerator.cues(for: exercise, skill: session.type, language: session.language)
            XCTAssertTrue(cues.contains { $0.kind == .syllable }, exercise.id)
            XCTAssertTrue(cues.contains { $0.kind == .wholeWord || $0.kind == .slowModel }, exercise.id)
        }
    }

    func testSyllablesOfThePolishPictureWords() {
        let expected = [
            "kot": 1, "pies": 1, "ryba": 2, "koń": 1, "chleb": 1, "ser": 1, "jajko": 2, "mleko": 2, "klucz": 1, "but": 1,
            "dom": 1, "słońce": 2, "jabłko": 2, "banan": 2, "marchewka": 3, "cytryna": 3, "pociąg": 2, "rower": 2,
            "samochód": 3, "autobus": 3, "nożyczki": 3, "okulary": 4, "krzesło": 2, "parasol": 3, "motyl": 2,
            "żyrafa": 3, "pingwin": 2, "ośmiornica": 4, "truskawka": 3, "ananas": 3, "arbuz": 2, "winogrona": 4,
            "szczoteczka": 3, "walizka": 3, "termometr": 3, "kalendarz": 3
        ]
        for word in WordBank.words(language: "pl") {
            XCTAssertEqual(Phonology.syllableCount(word.text, language: "pl"), expected[word.text], word.text)
        }
    }

    func testSyllablesOfTheEnglishPictureWords() {
        let expected = [
            "cat": 1, "dog": 1, "fish": 1, "horse": 1, "bread": 1, "cheese": 1, "egg": 1, "milk": 1, "key": 1, "shoe": 1,
            "house": 1, "sun": 1, "apple": 2, "banana": 3, "carrot": 2, "lemon": 2, "train": 1, "bicycle": 3, "car": 1,
            "bus": 1, "scissors": 2, "glasses": 2, "chair": 1, "umbrella": 3, "butterfly": 3, "giraffe": 2, "penguin": 2,
            "octopus": 3, "strawberry": 3, "pineapple": 3, "watermelon": 4, "grapes": 1, "toothbrush": 2, "suitcase": 2,
            "thermometer": 4, "calendar": 3
        ]
        for word in WordBank.words(language: "en") {
            XCTAssertEqual(Phonology.syllableCount(word.text, language: "en"), expected[word.text], word.text)
        }
    }

    /// Found by scoring the most frequent words of both languages.
    func testWordsThatOnlyLookLikeAnAnswerAreNotCredited() {
        for language in languages {
            let produced = SampleContent.exercises(language: language).filter { !$0.isChoice && $0.skill != .repetition }
            for word in WordBank.lookalikes(language: language) {
                for exercise in produced {
                    XCTAssertEqual(AnswerEvaluator.evaluate(word, for: exercise, language: language), .incorrect,
                                   "\"\(word)\" for \(exercise.id)")
                }
            }
        }
    }

    func testSyllablesOfThePhrases() {
        let expected: [String: [Int]] = [
            "en": [1, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, /**/ 1, 1, 2, 1, 2, 1, 3, 4, 3, 4, 3, 4, 8, 6, 5, 6, 5, 7],
            "pl": [1, 3, 1, 2, 1, 2, 2, 2, 2, 4, 2, 2, /**/ 1, 1, 2, 2, 3, 3, 3, 4, 3, 4, 5, 5, 7, 8, 5, 6, 6, 7]
        ]
        for language in languages {
            let phrases = (WordBank.completions(language: language) + WordBank.repetitions(language: language)).map(\.answer)
            XCTAssertEqual(phrases.count, expected[language]?.count)
            for (phrase, count) in zip(phrases, expected[language] ?? []) {
                XCTAssertEqual(Phonology.syllableCount(phrase, language: language), count, phrase)
            }
        }
    }

    func testExercisesFromAnOlderBackendStillDecode() throws {
        let json = """
        {"id": "7", "prompt": "Which one can you drink?", "type": "multiple_choice", "options": ["Chair", "Water"],
         "correct_answer": "Water", "hints": null}
        """
        let exercise = try JSONDecoder().decode(Exercise.self, from: Data(json.utf8))
        XCTAssertTrue(exercise.isChoice)
        XCTAssertNil(exercise.emoji)
        XCTAssertFalse(exercise.isAudioFirst)
    }

    func testAnEmptyOptionListStillLeavesAWayToAnswer() {
        let exercise = Exercise(id: "x", prompt: "?", type: .fillInBlank, options: [], correctAnswer: "cat", imageURL: nil,
                                audioURL: nil, hints: nil)
        XCTAssertFalse(exercise.isChoice)
    }
}
