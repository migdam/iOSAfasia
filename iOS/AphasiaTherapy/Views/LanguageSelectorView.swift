//
//  LanguageSelectorView.swift
//  AphasiaTherapy
//
//  Language selection view with support for 30+ languages
//

import SwiftUI

struct LanguageSelectorView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    @State private var searchText = ""

    private var phrases: Phrasebook { localizationManager.phrasebook }

    private struct LanguageGroup: Identifiable {
        let id: String // key of the title
        let languages: [Language]
    }

    private let groups = [
        LanguageGroup(id: "languages_european", languages: [
            .english, .polish, .spanish, .french, .german, .italian, .portuguese, .dutch, .russian, .ukrainian,
            .czech, .romanian, .greek, .swedish, .norwegian, .danish, .finnish, .hungarian, .turkish
        ]),
        LanguageGroup(id: "languages_asian", languages: [
            .chinese, .japanese, .korean, .hindi, .bengali, .vietnamese, .thai, .indonesian, .filipino, .malay
        ]),
        LanguageGroup(id: "languages_middle_eastern", languages: [.arabic, .hebrew, .persian, .urdu]),
        LanguageGroup(id: "languages_other", languages: [.swahili, .afrikaans])
    ]

    var body: some View {
        List {
            Group {
                if searchText.isEmpty {
                    Section(header: header("current_language"), footer: note) {
                        LanguageRow(language: localizationManager.currentLanguage, isSelected: true)
                    }
                }
                ForEach(groups) { group in
                    let languages = matching(group.languages)
                    if !languages.isEmpty {
                        Section(header: header(group.id)) {
                            ForEach(languages) { language in
                                Button { select(language) } label: {
                                    LanguageRow(
                                        language: language,
                                        isSelected: language == localizationManager.currentLanguage
                                    )
                                }
                                .accessibilityIdentifier("language-\(language.rawValue)")
                            }
                        }
                    }
                }
            }
            .listRowBackground(theme.card)
        }
        .scrollContentBackground(.hidden)
        .background(theme.background.ignoresSafeArea())
        .searchable(text: $searchText, prompt: phrases.text("search_languages"))
        .navigationTitle(phrases.text("language_preference"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var note: some View {
        Text(localizationManager.isAITranslationAvailable
             ? phrases.text("ai_languages_note") : phrases.text("ai_not_set_up"))
            .foregroundColor(theme.secondaryText)
    }

    private func header(_ key: String) -> some View {
        Text(localizationManager.localize(key))
            .foregroundColor(theme.secondaryText)
    }

    private func matching(_ languages: [Language]) -> [Language] {
        guard !searchText.isEmpty else { return languages }
        return languages.filter {
            $0.displayName.localizedCaseInsensitiveContains(searchText)
                || $0.rawValue.localizedCaseInsensitiveContains(searchText)
        }
    }

    private func select(_ language: Language) {
        localizationManager.setLanguage(language)
        FeedbackService.shared.selected()
        dismiss()
    }
}

// MARK: - Language Row

struct LanguageRow: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    let language: Language
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(language.flag)
                .textStyle(.title2)
                .accessibilityHidden(true)
            Text(language.displayName)
                .textStyle(.title3)
                .foregroundColor(theme.text)
            if isTranslatedByAI {
                Image(systemName: "sparkles")
                    .foregroundColor(theme.accent)
                    .accessibilityLabel(localizationManager.localize("ai_language"))
            }
            Spacer()
            if isSelected {
                Image(systemName: "checkmark")
                    .textStyle(.headline)
                    .foregroundColor(theme.accent)
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var isTranslatedByAI: Bool {
        localizationManager.isAITranslationAvailable && localizationManager.useAITranslation
            && !Language.withBuiltInContent.contains(language)
    }
}

struct LanguageSelectorView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            LanguageSelectorView()
                .environmentObject(LocalizationManager())
        }
    }
}
