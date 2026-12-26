//
//  ScoringTests.swift
//  AphasiaTherapyTests
//

import XCTest
@testable import AphasiaTherapy

final class ScoringTests: XCTestCase {

    private func produced(_ target: String, accepted: [String] = []) -> Exercise {
        Exercise(id: "x", prompt: "?", type: .fillInBlank, options: nil, correctAnswer: target, imageURL: nil,
                 audioURL: nil, hints: nil, acceptedAnswers: accepted)
    }

    private func choice(_ options: [String], correct: String) -> Exercise {
        Exercise(id: "x", prompt: "?", type: .multipleChoice, options: options, correctAnswer: correct, imageURL: nil,
                 audioURL: nil, hints: nil)
    }

    private func check(
        _ answer: String, for target: String, accepted: [String] = [], in language: String = "en",
        is expected: AnswerAccuracy, line: UInt = #line
    ) {
        XCTAssertEqual(AnswerEvaluator.evaluate(answer, for: produced(target, accepted: accepted), language: language),
                       expected, "\"\(answer)\" for \"\(target)\"", line: line)
    }

    // MARK: Choosing

    func testChoosingASimilarSoundingWordIsWrong() {
        let exercise = choice(["Cat", "Hat", "Bat", "Car"], correct: "Cat")
        XCTAssertEqual(AnswerEvaluator.evaluate("Cat", for: exercise), .correct)
        for wrong in ["Hat", "Bat", "Car"] {
            XCTAssertEqual(AnswerEvaluator.evaluate(wrong, for: exercise), .incorrect, wrong)
        }
    }

    func testChoosingBetweenWordsThatDifferByAnAccent() {
        let exercise = choice(["kat", "kąt"], correct: "kąt")
        XCTAssertEqual(AnswerEvaluator.evaluate("kąt", for: exercise, language: "pl"), .correct)
        XCTAssertEqual(AnswerEvaluator.evaluate("kat", for: exercise, language: "pl"), .incorrect)
    }

    func testChoiceIgnoresCapitalsAndSpaces() {
        XCTAssertEqual(AnswerEvaluator.evaluate("water ", for: choice(["Water", "Chair"], correct: "water")), .correct)
    }

    // MARK: Producing

    func testShortWordsAreNotMixedUp() {
        check("hat", for: "cat", is: .incorrect)
        check("car", for: "cat", is: .incorrect)
        check("kos", for: "kot", in: "pl", is: .incorrect)
        check("dym", for: "dom", in: "pl", is: .incorrect)
    }

    func testRepeatedLettersAndEndingsOfShortWords() {
        check("catt", for: "cat", is: .approximate)
        check("cats", for: "cat", is: .approximate)
        check("kota", for: "kot", in: "pl", is: .approximate)
        check("kotem", for: "kot", in: "pl", is: .approximate)
        check("seria", for: "ser", in: "pl", is: .incorrect)
        check("care", for: "car", is: .incorrect)
        check("card", for: "car", is: .incorrect)
    }

    func testSmallSlipsInLongerWordsAreAlmostRight() {
        check("bananna", for: "banana", is: .approximate)
        check("banaan", for: "banana", is: .approximate)
        check("tuskafka", for: "truskawka", in: "pl", is: .approximate)
        check("kulcz", for: "klucz", in: "pl", is: .approximate)
        check("apple", for: "banana", is: .incorrect)
        check("gruszka", for: "truskawka", in: "pl", is: .incorrect)
    }

    /// One letter apart, but another thing: a semantic mix-up, not a slip.
    func testAnotherKnownWordIsNotASlip() {
        check("horse", for: "house", is: .incorrect)
        check("a horse", for: "house", is: .incorrect)
        check("jajko", for: "jabłko", in: "pl", is: .incorrect)
        check("hause", for: "house", is: .approximate)
        check("jabko", for: "jabłko", in: "pl", is: .approximate)
        check("mouse", for: "house", is: .incorrect)
        check("trains", for: "shoe", accepted: ["trainers"], is: .incorrect)
        check("mother", for: "dad", accepted: ["father"], is: .incorrect)
        check("baran", for: "banan", in: "pl", is: .incorrect)
        check("słoń", for: "słońce", in: "pl", is: .incorrect)
    }

