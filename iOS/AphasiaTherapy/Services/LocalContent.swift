//
//  LocalContent.swift
//  AphasiaTherapy
//
//  Built-in practice content and a local progress store.
//
//  These power the no-login "Practice without an account" mode and act as an
//  offline fallback, so the app is usable without a backend and a screen is never
//  a dead loading spinner. Requiring an account (email + password) is a real access
//  barrier for people with writing/memory deficits, so a zero-friction practice
//  path matters clinically.
//

import Foundation

// MARK: - Sample Content

/// Builds the built-in sessions from the word bank.
enum SampleContent {
    /// Languages with exercises of their own. Others get the English ones.
    static let languages = Language.withBuiltInContent.map(\.rawValue)

    static func contentLanguage(for language: String) -> String {
        languages.contains(language) ? language : "en"
    }

    static func sessions(language: String = "en") -> [TherapySession] {
        built[contentLanguage(for: language)] ?? []
    }

    /// Every built-in exercise, for the daily practice to choose from.
    static func exercises(language: String = "en") -> [Exercise] {
        sessions(language: language).flatMap(\.exercises)
    }

    /// Built-in sessions are unknown to the server, so their results stay on the device.
    static func isBuiltIn(_ session: TherapySession) -> Bool {
        session.id == PracticePlanner.dailySessionId(language: session.language)
            || sessions(language: session.language).contains { $0.id == session.id }
    }

    private static let built: [String: [TherapySession]] =
        Dictionary(uniqueKeysWithValues: languages.map { ($0, build(language: $0)) })

    // MARK: Building sessions

    /// Short on purpose: attention and stamina are often limited after a stroke.
    private static let exercisesPerSession = 6

    private static func build(language: String) -> [TherapySession] {
        let texts = SessionTexts.forLanguage(language)
        let words = WordBank.words(language: language)
        var sessions: [TherapySession] = []

        func add(_ skill: SessionType, _ level: Difficulty, _ text: SessionTexts.Entry, _ exercises: [Exercise]) {
            let parts = stride(from: 0, to: exercises.count, by: exercisesPerSession).map {
                Array(exercises[$0..<min($0 + exercisesPerSession, exercises.count)])
            }
            for (index, part) in parts.enumerated() {
                sessions.append(TherapySession(
                    id: "\(language)-\(text.key)-\(level.rawValue)-\(index + 1)",
                    name: parts.count > 1 ? "\(text.name) \(index + 1)" : text.name,
                    description: text.description,
                    type: skill,
                    difficulty: level,
                    exercises: part,
                    estimatedDuration: estimatedMinutes(for: part.count),
                    language: language,
                    imageURL: nil
                ))
            }
        }

        for level in Difficulty.allCases {
            let levelWords = words.filter { $0.level == level }
            add(.wordNaming, level, texts.naming, levelWords.map { naming($0, texts, language) })
            add(.comprehension, level, level == .advanced ? texts.descriptions : texts.listening,
                Array(levelWords.enumerated())
                    .filter { $0.offset % 2 == 0 }
                    .map { listening($0.element, among: levelWords, language) })
            add(.repetition, level, texts.repetition,
                WordBank.repetitions(language: language).filter { $0.level == level }.map { repeating($0, language) })

            if level != .advanced {
                add(.reading, level, texts.reading,
                    Array(levelWords.enumerated())
                        .filter { $0.offset % 2 == 1 }
                        .map { reading($0.element, among: levelWords, language) })
                add(.sentenceCompletion, level, texts.completion,
                    WordBank.completions(language: language).filter { $0.level == level }.map { completing($0, language) })
            }
            if level == .intermediate {
                add(.wordNaming, level, texts.riddles,
                    Array(levelWords.prefix(exercisesPerSession)).map { riddle($0, texts, language) })
            }
        }
        return sessions
    }

    static func estimatedMinutes(for exerciseCount: Int) -> Int {
        max(1, Int((Double(exerciseCount) * 0.75).rounded(.up)))
    }

    // MARK: Building exercises

    /// See a picture, produce the word.
    private static func naming(_ word: PracticeWord, _ texts: SessionTexts, _ language: String) -> Exercise {
        Exercise(id: "\(language)-name-\(word.key)", prompt: texts.namingPrompt, type: .fillInBlank, options: nil,
                 correctAnswer: word.text, imageURL: nil, audioURL: nil, hints: [word.kind, word.feature],
                 emoji: word.emoji, acceptedAnswers: word.accepted, skill: .wordNaming, level: word.level)
    }

    /// Hear or read a description, produce the word without a picture.
    private static func riddle(_ word: PracticeWord, _ texts: SessionTexts, _ language: String) -> Exercise {
        Exercise(id: "\(language)-riddle-\(word.key)", prompt: "\(texts.namingPrompt) \(word.feature)", type: .fillInBlank,
                 options: nil, correctAnswer: word.text, imageURL: nil, audioURL: nil, hints: [word.kind],
                 acceptedAnswers: word.accepted, skill: .wordNaming, level: word.level)
    }

