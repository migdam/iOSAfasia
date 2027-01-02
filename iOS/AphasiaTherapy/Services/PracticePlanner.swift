//
//  PracticePlanner.swift
//  AphasiaTherapy
//
//  Decides what to practice today.
//
//  Two ideas are combined:
//   - Spaced repetition: a word that was missed comes back the same day, a word that
//     was recalled without help comes back after 3, 7 and then 14 days.
//   - Adaptive difficulty: each skill has its own level, which goes up when most
//     answers need no help and down when half of them are missed. Aphasia affects
//     skills unevenly, so one overall level would be wrong for most people.
//
//  The intervals and thresholds are engineering defaults, to be confirmed by a
//  speech-language therapist (see CLINICAL_REVIEW.md).
//

import Foundation

enum PracticeOutcome: String, Codable {
    /// Right at once and without a cue.
    case unaided
    /// Right after a cue or another attempt, or nearly right.
    case cued
    case missed
}

// MARK: - Spaced repetition

/// What is known about one exercise.
struct ItemRecord: Codable, Equatable {
    /// 1 (just missed) to 5 (well known).
    var box: Int
    var due: Date
    var lastSeen: Date

    static let masteredBox = 4
    var isMastered: Bool { box >= Self.masteredBox }
}

enum SpacedRepetition {
    static let daysUntilDue = [1: 0, 2: 1, 3: 3, 4: 7, 5: 14]

    static func updated(
        _ record: ItemRecord?,
        with outcome: PracticeOutcome,
        now: Date,
        calendar: Calendar = .current
    ) -> ItemRecord {
        let today = calendar.startOfDay(for: now)
        let box: Int
        switch outcome {
        case .missed:
            box = 1
        case .cued:
            // Needing help means it is not settled yet: see it again soon.
            box = max(2, (record?.box ?? 1) - 1)
        case .unaided:
            if let record {
                // Repeating a word within minutes says little about remembering it,
                // so it only moves up once it was due.
                guard calendar.startOfDay(for: record.due) <= today else {
                    return ItemRecord(box: record.box, due: record.due, lastSeen: now)
                }
                box = min(record.box + 1, 5)
            } else {
                box = 3
            }
        }
        let due = calendar.date(byAdding: .day, value: daysUntilDue[box] ?? 0, to: today) ?? today
        return ItemRecord(box: box, due: due, lastSeen: now)
    }
}

// MARK: - Adaptive difficulty

/// The level of one skill and the latest results at that level.
struct SkillState: Codable, Equatable {
    var level: Difficulty = .beginner
    var recent: [PracticeOutcome] = []
    /// Until the first difficulty shows, three right answers in a row are enough to
    /// move up, so that a mildly affected person is not kept on easy words for weeks.
    var isPlacing = true

    static let placementRun = 3
    static let window = 8
    static let minimumResults = 6
    static let shareToMoveUp = 0.8
    static let shareToMoveDown = 0.5

    mutating func add(_ outcome: PracticeOutcome, at resultLevel: Difficulty) {
        guard resultLevel == level else { return }
        if outcome != .unaided { isPlacing = false }
        recent = Array((recent + [outcome]).suffix(Self.window))

        if isPlacing, recent.count >= Self.placementRun {
            move(to: level.harder)
            return
        }
        guard recent.count >= Self.minimumResults else { return }
        if share(of: .unaided) >= Self.shareToMoveUp {
            move(to: level.harder)
        } else if share(of: .missed) >= Self.shareToMoveDown {
            move(to: level.easier)
        }
    }

    private mutating func move(to newLevel: Difficulty?) {
        guard let newLevel else { return }
        level = newLevel
        recent = []
    }

    private func share(of outcome: PracticeOutcome) -> Double {
        Double(recent.filter { $0 == outcome }.count) / Double(recent.count)
    }
}

// MARK: - Practice profile

/// Everything the planner remembers about a person's practice.
struct PracticeProfile: Codable, Equatable {
    var items: [String: ItemRecord] = [:]
    var skills: [String: SkillState] = [:]
    var lastDailyPractice: Date?

    func level(of skill: SessionType, language: String) -> Difficulty {
        skills[Self.key(skill, language)]?.level ?? .beginner
    }

    mutating func record(
        _ outcome: PracticeOutcome,
        for exercise: Exercise,
        language: String,
        now: Date,
        calendar: Calendar = .current
    ) {
        items[exercise.id] = SpacedRepetition.updated(items[exercise.id], with: outcome, now: now, calendar: calendar)
        if let skill = exercise.skill, let level = exercise.level {
            skills[Self.key(skill, language), default: SkillState()].add(outcome, at: level)
        }
    }

    func isDailyPracticeDone(now: Date, calendar: Calendar = .current) -> Bool {
        lastDailyPractice.map { calendar.isDate($0, inSameDayAs: now) } ?? false
    }

    var masteredCount: Int { items.values.filter(\.isMastered).count }
    var inPracticeCount: Int { items.count - masteredCount }

    /// Levels are kept per language: aphasia may affect the languages of a
    /// multilingual person differently.
    private static func key(_ skill: SessionType, _ language: String) -> String {
        "\(language)-\(skill.rawValue)"
    }
}

// MARK: - Planning a session

enum PracticePlanner {
    static let sessionSize = 8
    /// Leaves room for something new even when much is due.
    static let maxReviews = 5
    static let skills: [SessionType] = [.comprehension, .wordNaming, .repetition, .sentenceCompletion, .reading]

    static func dailySessionId(language: String) -> String { "\(language)-daily" }

