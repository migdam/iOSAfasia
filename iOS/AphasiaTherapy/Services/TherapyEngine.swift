//
//  TherapyEngine.swift
//  AphasiaTherapy
//
//  Clinically-informed answer scoring and a graduated cueing hierarchy.
//
//  People with aphasia routinely produce near-misses (phonemic/semantic
//  paraphasias, self-corrections, spelling slips). Exact-string matching scores
//  those as failures, which is both inaccurate and demoralizing. And effective
//  naming therapy provides *graduated cues to elicit* a word, rather than a single
//  hint after failure. These helpers implement both ideas.
//

import Foundation

// MARK: - Answer Evaluation

enum AnswerAccuracy: Int, Codable, Comparable {
    case incorrect
    case approximate   // close enough to credit (near-miss / self-correction)
    case correct

    /// Whether the response should be credited toward the score.
    var isCredited: Bool { self != .incorrect }

    static func < (lhs: AnswerAccuracy, rhs: AnswerAccuracy) -> Bool { lhs.rawValue < rhs.rawValue }
}

enum AnswerEvaluator {

    /// Scores an answer to an exercise.
    ///
    /// Picking from a list is either right or wrong. Tolerance belongs to answers a
    /// person produces: a list may contain "hat" next to "cat" precisely to find out
    /// whether the two are told apart.
    static func evaluate(_ userAnswer: String, for exercise: Exercise, language: String = "en") -> AnswerAccuracy {
        guard let target = exercise.correctAnswer, !trimmed(target).isEmpty else {
            // No answer key (open production): credit any genuine attempt.
            return trimmed(userAnswer).isEmpty ? .incorrect : .approximate
        }
        if exercise.isChoice {
            return isSameOption(userAnswer, target) ? .correct : .incorrect
        }
        let answer = exercise.prompt.contains("___") ? droppingPrompt(exercise.prompt, from: userAnswer) : userAnswer
        return evaluate(answer, against: target, alsoAccepting: exercise.acceptedAnswers ?? [], language: language)
    }

    /// Many people say the whole sentence, not only the missing word: "night" is what
    /// remains of "day and night".
    private static func droppingPrompt(_ prompt: String, from answer: String) -> String {
        let given = Set(words(normalize(prompt)))
        let rest = words(normalize(answer)).drop { given.contains($0) }
        return rest.isEmpty ? answer : rest.joined(separator: " ")
    }

    /// Scores several readings of the same spoken answer and keeps the best one.
    /// Speech recognition offers alternatives, and the first is not always what was
    /// said, least of all with impaired speech.
    static func best(
        of hypotheses: [String],
        for exercise: Exercise,
        language: String = "en"
    ) -> (text: String, accuracy: AnswerAccuracy) {
        var best = (text: hypotheses.first ?? "", accuracy: AnswerAccuracy.incorrect)
        for hypothesis in hypotheses {
            let accuracy = evaluate(hypothesis, for: exercise, language: language)
            if accuracy > best.accuracy { best = (hypothesis, accuracy) }
        }
        return best
    }

    /// Compares a produced answer with the target, tolerating the near-misses people
    /// with aphasia commonly make: case, accents, punctuation, minor spelling or
    /// phonemic slips, and self-corrections.
    static func evaluate(
        _ userAnswer: String,
        against correctAnswer: String,
        alsoAccepting otherAnswers: [String] = [],
        language: String = "en"
    ) -> AnswerAccuracy {
        let user = normalize(userAnswer)
        guard !user.isEmpty else { return .incorrect }

        let main = compare(user, normalize(correctAnswer), language)
        if main == .correct { return main }
        let others = otherAnswers.map { compare(user, normalize($0), language) }
        if let best = others.max(), best > main { return best }
        if main.isCredited { return main }
        if language == "pl", let byEar = spelledByEar(correctAnswer), compare(user, byEar, language).isCredited {
            return .approximate
        }

        // Part of a phrase only counts for the answer that was asked for. For an
        // alternative such as "yellow cheese", "yellow" alone names something else.
        return carriesHalf(of: normalize(correctAnswer), in: user) ? .approximate : .incorrect
    }

