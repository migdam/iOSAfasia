//
//  LocalizationManager.swift
//  AphasiaTherapy
//
//  Provides the texts of the interface in the chosen language. English and Polish are
//  built in; other languages can be translated by AI when that has been set up.
//  Exercises are never translated: rhymes, sounds and syllables do not carry over.
//

import Foundation
import SwiftUI

class LocalizationManager: ObservableObject {
    @Published var currentLanguage: Language {
        didSet {
            guard currentLanguage != oldValue else { return }
            UserDefaults.standard.set(currentLanguage.rawValue, forKey: "selectedLanguage")
            Task { await loadAITranslations() }
        }
    }

    @Published var isLoadingTranslations = false
    @Published var useAITranslation = true

    /// AI translations, per language.
    @Published private var translations: [Language: [String: String]] = [:]
    private let translationService = TranslationService.shared

    init() {
        // The language chosen earlier, otherwise the language of the device.
        currentLanguage = UserDefaults.standard.string(forKey: "selectedLanguage").flatMap(Language.init(rawValue:))
            ?? Language.preferred()

        // bool(forKey:) returns false for an unset key, which would turn the
        // translation off on the first launch.
        if UserDefaults.standard.object(forKey: "useAITranslation") != nil {
            useAITranslation = UserDefaults.standard.bool(forKey: "useAITranslation")
        }
        Task { await loadAITranslations() }
    }

    /// Whether other languages than the built-in ones can be shown at all.
    var isAITranslationAvailable: Bool { translationService.isConfigured }

    /// For dates and numbers.
    var locale: Locale { Locale(identifier: currentLanguage.rawValue) }

    // MARK: - Texts

    func localize(_ key: String) -> String {
        if let builtIn = Translations.table(for: currentLanguage.rawValue)?[key] { return builtIn }
        if useAITranslation, let translated = translations[currentLanguage]?[key] { return translated }
        return Translations.english[key] ?? key
    }

    /// Texts of the interface, with values and plurals filled in.
    var phrasebook: Phrasebook {
        Phrasebook(language: currentLanguage.rawValue, lookup: localize)
    }

    /// Texts that belong to an exercise, such as its cues. They follow the language of
    /// the exercise, even when the interface is in another one.
    func contentPhrasebook(for language: String) -> Phrasebook {
        Translations.table(for: language) == nil ? phrasebook : Phrasebook(language: language)
    }

    // MARK: - AI translation

    @MainActor
    func loadAITranslations() async {
        let language = currentLanguage
        guard useAITranslation, translationService.isConfigured,
              Translations.table(for: language.rawValue) == nil,
              translations[language] == nil else { return }

        isLoadingTranslations = true
        defer { isLoadingTranslations = false }
        do {
            let translated = try await translationService.translateBatch(
                texts: Array(Set(Translations.english.values)),
                to: language,
                from: .english
            )
            translations[language] = Translations.english.compactMapValues { translated[$0] }
        } catch {
            print("Failed to load AI translations: \(error)")
        }
    }

    func toggleAITranslation(_ enabled: Bool) {
        useAITranslation = enabled
        UserDefaults.standard.set(enabled, forKey: "useAITranslation")
        if enabled {
            Task { await loadAITranslations() }
        }
    }

    func setLanguage(_ language: Language) {
        currentLanguage = language
    }
}
