//
//  Language.swift
//  AphasiaTherapy
//
//  Languages the interface can be shown in
//

import Foundation

enum Language: String, CaseIterable, Identifiable {
    // European Languages
    case english = "en"
    case polish = "pl"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case italian = "it"
    case portuguese = "pt"
    case dutch = "nl"
    case russian = "ru"
    case ukrainian = "uk"
    case czech = "cs"
    case romanian = "ro"
    case greek = "el"
    case swedish = "sv"
    case norwegian = "no"
    case danish = "da"
    case finnish = "fi"
    case hungarian = "hu"
    case turkish = "tr"

    // Asian Languages
    case chinese = "zh"
    case japanese = "ja"
    case korean = "ko"
    case hindi = "hi"
    case bengali = "bn"
    case vietnamese = "vi"
    case thai = "th"
    case indonesian = "id"
    case filipino = "fil"
    case malay = "ms"

    // Middle Eastern Languages
    case arabic = "ar"
    case hebrew = "he"
    case persian = "fa"
    case urdu = "ur"

    // Other Languages
    case swahili = "sw"
    case afrikaans = "af"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        // European
        case .english: return "English"
        case .polish: return "Polski"
        case .spanish: return "Español"
        case .french: return "Français"
        case .german: return "Deutsch"
        case .italian: return "Italiano"
        case .portuguese: return "Português"
        case .dutch: return "Nederlands"
        case .russian: return "Русский"
        case .ukrainian: return "Українська"
        case .czech: return "Čeština"
        case .romanian: return "Română"
        case .greek: return "Ελληνικά"
        case .swedish: return "Svenska"
        case .norwegian: return "Norsk"
        case .danish: return "Dansk"
        case .finnish: return "Suomi"
        case .hungarian: return "Magyar"
        case .turkish: return "Türkçe"

        // Asian
        case .chinese: return "中文"
        case .japanese: return "日本語"
        case .korean: return "한국어"
        case .hindi: return "हिन्दी"
        case .bengali: return "বাংলা"
        case .vietnamese: return "Tiếng Việt"
        case .thai: return "ไทย"
        case .indonesian: return "Bahasa Indonesia"
        case .filipino: return "Filipino"
        case .malay: return "Bahasa Melayu"

        // Middle Eastern
        case .arabic: return "العربية"
        case .hebrew: return "עברית"
        case .persian: return "فارسی"
        case .urdu: return "اردو"

        // Other
        case .swahili: return "Kiswahili"
        case .afrikaans: return "Afrikaans"
        }
    }

    var flag: String {
        switch self {
        // European
        case .english: return "🇬🇧"
        case .polish: return "🇵🇱"
        case .spanish: return "🇪🇸"
        case .french: return "🇫🇷"
        case .german: return "🇩🇪"
        case .italian: return "🇮🇹"
        case .portuguese: return "🇵🇹"
        case .dutch: return "🇳🇱"
        case .russian: return "🇷🇺"
        case .ukrainian: return "🇺🇦"
        case .czech: return "🇨🇿"
        case .romanian: return "🇷🇴"
        case .greek: return "🇬🇷"
        case .swedish: return "🇸🇪"
        case .norwegian: return "🇳🇴"
        case .danish: return "🇩🇰"
        case .finnish: return "🇫🇮"
        case .hungarian: return "🇭🇺"
        case .turkish: return "🇹🇷"

        // Asian
        case .chinese: return "🇨🇳"
        case .japanese: return "🇯🇵"
        case .korean: return "🇰🇷"
        case .hindi: return "🇮🇳"
        case .bengali: return "🇧🇩"
        case .vietnamese: return "🇻🇳"
        case .thai: return "🇹🇭"
        case .indonesian: return "🇮🇩"
        case .filipino: return "🇵🇭"
        case .malay: return "🇲🇾"

        // Middle Eastern
        case .arabic: return "🇸🇦"
        case .hebrew: return "🇮🇱"
        case .persian: return "🇮🇷"
        case .urdu: return "🇵🇰"

        // Other
        case .swahili: return "🇰🇪"
        case .afrikaans: return "🇿🇦"
        }
    }

    var isRTL: Bool {
        switch self {
        case .arabic, .hebrew, .persian, .urdu:
            return true
        default:
            return false
        }
    }
}

extension Language {
    /// Languages with built-in exercises and interface texts written for them,
    /// rather than translated by a machine.
    static let withBuiltInContent: [Language] = [.english, .polish]

    /// The best match for the languages set on the device, in order of preference. One
    /// with exercises goes first: with Ukrainian and then Polish on the list, Polish is
    /// more use than Ukrainian, which would show everything in English.
    ///
    /// Someone with aphasia should not have to find a language menu first.
    static func preferred(from identifiers: [String] = Locale.preferredLanguages) -> Language {
        let languages = identifiers.compactMap { identifier -> Language? in
            let code = identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).first?.lowercased() ?? ""
            return ["nb", "nn"].contains(code) ? .norwegian : Language(rawValue: code)
        }
        return languages.first(where: withBuiltInContent.contains) ?? languages.first ?? .english
    }
}