    /// Whether two entries of an option list are the same option. Accents count
    /// here: "kat" and "kąt" are different words.
    static func isSameOption(_ a: String, _ b: String) -> Bool {
        trimmed(a).lowercased() == trimmed(b).lowercased()
    }

    // MARK: Comparison

    private static func compare(_ user: String, _ target: String, _ language: String) -> AnswerAccuracy {
        guard !target.isEmpty else { return .incorrect }
        if user == target { return .correct }

        // "it's a cake" and "to jest kot" name the thing just as well. Speech
        // recognition may write "tooth brush".
        let said = droppingCarrierWords(words(user))
        if said.joined() == words(target).joined() { return .correct }
        guard !target.contains(" ") else { return isNearMiss(user, target) ? .approximate : .incorrect }

        let otherThings = WordBank.vocabulary(language: language)
        if said.contains(target) {
            // "A black cat" is a cat, "cat food" is not; Polish has the adjective on
            // either side. After "dog… no, cat" the word was found, but not at once.
            let isNamed = said.last == target || language == "pl"
            let isDirect = !said.contains { $0 != target && (otherThings.contains($0) || negations.contains($0)) }
            return isNamed && isDirect ? .correct : .approximate
        }
        // "horse" is not a slip of "house": it is another word altogether.
        func isOtherThing(_ word: String) -> Bool {
            otherThings.contains(word) || otherThings.contains { isInflected(word, of: $0, language) }
        }
        if said.contains(where: {
            isInflected($0, of: target, language) || (isNearMiss($0, target) && !isOtherThing($0))
        }) { return .approximate }
        return said.count > 1 && isNearMiss(said.joined(), target) ? .approximate : .incorrect
    }

    private static let negations: Set<String> = ["no", "not", "nie"]

    /// "pociong" is what "pociąg" sounds like, and a common way to misspell it. Nil for
    /// a word without such a letter.
    private static func spelledByEar(_ polish: String) -> String? {
        let word = polish.lowercased()
        let byEar = word.replacingOccurrences(of: "ą", with: "on").replacingOccurrences(of: "ę", with: "en")
        return byEar == word ? nil : normalize(byEar)
    }

    /// Whether an attempt at a phrase carries at least half of it, measured in
    /// letters. Leaving out small words is typical of agrammatic speech ("want go
    /// home"), while the small words alone ("a… of…") say nothing.
    private static func carriesHalf(of phrase: String, in user: String) -> Bool {
        let phraseWords = words(phrase)
        guard phraseWords.count > 1 else { return false }
        let userWords = words(user)
        let matched = phraseWords.filter { word in userWords.contains { $0 == word || isNearMiss($0, word) } }
        return matched.joined().count * 2 >= phraseWords.joined().count
    }

    /// Another form of the same word: "cats" for "cat", "kota" for "kot", and
    /// "okularów" for "okulary", where the last vowel makes room for the ending.
    private static func isInflected(_ answer: String, of target: String, _ language: String) -> Bool {
        guard let endings = inflections[language] else { return false }
        func isForm(of stem: Substring, with endings: Set<String>) -> Bool {
            answer.hasPrefix(stem) && endings.contains(String(answer.dropFirst(stem.count)))
        }
        if isForm(of: target[...], with: endings.any) { return true }
        // In a short word, a longer ending may well be another word ("ser", "seria").
        guard target.count > 3, let last = target.last else { return false }
        return isForm(of: target[...], with: endings.long)
            || "aeiouy".contains(last) && isForm(of: target.dropLast(), with: endings.any.union(endings.long))
    }

    private static let inflections: [String: (any: Set<String>, long: Set<String>)] = [
        "en": (["s", "es"], ["ies"]),
        "pl": (["a", "u", "y", "i", "e", "em", "om", "ow", "ek", "ami", "ach"], ["ia", "iu", "ie", "iem", "iom", "iami", "iach"])
    ]