    /// Hear a word (or, at the hardest level, a description) and find its picture.
    private static func listening(_ word: PracticeWord, among pool: [PracticeWord], _ language: String) -> Exercise {
        let id = "\(language)-listen-\(word.key)"
        let options = choices(for: word, among: pool, seed: id)
        let byDescription = word.level == .advanced
        return Exercise(id: id, prompt: byDescription ? word.feature : word.text, type: .multipleChoice,
                        options: options.map(\.text), correctAnswer: word.text, imageURL: nil, audioURL: nil,
                        hints: [byDescription ? word.kind : word.feature], optionEmojis: pictures(of: options),
                        presentation: .audioFirst, skill: .comprehension, level: word.level)
    }

    /// Read a word and find its picture.
    private static func reading(_ word: PracticeWord, among pool: [PracticeWord], _ language: String) -> Exercise {
        let id = "\(language)-read-\(word.key)"
        let options = choices(for: word, among: pool, seed: id)
        return Exercise(id: id, prompt: word.text, type: .multipleChoice, options: options.map(\.text),
                        correctAnswer: word.text, imageURL: nil, audioURL: nil, hints: [word.feature],
                        optionEmojis: pictures(of: options), skill: .reading, level: word.level)
    }

    private static func completing(_ phrase: PracticePhrase, _ language: String) -> Exercise {
        Exercise(id: "\(language)-finish-\(phrase.key)", prompt: phrase.prompt, type: .fillInBlank, options: nil,
                 correctAnswer: phrase.answer, imageURL: nil, audioURL: nil, hints: phrase.hints,
                 acceptedAnswers: phrase.accepted, skill: .sentenceCompletion, level: phrase.level)
    }

    private static func repeating(_ phrase: PracticePhrase, _ language: String) -> Exercise {
        Exercise(id: "\(language)-repeat-\(phrase.key)", prompt: phrase.prompt, type: .voiceResponse, options: nil,
                 correctAnswer: phrase.answer, imageURL: nil, audioURL: nil, hints: nil,
                 acceptedAnswers: phrase.accepted, skill: .repetition, level: phrase.level)
    }

    private static func pictures(of words: [PracticeWord]) -> [String: String] {
        Dictionary(words.map { ($0.text, $0.emoji) }, uniquingKeysWith: { first, _ in first })
    }

    /// The word and three others. Easy items use unrelated pictures; from the medium
    /// level on they come from the same group where possible, so that understanding
    /// roughly ("some fruit") is no longer enough.
    private static func choices(for word: PracticeWord, among pool: [PracticeWord], seed: String) -> [PracticeWord] {
        var generator = SeededGenerator(seed: seed)
        let others = pool.filter { $0.key != word.key }.shuffled(using: &generator)
        let related = others.filter { $0.group == word.group }
        let unrelated = others.filter { $0.group != word.group }
        let ranked = word.level == .beginner ? unrelated + related : related + unrelated
        return ([word] + ranked.prefix(3)).shuffled(using: &generator)
    }
}

/// Names and descriptions of the built-in sessions, in the language of the exercises.
private struct SessionTexts {
    struct Entry { let key: String, name: String, description: String }

    let naming, riddles, listening, descriptions, reading, repetition, completion: Entry
    let namingPrompt: String

    static func forLanguage(_ language: String) -> SessionTexts {
        language == "pl" ? polish : english
    }

    private static let english = SessionTexts(
        naming: Entry(key: "naming", name: "Name the picture", description: "Look at the picture. Say or type the word."),
        riddles: Entry(key: "riddles", name: "Guess the word", description: "Read the clue. Say or type the word."),
        listening: Entry(key: "listening", name: "Listen and find", description: "Listen to the word. Tap the picture."),
        descriptions: Entry(key: "listening", name: "Listen and guess", description: "Listen to the clue. Tap the picture."),
        reading: Entry(key: "reading", name: "Read and find", description: "Read the word. Tap the picture."),
        repetition: Entry(key: "repetition", name: "Say it after me", description: "Listen. Then say the same."),
        completion: Entry(key: "completion", name: "Finish the sentence", description: "Say or type the missing word."),
        namingPrompt: "What is this?"
    )

    private static let polish = SessionTexts(
        naming: Entry(key: "naming", name: "Nazwij obrazek", description: "Obejrzyj obrazek. Powiedz lub wpisz słowo."),
        riddles: Entry(key: "riddles", name: "Zgadnij słowo", description: "Przeczytaj opis. Powiedz lub wpisz słowo."),
        listening: Entry(key: "listening", name: "Posłuchaj i znajdź", description: "Posłuchaj słowa. Wybierz obrazek."),
        descriptions: Entry(key: "listening", name: "Posłuchaj i zgadnij", description: "Posłuchaj opisu. Wybierz obrazek."),
        reading: Entry(key: "reading", name: "Przeczytaj i znajdź", description: "Przeczytaj słowo. Wybierz obrazek."),
        repetition: Entry(key: "repetition", name: "Powtórz za mną", description: "Posłuchaj. Potem powiedz to samo."),
        completion: Entry(key: "completion", name: "Dokończ zdanie", description: "Powiedz lub wpisz brakujące słowo."),
        namingPrompt: "Co to jest?"
    )
}