    static func dailySession(
        language: String,
        profile: PracticeProfile,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> TherapySession {
        let language = SampleContent.contentLanguage(for: language)
        let phrases = Phrasebook(language: language)
        let exercises = dailyExercises(
            from: SampleContent.exercises(language: language),
            language: language, profile: profile, now: now, calendar: calendar
        )
        return TherapySession(
            id: dailySessionId(language: language),
            name: phrases.text("daily_practice"),
            description: phrases.text("daily_practice_desc"),
            type: .mixed,
            difficulty: .beginner,
            exercises: exercises,
            estimatedDuration: SampleContent.estimatedMinutes(for: exercises.count),
            language: language,
            imageURL: nil
        )
    }

    static func dailyExercises(
        from pool: [Exercise],
        language: String,
        profile: PracticeProfile,
        now: Date,
        calendar: Calendar = .current,
        size: Int = sessionSize
    ) -> [Exercise] {
        let today = calendar.startOfDay(for: now)
        let seen = pool.compactMap { exercise in profile.items[exercise.id].map { (exercise: exercise, record: $0) } }

        // Hardest first, then the longest overdue.
        let due = seen.filter { $0.record.due <= today }
            .sorted { ($0.record.box, $0.record.due, $0.exercise.id) < ($1.record.box, $1.record.due, $1.exercise.id) }
            .map(\.exercise)
        let later = seen.filter { $0.record.due > today }
            .sorted { ($0.record.due, $0.record.box, $0.exercise.id) < ($1.record.due, $1.record.box, $1.exercise.id) }
            .map(\.exercise)

        var chosen: [Exercise] = []
        var concepts: Set<String> = []
        func take(_ candidates: [Exercise], upTo limit: Int) {
            for exercise in candidates where chosen.count < limit {
                // Hearing "cat" and then naming a cat would give the answer away.
                guard concepts.insert(concept(of: exercise)).inserted else { continue }
                chosen.append(exercise)
            }
        }
        take(due, upTo: min(maxReviews, size))
        take(newExercises(from: pool, language: language, profile: profile, avoiding: concepts), upTo: size)
        take(due, upTo: size)
        take(later, upTo: size)

        return arranged(chosen, profile: profile)
    }

    /// New exercises at the level of each skill, taking turns between the skills. Each
    /// is about another word, also compared with the words already chosen.
    private static func newExercises(
        from pool: [Exercise],
        language: String,
        profile: PracticeProfile,
        avoiding chosen: Set<String>
    ) -> [Exercise] {
        // On days with little room for something new, a fixed order would always leave out
        // the last skills.
        let seenCounts = Dictionary(grouping: pool.filter { profile.items[$0.id] != nil }, by: \.skill).mapValues(\.count)
        let turns = skills.enumerated()
            .sorted { (seenCounts[$0.element] ?? 0, $0.offset) < (seenCounts[$1.element] ?? 0, $1.offset) }
            .map(\.element)
        var queues = turns.map { skill -> [Exercise] in
            let unseen = pool.filter { $0.skill == skill && profile.items[$0.id] == nil }
            let level = profile.level(of: skill, language: language)
            // When a level has run out, prefer an easier exercise to a harder one.
            let order = [level, level.easier, level.easier?.easier, level.harder, level.harder?.harder].compactMap { $0 }
            return order.flatMap { wanted in unseen.filter { $0.level == wanted } }
        }
        var concepts = chosen
        var result: [Exercise] = []
        while queues.contains(where: { !$0.isEmpty }) {
            for index in queues.indices {
                guard let next = queues[index].firstIndex(where: { !concepts.contains(concept(of: $0)) }) else {
                    queues[index] = []
                    continue
                }
                let exercise = queues[index].remove(at: next)
                concepts.insert(concept(of: exercise))
                result.append(exercise)
            }
        }
        return result
    }

    /// Opens with something the person is likely to manage, and avoids two tasks of
    /// the same kind in a row.
    private static func arranged(_ exercises: [Exercise], profile: PracticeProfile) -> [Exercise] {
        var remaining = exercises
        var result: [Exercise] = []

        let best = remaining.indices.max { (profile.items[remaining[$0].id]?.box ?? 0) < (profile.items[remaining[$1].id]?.box ?? 0) }
        if let best, (profile.items[remaining[best].id]?.box ?? 0) >= 3 {
            result.append(remaining.remove(at: best))
        } else if let easiest = remaining.firstIndex(where: { $0.isChoice }) {
            // Recognising is usually easier than producing a word.
            result.append(remaining.remove(at: easiest))
        }

        while !remaining.isEmpty {
            let next = remaining.firstIndex { $0.skill != result.last?.skill } ?? 0
            result.append(remaining.remove(at: next))
        }
        return result
    }

    /// The word an exercise is about: "cat" for both "en-name-cat" and "en-listen-cat".
    private static func concept(of exercise: Exercise) -> String {
        exercise.id.split(separator: "-").last.map(String.init) ?? exercise.id
    }
}

// MARK: - Storage

/// Keeps the practice profile on the device.
final class PracticeStore {
    static let shared = PracticeStore()

    static let key = "practice_profile"
    private let defaults: UserDefaults
    private var key: String { ResultsOwner.key(Self.key, in: defaults) }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var profile: PracticeProfile {
        defaults.codable(forKey: key) ?? PracticeProfile()
    }

    func record(_ outcome: PracticeOutcome, for exercise: Exercise, language: String, now: Date = Date()) {
        var updated = profile
        updated.record(outcome, for: exercise, language: language, now: now)
        defaults.setCodable(updated, forKey: key)
    }

    func markDailyPracticeDone(now: Date = Date()) {
        var updated = profile
        updated.lastDailyPractice = now
        defaults.setCodable(updated, forKey: key)
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}