    /// A small slip relative to the length of the word.
    private static func isNearMiss(_ answer: String, _ target: String) -> Bool {
        // A repeated letter or sound ("kott", "banaana") is not a different word.
        if collapsingRepeats(answer) == collapsingRepeats(target) { return true }
        let allowed = allowedEdits(forLength: target.count)
        return allowed > 0 && editDistance(answer, target) <= allowed
    }

    /// One letter in four, but none for words of up to three letters: there, one changed
    /// letter makes another word ("cat" and "hat", "kot" and "kos").
    static func allowedEdits(forLength length: Int) -> Int { length / 4 }

    /// Words that often lead up to the answer without being part of it.
    private static let carrierWords: Set<String> = [
        "a", "an", "the", "it", "its", "s", "is", "this", "that", "these", "those", "are", "they",
        "um", "uh", "er", "erm", "hmm",
        "to", "jest", "sa", "ten", "ta", "te", "no", "eee", "yyy"
    ]

    private static func droppingCarrierWords(_ words: [String]) -> [String] {
        var rest = words[...]
        while rest.count > 1, let first = rest.first, carrierWords.contains(first) {
            rest = rest.dropFirst()
        }
        return Array(rest)
    }

    // MARK: Normalization

    /// Lowercases, strips diacritics, and reduces any run of non-alphanumerics to a
    /// single space so punctuation and accents don't cause false negatives.
    ///
    /// No locale is used on purpose: with the device's own locale, a phone set to
    /// Turkish turns "KIWI" into "kıwı" and rejects a correct answer.
    static func normalize(_ s: String) -> String {
        let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
        var result = ""
        for scalar in folded.unicodeScalars {
            if let plain = undecomposable[scalar] {
                result.append(plain)
            } else if CharacterSet.alphanumerics.contains(scalar) {
                result.append(Character(scalar))
            } else {
                result.append(" ")
            }
        }
        return words(result).joined(separator: " ")
    }

    /// Letters whose stroke is part of the letter, so folding leaves them alone.
    private static let undecomposable: [Unicode.Scalar: Character] = [
        "ł": "l", "Ł": "l", "ø": "o", "Ø": "o", "đ": "d", "Đ": "d", "ı": "i"
    ]

    private static func words(_ s: String) -> [String] {
        s.split(separator: " ").map(String.init)
    }

    private static func trimmed(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func collapsingRepeats(_ s: String) -> String {
        var result = ""
        for character in s where character != result.last { result.append(character) }
        return result
    }

    // MARK: Edit distance

    /// Number of single-letter changes between two words. Swapping two neighbouring
    /// letters ("banaan") counts as one change.
    static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }

        var beforePrevious = [Int](repeating: 0, count: b.count + 1)
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)

        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(
                    previous[j] + 1,        // deletion
                    current[j - 1] + 1,     // insertion
                    previous[j - 1] + cost  // substitution
                )
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] {
                    current[j] = min(current[j], beforePrevious[j - 2] + 1) // swap
                }
            }
            (beforePrevious, previous, current) = (previous, current, beforePrevious)
        }
        return previous[b.count]
    }
}

// MARK: - Cueing Hierarchy

/// A single cue, ordered from least to most revealing.
struct Cue: Identifiable, Equatable {
    enum Kind: String {
        case semantic, phonemic, syllable, partialSpelling, wholeWord
        case writtenPrompt, spokenPrompt, slowModel
    }

    /// Stable, content-derived id so SwiftUI can diff cues across renders.
    var id: String { "\(kind.rawValue)-\(text)" }
    let kind: Kind
    /// Short heading, e.g. "First sound".
    let label: String
    /// The cue shown to the user.
    let text: String
    /// What to read aloud, or nil when hearing the cue would not help.
    let spoken: String?

    /// Whether the cue is of little use when it is only read, so it is spoken at once.
    var isMeantToBeHeard: Bool { [.wholeWord, .spokenPrompt, .slowModel].contains(kind) }
}