/// Shuffles the same way every time for the same seed, so an exercise looks the same
/// when a session is resumed. Swift's own hashing changes with every launch.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: String) {
        state = seed.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01b3 }
    }

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        return z ^ (z >> 31)
    }
}

// MARK: - Local Progress Store

/// Keeps finished sessions on the device, so Home and Progress can show real
/// results to guests and while offline.
final class LocalProgressStore {
    static let shared = LocalProgressStore()

    /// Years of daily practice. The totals and the days in a row are counted from these.
    static let maxEntries = 2000

    static let key = "local_progress_history"
    private let defaults: UserDefaults
    private var key: String { ResultsOwner.key(Self.key, in: defaults) }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func record(
        sessionName: String,
        type: SessionType,
        score: Double,
        timeSpent: Int,
        exercisesCompleted: Int,
        now: Date = Date()
    ) {
        var history = loadHistory()
        let entry = SessionHistory(
            id: UUID().uuidString,
            sessionName: sessionName,
            score: score,
            completedAt: now,
            timeSpent: timeSpent,
            exercisesCompleted: exercisesCompleted,
            sessionType: type.rawValue
        )
        history.insert(entry, at: 0)
        defaults.setCodable(Array(history.prefix(Self.maxEntries)), forKey: key)
    }

    func loadHistory() -> [SessionHistory] {
        defaults.codable(forKey: key) ?? []
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }

    /// Builds a `UserProgress` snapshot from locally-stored history.
    func userProgress(now: Date = Date(), calendar: Calendar = .current) -> UserProgress {
        let history = loadHistory()

        return UserProgress(
            totalSessions: history.count,
            completedSessions: history.count,
            averageScore: Self.average(history.map(\.score)),
            totalTimeSpent: history.map(\.timeSpent).reduce(0, +),
            streak: Self.streak(history.map(\.completedAt), now: now, calendar: calendar),
            lastSessionDate: history.first?.completedAt,
            sessionHistory: history,
            performanceByType: Self.performanceByType(history)
        )
    }

    static func performanceByType(_ history: [SessionHistory]) -> [String: TypePerformance] {
        let byType = Dictionary(grouping: history.filter { $0.sessionType != nil }) { $0.sessionType ?? "" }
        return byType.mapValues { sessions in
            // Compare the earlier half with the later half, once there is enough to
            // compare. Two single sessions would only show chance.
            let scores = sessions.sorted { $0.completedAt < $1.completedAt }.map(\.score)
            let half = scores.count / 2
            let improvement = scores.count >= 4
                ? average(Array(scores.suffix(half))) - average(Array(scores.prefix(half)))
                : 0
            return TypePerformance(
                sessionsCompleted: sessions.count,
                averageScore: average(scores),
                totalTimeSpent: sessions.map(\.timeSpent).reduce(0, +),
                improvement: improvement
            )
        }
    }

    private static func average(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    /// Counts consecutive days (ending today or yesterday) that contain a session.
    /// Yesterday counts because today is not over yet.
    static func streak(_ dates: [Date], now: Date, calendar: Calendar) -> Int {
        let days = Set(dates.map { calendar.startOfDay(for: $0) })

        var day = calendar.startOfDay(for: now)
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  days.contains(yesterday) else { return 0 }
            day = yesterday
        }

        var streak = 0
        while days.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }
}

extension UserProgress {
    /// Results from the server together with those of the built-in sessions, which only
    /// this device knows about.
    func combined(with local: UserProgress, now: Date = Date(), calendar: Calendar = .current) -> UserProgress {
        func average(_ first: Double, _ firstCount: Int, _ second: Double, _ secondCount: Int) -> Double {
            let count = firstCount + secondCount
            return count == 0 ? 0 : (first * Double(firstCount) + second * Double(secondCount)) / Double(count)
        }

        let history = (sessionHistory + local.sessionHistory).sorted { $0.completedAt > $1.completedAt }
        return UserProgress(
            totalSessions: totalSessions + local.totalSessions,
            completedSessions: completedSessions + local.completedSessions,
            averageScore: average(averageScore, completedSessions, local.averageScore, local.completedSessions),
            totalTimeSpent: totalTimeSpent + local.totalTimeSpent,
            // The server may send only part of the history, so its own count can be higher.
            streak: max(streak, LocalProgressStore.streak(history.map(\.completedAt), now: now, calendar: calendar)),
            lastSessionDate: history.first?.completedAt ?? lastSessionDate,
            sessionHistory: history,
            performanceByType: performanceByType.merging(local.performanceByType) { remote, local in
                TypePerformance(
                    sessionsCompleted: remote.sessionsCompleted + local.sessionsCompleted,
                    averageScore: average(remote.averageScore, remote.sessionsCompleted,
                                          local.averageScore, local.sessionsCompleted),
                    totalTimeSpent: remote.totalTimeSpent + local.totalTimeSpent,
                    improvement: average(remote.improvement, remote.sessionsCompleted,
                                         local.improvement, local.sessionsCompleted)
                )
            }
        )
    }
}
