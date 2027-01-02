//
//  AppPreferences.swift
//  AphasiaTherapy
//
//  Settings the person chose, kept on the device
//

import Foundation

struct AppPreferences: Codable, Equatable {
    enum Appearance: String, Codable, CaseIterable {
        case system, light, dark

        var localizationKey: String { "appearance_\(rawValue)" }
    }

    enum SpeechRate: String, Codable, CaseIterable {
        case verySlow = "very_slow"
        case slow
        case normal

        var localizationKey: String { "rate_\(rawValue)" }

        /// Relative to the default speed of the synthesizer. Slower speech is easier
        /// to follow with aphasia, so "slow" is the default.
        var multiplier: Float {
            switch self {
            case .verySlow: return 0.65
            case .slow: return 0.85
            case .normal: return 1
            }
        }

        /// One step slower, for "listen again, more slowly".
        var slower: SpeechRate { self == .normal ? .slow : .verySlow }
    }

    var appearance = Appearance.system
    var highContrast = false
    var largeText = false

    var speechRate = SpeechRate.slow
    /// Read each new question aloud without being asked.
    var autoReadAloud = true
    var soundEffects = true
    var hapticFeedback = true

    /// Keep an unfinished session so it can be continued later.
    var autoSave = true
    var dailyReminder = false
    var reminderHour = 10
    var reminderMinute = 0

    static let storageKey = "app_preferences"

    init() {}

    /// Missing or unreadable values keep their defaults, so adding a setting in a
    /// later version does not reset the others.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func read<T: Decodable>(_ key: CodingKeys, into value: inout T) {
            if let stored = try? values.decodeIfPresent(T.self, forKey: key) { value = stored }
        }
        read(.appearance, into: &appearance)
        read(.highContrast, into: &highContrast)
        read(.largeText, into: &largeText)
        read(.speechRate, into: &speechRate)
        read(.autoReadAloud, into: &autoReadAloud)
        read(.soundEffects, into: &soundEffects)
        read(.hapticFeedback, into: &hapticFeedback)
        read(.autoSave, into: &autoSave)
        read(.dailyReminder, into: &dailyReminder)
        read(.reminderHour, into: &reminderHour)
        read(.reminderMinute, into: &reminderMinute)
    }

    static func load(from defaults: UserDefaults = .standard) -> AppPreferences {
        defaults.codable(forKey: storageKey) ?? AppPreferences()
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.setCodable(self, forKey: Self.storageKey)
    }

    /// The part of the settings that the account stores on the server.
    var accountSettings: UserSettings {
        UserSettings(notifications: dailyReminder, soundEffects: soundEffects,
                     hapticFeedback: hapticFeedback, autoSave: autoSave)
    }
}