    /// Speech recognition writes numbers in its own way.
    func testCountingAloudIsRecognised() throws {
        for language in ["en", "pl"] {
            let counting = try XCTUnwrap(SampleContent.exercises(language: language).first { $0.id == "\(language)-finish-three" })
            for answer in ["3", "123", "1, 2, 3", "1 2 3"] {
                XCTAssertEqual(AnswerEvaluator.evaluate(answer, for: counting, language: language), .correct, answer)
            }
            for answer in ["2", "12", "1 2", "4"] {
                XCTAssertEqual(AnswerEvaluator.evaluate(answer, for: counting, language: language), .incorrect, answer)
            }
        }
    }

    func testOneLetterInFourMayDiffer() {
        check("water", for: "father", is: .incorrect)
        check("kubka", for: "kurtka", in: "pl", is: .incorrect)
        check("kurtga", for: "kurtka", in: "pl", is: .approximate)
        check("sissors", for: "scissors", is: .approximate)
    }

    func testSpellingAWordByEarIsAlmostRight() {
        check("pociong", for: "pociąg", in: "pl", is: .approximate)
        check("łyżkom", for: "łyżką", in: "pl", is: .approximate)
        check("kszesło", for: "krzesło", in: "pl", is: .approximate)
    }

    func testAccentsCapitalsAndPunctuationDoNotMatter() {
        check("LOZKO", for: "łóżko", in: "pl", is: .correct)
        check("zolw", for: "żółw", in: "pl", is: .correct)
        check(" Banana! ", for: "banana", is: .correct)
    }

    func testCarrierPhrasesNameTheThingJustAsWell() {
        check("It's a cat", for: "cat", is: .correct)
        check("um, the cat", for: "cat", is: .correct)
        check("to jest kot", for: "kot", in: "pl", is: .correct)
    }

    func testSelfCorrectionIsCredited() {
        check("dog no cat", for: "cat", is: .approximate)
        check("pies, nie, kot", for: "kot", in: "pl", is: .approximate)
        check("not a cat", for: "cat", is: .approximate)
    }

    /// "Almost" would bring the word back every day, although nothing was wrong.
    func testMoreThanTheWordIsStillTheWord() {
        check("cat, cat", for: "cat", is: .correct)
        check("a black cat", for: "cat", is: .correct)
        check("my reading glasses", for: "glasses", is: .correct)
        check("tooth brush", for: "toothbrush", is: .correct)
        check("czarny kot", for: "kot", in: "pl", is: .correct)
        check("kot czarny", for: "kot", in: "pl", is: .correct)
        check("cat food", for: "cat", is: .approximate)
    }

    func testAnotherFormOfALongerWordIsAlmostRight() {
        check("strawberries", for: "strawberry", is: .approximate)
        check("houses", for: "house", is: .approximate)
        for (form, word) in [("okularów", "okulary"), ("parasolem", "parasol"), ("jabłkiem", "jabłko"),
                             ("kluczami", "klucz"), ("krzesłach", "krzesło"), ("rowerem", "rower")] {
            check(form, for: word, in: "pl", is: .approximate)
        }
    }

    func testAnotherFormOfTheWordIsAlmostRightInCompanyToo() {
        check("my keys", for: "key", is: .approximate)
        check("two apples", for: "apple", is: .approximate)
        check("plaster sera", for: "ser", in: "pl", is: .approximate)
        check("mam kota", for: "kot", in: "pl", is: .approximate)
        check("my horse", for: "house", is: .incorrect)
    }

