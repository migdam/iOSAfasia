//
//  Phonology.swift
//  AphasiaTherapy
//
//  Sound structure of words, per language.
//
//  Cues such as "it starts with…" and "it has 2 syllables" are only useful when
//  they are right, and the rules differ between languages: "szafa" starts with
//  one sound, "sz", and "morze" has two syllables while "stone" has one. Where no
//  rule has been written for a language, these functions return nil and the cue is
//  left out: no cue is better than a wrong one.
//

import Foundation

enum Phonology {

    // MARK: - Syllables

    /// Number of syllables in a word or phrase, or nil when it cannot be told.
    static func syllableCount(_ text: String, language: String) -> Int? {
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
        guard !words.isEmpty else { return nil }

        let count: Int
        switch language {
        case "en": count = words.map(englishSyllables).reduce(0, +)
        case "pl": count = words.map(polishSyllables).reduce(0, +)
        default: return nil
        }
        return count > 0 ? count : nil
    }

    /// Counts vowel groups, then corrects for the silent "e" at the end.
    private static func englishSyllables(_ word: String) -> Int {
        let vowels = Set("aeiouy")
        let letters = Array(word)
        var count = 0
        var previousWasVowel = false
        for letter in letters {
            let isVowel = vowels.contains(letter)
            if isVowel && !previousWasVowel { count += 1 }
            previousWasVowel = isVowel
        }

        if count > 1, hasSilentE(letters) { count -= 1 }
        return max(count, 1)
    }

    /// Whether the last "e" is only written: "cake", "grapes", "washed".
    private static func hasSilentE(_ letters: [Character]) -> Bool {
        let vowels = Set("aeiouy")
        let last = letters.count - 1
        guard last >= 2 else { return false }
        let position: Int
        if letters[last] == "e" {
            position = last
        } else if letters[last - 1] == "e", letters[last] == "s" || letters[last] == "d" {
            position = last - 1
        } else {
            return false
        }
        guard position >= 2 else { return false }
        let before = letters[position - 1], beforeThat = letters[position - 2]
        guard !vowels.contains(before) else { return false }
        // In "apple" and "tables" the "le" after a consonant is a syllable of its own.
        if before == "l", !vowels.contains(beforeThat) { return false }

        switch letters[last] {
        case "s": // but "glasses", "boxes", "oranges", "watches"
            return !"sxzcg".contains(before) && !(before == "h" && "cs".contains(beforeThat))
        case "d": // but "wanted"
            return !"td".contains(before)
        default:
            return true
        }
    }

    /// In Polish every vowel letter is a syllable, except "i" that only softens the
    /// consonant before another vowel ("ciasto") and the diphthongs "au" and "eu"
    /// ("auto").
    private static func polishSyllables(_ word: String) -> Int {
        let vowels = Set("aąeęioóuy")
        let letters = Array(word)
        // In "nauka" and "zaufanie" the "a" belongs to the prefix, and in "muzeum"
        // the "um" is an ending, so the two vowels are spoken separately.
        let hiatusAtStart = word.hasPrefix("nau") || word.hasPrefix("zau")
        let hiatusAtEnd = word.hasSuffix("eum")

        var count = 0
        for (index, letter) in letters.enumerated() where vowels.contains(letter) {
            let next = index + 1 < letters.count ? letters[index + 1] : nil
            if letter == "i", let next, vowels.contains(next) { continue }
            if letter == "u", index > 0, letters[index - 1] == "a" || letters[index - 1] == "e" {
                let separate = (hiatusAtStart && index == 2) || (hiatusAtEnd && index == letters.count - 2)
                if !separate { continue }
            }
            count += 1
        }
        return count // may be 0: "w" and "z" are words without a syllable
    }

    // MARK: - First sound

    /// The letters that spell the first sound, e.g. "sz" for "szafa" and "sh" for
    /// "sheep". Returns nil for scripts where a first letter is not a sound cue.
    static func initialSound(_ text: String, language: String) -> String? {
        guard let word = firstWord(text) else { return nil }
        let lower = word.lowercased()

        let clusters: [String]
        switch language {
        case "pl":
            if let soft = softConsonant(lower) { return soft }
            clusters = ["sz", "cz", "rz", "ch", "dż", "dź", "dz"]
        case "en":
            clusters = ["sh", "ch", "th", "ph", "wh", "kn", "wr", "qu"]
        default:
            clusters = []
        }
        if let match = clusters.first(where: lower.hasPrefix) { return match }
        return String(lower.prefix(1))
    }

    /// "siatka" starts with the sound "ś", written "si" before a vowel.
    private static func softConsonant(_ word: String) -> String? {
        let vowels = Set("aąeęoóuy")
        for (spelling, sound) in [("dzi", "dź"), ("si", "ś"), ("ci", "ć"), ("zi", "ź"), ("ni", "ń")]
        where word.hasPrefix(spelling) {
            let rest = word.dropFirst(spelling.count)
            if let next = rest.first, vowels.contains(next) { return sound }
        }
        return nil
    }

    /// The start of the word up to and including the first vowel, e.g. "sza" for
    /// "szafa", for reading aloud. Spelling out a letter ("es zet") is not a sound
    /// cue. Only offered where spelling maps to sound reliably enough.
    static func spokenOnset(_ text: String, language: String) -> String? {
        guard language == "pl", let word = firstWord(text)?.lowercased() else { return nil }
        let vowels = Set("aąeęioóuy")
        let letters = Array(word)
        guard let first = letters.firstIndex(where: vowels.contains) else { return nil }
        var end = first
        // Keep a softening "i" together with the vowel it belongs to: "cia", not "ci".
        if letters[first] == "i", first > 0, first + 1 < letters.count, vowels.contains(letters[first + 1]) {
            end = first + 1
        }
        // For a very short word this would give away the whole answer.
        guard end + 1 < letters.count else { return nil }
        return String(letters[0...end])
    }

    private static func firstWord(_ text: String) -> String? {
        text.split { !$0.isLetter }.first.map(String.init)
    }
}