enum CueGenerator {
    /// Builds a graduated set of cues (least → most revealing) that mirror the
    /// cueing hierarchies SLPs use to *elicit* a target word. Cues are in the
    /// language of the exercise, because they describe its words.
    static func cues(
        for exercise: Exercise,
        skill: SessionType? = nil,
        language: String = "en",
        phrasebook: Phrasebook? = nil
    ) -> [Cue] {
        let phrases = phrasebook ?? Phrasebook(language: language)
        let hints = (exercise.hints ?? []).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        var cues = hints.enumerated().map { index, hint in
            Cue(kind: .semantic, label: phrases.text(index == 0 ? "cue_meaning" : "cue_clue"), text: hint, spoken: hint)
        }

        // Without a known target, the hints are the most we can offer.
        guard let answer = exercise.correctAnswer?.trimmingCharacters(in: .whitespacesAndNewlines),
              !answer.isEmpty else { return cues }

        let skill = exercise.skill ?? skill
        if exercise.isChoice {
            // The answer is one of the options, so its letters or syllables would
            // only point at the right button. Support understanding instead.
            if exercise.isAudioFirst {
                cues.append(Cue(kind: .writtenPrompt, label: phrases.text("cue_written"),
                                text: exercise.prompt, spoken: exercise.prompt))
            } else if skill == .reading {
                cues.append(Cue(kind: .spokenPrompt, label: phrases.text("cue_spoken"),
                                text: phrases.text("cue_spoken_text"), spoken: exercise.prompt))
            }
            return cues
        }

        if skill == .repetition {
            // The model is known; what helps is hearing it again, slowly.
            cues.append(Cue(kind: .slowModel, label: phrases.text("cue_slow"),
                            text: phrases.text("cue_slow_text"), spoken: answer))
            if let syllables = syllableCue(for: answer, language, phrases) { cues.append(syllables) }
            return cues
        }

        // Then the sound of the word…
        if let sound = Phonology.initialSound(answer, language: language) {
            let cueText = phrases.fill("cue_first_sound_text", ["sound": language == "en" ? sound.uppercased() : sound])
            let onset = Phonology.spokenOnset(answer, language: language).map { "\($0)…" }
            cues.append(Cue(kind: .phonemic, label: phrases.text("cue_first_sound"), text: cueText,
                            spoken: onset ?? cueText))
        }
        if let syllables = syllableCue(for: answer, language, phrases) { cues.append(syllables) }

        // …part of its spelling…
        cues.append(Cue(kind: .partialSpelling, label: phrases.text("cue_letters"),
                        text: maskedSpelling(answer), spoken: nil))

        // …and finally the whole word, to say after the model.
        cues.append(Cue(kind: .wholeWord, label: phrases.text("cue_word"),
                        text: phrases.fill("cue_word_text", ["word": answer]),
                        spoken: answer))
        return cues
    }

    private static func syllableCue(for answer: String, _ language: String, _ phrases: Phrasebook) -> Cue? {
        guard let count = Phonology.syllableCount(answer, language: language) else { return nil }
        return Cue(kind: .syllable, label: phrases.text("cue_syllables"),
                   text: phrases.fill("cue_syllables_text", ["count": phrases.counted(count, "syllable")]),
                   spoken: nil)
    }

    /// Shows the first ~half of the letters and masks the rest: "cake" -> "c a _ _".
    static func maskedSpelling(_ word: String) -> String {
        let chars = Array(word)
        let reveal = max(1, chars.count / 2)
        var parts: [String] = []
        for (index, ch) in chars.enumerated() {
            if ch == " " {
                parts.append("/")
            } else {
                parts.append(index < reveal ? String(ch) : "_")
            }
        }
        return parts.joined(separator: " ")
    }
}

// MARK: - Text for reading aloud

enum SpokenText {
    /// Prepares a prompt for the synthesizer. A blank such as "___" would be read
    /// out as "underscore"; a trailing pause is how a therapist leaves the gap.
    static func prepare(_ text: String) -> String {
        text.replacingOccurrences(of: "\\s*_{2,}\\s*[.!?]?\\s*$", with: "…", options: .regularExpression)
            .replacingOccurrences(of: "\\s*_{2,}\\s*", with: " … ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
