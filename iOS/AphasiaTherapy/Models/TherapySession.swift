//
//  TherapySession.swift
//  AphasiaTherapy
//
//  Therapy session data models
//

import Foundation

struct TherapySession: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var description: String
    var type: SessionType
    var difficulty: Difficulty
    var exercises: [Exercise]
    var estimatedDuration: Int // in minutes
    /// Language the exercises are written in. Prompts are read aloud and answers
    /// are recognised in this language, whatever language the interface uses.
    var language: String
    var imageURL: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case type
        case difficulty
        case exercises
        case estimatedDuration = "estimated_duration"
        case language
        case imageURL = "image_url"
    }
}

enum SessionType: String, Codable, CaseIterable {
    case wordNaming = "word_naming"
    case sentenceCompletion = "sentence_completion"
    case comprehension = "comprehension"
    case repetition = "repetition"
    case reading = "reading"
    case writing = "writing"
    /// Several skills in one session, as in the daily practice.
    case mixed = "mixed"

    /// Key of the translated name.
    var localizationKey: String { rawValue }

    var icon: String {
        switch self {
        case .wordNaming: return "text.bubble"
        case .sentenceCompletion: return "text.quote"
        case .comprehension: return "ear"
        case .repetition: return "arrow.triangle.2.circlepath"
        case .reading: return "book"
        case .writing: return "pencil"
        case .mixed: return "calendar"
        }
    }
}

enum Difficulty: String, Codable, CaseIterable {
    case beginner
    case intermediate
    case advanced

    /// Key of the translated name.
    var localizationKey: String { "difficulty_\(rawValue)" }

    var harder: Difficulty? {
        switch self {
        case .beginner: return .intermediate
        case .intermediate: return .advanced
        case .advanced: return nil
        }
    }

    var easier: Difficulty? {
        switch self {
        case .beginner: return nil
        case .intermediate: return .beginner
        case .advanced: return .intermediate
        }
    }
}

struct Exercise: Codable, Identifiable, Equatable {
    let id: String
    var prompt: String
    var type: ExerciseType
    var options: [String]?
    var correctAnswer: String?
    var imageURL: String?
    var audioURL: String?
    var hints: [String]?

    // The fields below are optional so that exercises sent by an older backend
    // still decode.

    /// Picture to name, as an emoji. Works offline and in every size.
    var emoji: String?
    /// Pictures for the answer options, keyed by the option text.
    var optionEmojis: [String: String]?
    /// Other answers that are just as right, e.g. "bike" for "bicycle".
    var acceptedAnswers: [String]?
    /// How the prompt is presented. `nil` means as text.
    var presentation: PromptPresentation?
    /// The skill this exercise trains, for sessions that mix skills.
    var skill: SessionType?
    var level: Difficulty?

    enum CodingKeys: String, CodingKey {
        case id
        case prompt
        case type
        case options
        case correctAnswer = "correct_answer"
        case imageURL = "image_url"
        case audioURL = "audio_url"
        case hints
        case emoji
        case optionEmojis = "option_emojis"
        case acceptedAnswers = "accepted_answers"
        case presentation
        case skill
        case level
    }
}

extension Exercise {
    /// Whether the answer is picked from a list instead of produced. An empty list
    /// counts as "no list", so there is always some way to answer.
    var isChoice: Bool { !(options ?? []).isEmpty }

    /// The prompt with its blank filled in, e.g. "Day and night.", or nil without a blank.
    var completedPrompt: String? {
        guard let answer = correctAnswer, prompt.contains("___") else { return nil }
        return prompt.replacingOccurrences(of: "_{3,}", with: answer, options: .regularExpression)
    }

    /// Whether the prompt is heard first, with its text hidden.
    var isAudioFirst: Bool { presentation == .audioFirst }

    /// Whether the task is to say something after the model.
    func isRepetition(in session: TherapySession) -> Bool {
        (skill ?? session.type) == .repetition
    }
}

enum PromptPresentation: String, Codable {
    /// The prompt is shown as text; listening is optional.
    case text
    /// The prompt is played first and its text stays hidden until asked for.
    case audioFirst = "audio_first"
}

enum ExerciseType: String, Codable {
    case multipleChoice = "multiple_choice"
    case fillInBlank = "fill_in_blank"
    case voiceResponse = "voice_response"
    case matching = "matching"
    case sequencing = "sequencing"
}

struct SessionProgress: Codable, Identifiable {
    let id: String
    var sessionId: String
    var userId: String
    var score: Double
    var completedExercises: Int
    var totalExercises: Int
    var timeSpent: Int // in seconds
    var completedAt: Date
    var answers: [ExerciseAnswer]

    enum CodingKeys: String, CodingKey {
        case id
        case sessionId = "session_id"
        case userId = "user_id"
        case score
        case completedExercises = "completed_exercises"
        case totalExercises = "total_exercises"
        case timeSpent = "time_spent"
        case completedAt = "completed_at"
        case answers
    }

    var percentageComplete: Double {
        guard totalExercises > 0 else { return 0 }
        return (Double(completedExercises) / Double(totalExercises)) * 100
    }
}

struct ExerciseAnswer: Codable, Equatable {
    var exerciseId: String
    var userAnswer: String
    var isCorrect: Bool
    var timeSpent: Int // in seconds

    enum CodingKeys: String, CodingKey {
        case exerciseId = "exercise_id"
        case userAnswer = "user_answer"
        case isCorrect = "is_correct"
        case timeSpent = "time_spent"
    }
}

struct ProgressSubmission: Codable, Equatable {
    let sessionId: String
    let score: Double
    let completedExercises: Int
    let totalExercises: Int
    let timeSpent: Int
    let answers: [ExerciseAnswer]

    enum CodingKeys: String, CodingKey {
        case sessionId = "session_id"
        case score
        case completedExercises = "completed_exercises"
        case totalExercises = "total_exercises"
        case timeSpent = "time_spent"
        case answers
    }
}