    /// Many people say the whole sentence, not only what is missing.
    func testTheWholeSentenceIsAsGoodAsTheMissingWord() throws {
        for language in ["en", "pl"] {
            let exercises = SampleContent.exercises(language: language).filter { $0.skill == .sentenceCompletion }
            XCTAssertFalse(exercises.isEmpty)
            for exercise in exercises {
                let sentence = try XCTUnwrap(exercise.completedPrompt)
                XCTAssertEqual(AnswerEvaluator.evaluate(sentence, for: exercise, language: language), .correct, sentence)
                let given = exercise.prompt.replacingOccurrences(of: "___", with: "")
                XCTAssertEqual(AnswerEvaluator.evaluate(given, for: exercise, language: language), .incorrect, given)
            }
        }
    }

    func testSynonymsAreCorrect() {
        check("bike", for: "bicycle", accepted: ["bike"], is: .correct)
        check("auto", for: "samochód", accepted: ["auto"], in: "pl", is: .correct)
        check("a pair of scissors", for: "scissors", accepted: ["pair of scissors"], is: .correct)
    }

    func testPartOfAnAlternativeIsNotTheAnswer() {
        check("żółty", for: "ser", accepted: ["żółty ser"], in: "pl", is: .incorrect)
        check("glass", for: "milk", accepted: ["glass of milk"], is: .incorrect)
        check("running", for: "shoe", accepted: ["running shoe"], is: .incorrect)
    }

    func testPhrasesAreCreditedForWhatTheyCarry() {
        check("Good morning", for: "Good morning.", is: .correct)
        check("want go home", for: "I want to go home now.", is: .approximate)
        check("poproszę wody", for: "Poproszę szklankę wody.", in: "pl", is: .approximate)
        check("a dog of war", for: "A cup of tea.", is: .incorrect)
        check("now", for: "I want to go home now.", is: .incorrect)
    }

    func testEmptyAnswerIsNeverCredited() {
        for answer in ["", "   ", "?!"] { check(answer, for: "cat", is: .incorrect) }
    }

    func testWithoutAnAnswerKeyAnyAttemptIsCredited() {
        var open = produced("")
        XCTAssertEqual(AnswerEvaluator.evaluate("something", for: open), .approximate)
        XCTAssertEqual(AnswerEvaluator.evaluate("  ", for: open), .incorrect)
        open.correctAnswer = nil
        XCTAssertEqual(AnswerEvaluator.evaluate("something", for: open), .approximate)
    }

    /// With the device's own locale, "KIWI" became "kıwı" on a Turkish phone.
    func testNormalizingDoesNotDependOnTheDevice() {
        XCTAssertEqual(AnswerEvaluator.normalize("KIWI"), "kiwi")
        XCTAssertEqual(AnswerEvaluator.normalize("Łódź — ÓSEMKA!"), "lodz osemka")
    }

    func testBestReadingOfSpeechWins() {
        let best = AnswerEvaluator.best(of: ["cut", "caught", "cat"], for: produced("cat"))
        XCTAssertEqual(best.text, "cat")
        XCTAssertEqual(best.accuracy, .correct)

        let none = AnswerEvaluator.best(of: ["dog", "duck"], for: produced("cat"))
        XCTAssertEqual(none.text, "dog", "with nothing right, show what was most likely said")
        XCTAssertEqual(none.accuracy, .incorrect)
        XCTAssertEqual(AnswerEvaluator.best(of: [], for: produced("cat")).accuracy, .incorrect)
    }

    func testSwappedNeighboursCountAsOneChange() {
        XCTAssertEqual(AnswerEvaluator.editDistance("banaan", "banana"), 1)
        XCTAssertEqual(AnswerEvaluator.editDistance("kitten", "sitting"), 3)
        XCTAssertEqual(AnswerEvaluator.editDistance("", "abc"), 3)
        XCTAssertEqual(AnswerEvaluator.editDistance("abc", "abc"), 0)
    }
}
