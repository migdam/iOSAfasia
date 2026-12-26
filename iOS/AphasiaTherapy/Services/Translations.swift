//
//  Translations.swift
//  AphasiaTherapy
//
//  Interface texts written by hand, in English and Polish.
//
//  Texts are short and concrete on purpose, and avoid idioms: that is what makes
//  them readable with aphasia. Polish texts avoid forms that assume the reader's
//  gender. `{name}` marks a value that is filled in.
//

import Foundation

// MARK: - Lookup

/// Resolves text keys in one language, with values and plurals filled in.
struct Phrasebook {
    let language: String
    private let lookup: (String) -> String

    /// Uses the built-in texts, falling back to English and then to the key.
    init(language: String) {
        self.init(language: language) { Translations.text($0, language: language) }
    }

    init(language: String, lookup: @escaping (String) -> String) {
        self.language = language
        self.lookup = lookup
    }

    func text(_ key: String) -> String { lookup(key) }

    /// Replaces each `{name}` in the text with its value.
    func fill(_ key: String, _ values: [String: String]) -> String {
        values.reduce(lookup(key)) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }

    /// A number with its noun in the right form: "3 ćwiczenia", "5 ćwiczeń".
    func counted(_ number: Int, _ noun: String) -> String {
        "\(number) \(lookup("\(noun)_\(PluralForm(for: number, language: language).rawValue)"))"
    }
}

enum PluralForm: String {
    case one, few, many

    init(for number: Int, language: String) {
        guard number != 1 else { self = .one; return }
        if language == "pl", (2...4).contains(number % 10), !(12...14).contains(number % 100) {
            self = .few
        } else {
            self = .many
        }
    }
}

enum Translations {
    static func table(for language: String) -> [String: String]? {
        switch language {
        case "en": return english
        case "pl": return polish
        default: return nil
        }
    }

    static func text(_ key: String, language: String) -> String {
        table(for: language)?[key] ?? english[key] ?? key
    }

    // MARK: - English

    static let english: [String: String] = [
        // Common
        "app_name": "Aphasia Therapy",
        "continue": "Continue",
        "cancel": "Cancel",
        "save": "Save",
        "edit": "Edit",
        "next": "Next",
        "close": "Close",
        "loading": "Loading...",
        "start": "Start",
        "ok": "OK",
        "open_settings": "Open Settings",

        // Authentication
        "login": "Log In",
        "register": "Register",
        "logout": "Log Out",
        "logout_question": "Do you want to log out?",
        "email": "Email",
        "password": "Password",
        "name": "Name",
        "confirm_password": "Confirm Password",
        "create_account": "Create Account",
        "practice_no_account": "Practice without an account",
        "practice_no_account_desc": "Start right away. No password.",
        "login_or_register": "Log in or create an account",
        "password_rule": "At least 6 characters.",
        "error_login": "The email or the password is not right.",
        "error_register": "This email cannot be used. Check it, or log in.",
        "error_connection": "No connection. You can practice without an account.",
        "error_general": "Something went wrong. Try again later.",
        "guest": "Practicing without an account",
        "guest_desc": "Your results stay on this device.",

        // Main tabs
        "home": "Home",
        "sessions": "Exercises",
        "progress": "Progress",
        "profile": "Settings",

        // Home
        "welcome": "Welcome",
        "daily_practice": "Daily practice",
        "daily_practice_desc": "Difficult words come back more often.",
        "daily_practice_done": "Done for today. Well done!",
        "practice_more": "Practice more",
        "continue_session": "Continue where you stopped",
        "start_over": "Start over",
        "browse_sessions": "All exercises",
        "recent_sessions": "Recent sessions",
        "offline_note": "No connection. Showing results from this device.",
        "waiting_to_send": "Waiting to be sent: {count}",
        "login_again": "Log in again to send your results. Until then they stay on this device.",

        // Exercise list
        "all": "All",
        "search_sessions": "Search",
        "no_sessions_found": "No exercises found",
        "difficulty_beginner": "Easy",
        "difficulty_intermediate": "Medium",
        "difficulty_advanced": "Hard",
        "content_language_note": "Exercises are available in English and Polish.",

        // Exercise types
        "word_naming": "Naming",
        "sentence_completion": "Finish the sentence",
        "comprehension": "Listening",
        "repetition": "Repeating",
        "reading": "Reading",
        "writing": "Writing",
        "mixed": "Daily practice",

        // Doing an exercise
        "question": "Question",
        "question_progress": "Question {current} of {total}",
        "instruction_listening": "Listen. Tap the picture.",
        "instruction_reading": "Read. Tap the picture.",
        "instruction_repetition": "Listen and repeat.",
        "instruction_completion": "Finish the sentence.",
        "listen": "Listen",
        "listen_again": "Listen again",
        "picture_to_name": "Picture to name",
        "your_answer": "Your answer",
        "type_answer": "Type your answer",
        "or_type_answer": "Or type your answer",
        "check_answer": "Check",
        "correct": "Correct!",
        "almost": "Almost!",
        "incorrect": "Not this time",
        "answer_is": "The answer is: {answer}",
        "try_with_hint": "Not yet. Here is a hint. Try again.",
        "try_another": "Not this one. Try again.",
        "hint": "Hint",
        "skip": "Skip",
        "finish_session": "Finish",
        "leave_session": "Stop",
        "leave_question": "Stop without saving?",
        "leave_desc": "Your answers from this session will be lost.",
        "leave_confirm": "Stop",
        "no_exercises": "This session has no exercises.",

        // Answering by voice
        "say_it": "Say it",
        "speak_now": "Speak now",
        "speak_now_desc": "Take your time.",
        "stop_recording": "I am done",
        "heard": "Heard: “{text}”",
        "nothing_heard": "Nothing was heard. Try again.",
        "microphone_off": "The microphone is off for this app. You can still type or check yourself.",
        "voice_unavailable": "Speech recognition is not available now. You can still type or check yourself.",
        "voice_unavailable_repeat": "Speech recognition is not available now. You can still check yourself.",
        "self_check": "Check myself",
        "self_check_question": "Did you say it?",
        "self_check_yes": "Yes",
        "self_check_almost": "Almost",
        "self_check_no": "No",

        // Cues
        "cue_meaning": "Meaning",
        "cue_clue": "Clue",
        "cue_first_sound": "First sound",
        "cue_first_sound_text": "It starts with “{sound}”.",
        "cue_syllables": "Syllables",
        "cue_syllables_text": "It has {count}.",
        "cue_letters": "Letters",
        "cue_word": "The word",
        "cue_word_text": "The word is “{word}”. Say it aloud.",
        "cue_written": "Written down",
        "cue_spoken": "Read aloud",
        "cue_spoken_text": "Listen to the word.",
        "cue_slow": "Slower",
        "cue_slow_text": "Listen again, more slowly.",

        // Counted nouns
        "syllable_one": "syllable",
        "syllable_few": "syllables",
        "syllable_many": "syllables",
        "exercise_one": "exercise",
        "exercise_few": "exercises",
        "exercise_many": "exercises",
        "minute_one": "minute",
        "minute_few": "minutes",
        "minute_many": "minutes",
        "day_one": "day",
        "day_few": "days",
        "day_many": "days",
        "session_one": "session",
        "session_few": "sessions",
        "session_many": "sessions",

        // Results
        "session_complete": "Session complete!",
        "your_score": "Your score",
        "correct_answers": "Correct answers",
        "on_your_own": "On your own",
        "hints_used": "Hints used",
        "time_taken": "Time",
        "back": "Done",

        // Progress
        "total_sessions": "Sessions",
        "average_score": "Average score",
        "time_spent": "Practice time",
        "current_streak": "Days in a row",
        "words_mastered": "Words mastered",
        "words_in_practice": "Words in practice",
        "performance_chart": "Results over time",
        "performance_by_type": "Results by type",
        "session_history": "History",
        "no_progress_yet": "No results yet. Finish a session to see them here.",
        "range_week": "Week",
        "range_month": "Month",
        "range_year": "Year",
        "range_all": "All",
        "chart_date": "Date",
        "chart_score": "Score",

        // Settings
        "account": "Account",
        "profile_saved": "Changes saved",
        "profile_not_saved": "The changes were not saved. Try again later.",
        "language_preference": "Language",
        "ai_translation": "AI translation",
        "ai_translation_desc": "Translates the buttons and menus into other languages. Exercises are never translated by AI.",
        "appearance": "Appearance",
        "screen_colors": "Screen colors",
        "appearance_system": "Same as device",
        "appearance_light": "Light",
        "appearance_dark": "Dark",
        "high_contrast": "High contrast",
        "large_text": "Large text",
        "sound_and_voice": "Sound and voice",
        "speech_rate": "Speaking speed",
        "rate_very_slow": "Very slow",
        "rate_slow": "Slow",
        "rate_normal": "Normal",
        "voice_sample": "This is how questions will sound.",
        "play_sample": "Play a sample",
        "auto_read": "Read questions aloud",
        "sound_effects": "Sound effects",
        "haptic_feedback": "Vibration",
        "voice_on_device": "What you say is recognized on this device.",
        "voice_on_server": "What you say is sent to Apple to be recognized.",
        "practice": "Practice",
        "auto_save": "Save unfinished sessions",
        "daily_reminder": "Daily reminder",
        "reminder_time": "Time",
        "reminder_title": "Time to practice",
        "reminder_body": "Your daily practice is ready.",
        "notifications_off": "Notifications are off for this app. Turn them on in Settings.",
        "about": "About",
        "version": "Version",
        "about_text": "Exercises for people with aphasia: naming, listening, repeating, reading and finishing sentences.",
        "about_disclaimer": "This app supports therapy. It does not replace a speech-language therapist.",
        "contact": "Contact",
        "website": "Website",
        "how_to_practice": "How to practice",
        "how_step_1": "Practice a little every day.",
        "how_step_2": "Tap Listen to hear the question.",
        "how_step_3": "Say your answer, or type it.",
        "how_step_4": "Stuck? Tap the light bulb for a hint.",
        "how_step_5": "Tired? Stop. You can continue later.",

        // Language picker
        "search_languages": "Search languages",
        "current_language": "Current language",
        "languages_european": "European languages",
        "languages_asian": "Asian languages",
        "languages_middle_eastern": "Middle Eastern languages",
        "languages_other": "Other languages",
        "ai_languages_note": "Languages with a star are translated by AI. The quality may vary.",
        "ai_language": "Translated by AI",
        "ai_not_set_up": "AI translation is not set up. Other languages show English texts for now."
    ]

    // MARK: - Polish

    static let polish: [String: String] = [
        // Common
        "app_name": "Terapia Afazji",
        "continue": "Dalej",
        "cancel": "Anuluj",
        "save": "Zapisz",
        "edit": "Edytuj",
        "next": "Dalej",
        "close": "Zamknij",
        "loading": "Ładowanie...",
        "start": "Zacznij",
        "ok": "OK",
        "open_settings": "Otwórz Ustawienia",

        // Authentication
        "login": "Zaloguj się",
        "register": "Załóż konto",
        "logout": "Wyloguj się",
        "logout_question": "Czy chcesz się wylogować?",
        "email": "E-mail",
        "password": "Hasło",
        "name": "Imię",
        "confirm_password": "Powtórz hasło",
        "create_account": "Załóż konto",
        "practice_no_account": "Ćwicz bez konta",
        "practice_no_account_desc": "Zacznij od razu. Bez hasła.",
        "login_or_register": "Zaloguj się lub załóż konto",
        "password_rule": "Co najmniej 6 znaków.",
        "error_login": "E-mail lub hasło się nie zgadza.",
        "error_register": "Nie można użyć tego e-maila. Sprawdź go albo zaloguj się.",
        "error_connection": "Brak połączenia. Możesz ćwiczyć bez konta.",
        "error_general": "Coś poszło nie tak. Spróbuj później.",
        "guest": "Ćwiczysz bez konta",
        "guest_desc": "Twoje wyniki zostają na tym urządzeniu.",

        // Main tabs
        "home": "Start",
        "sessions": "Ćwiczenia",
        "progress": "Postępy",
        "profile": "Ustawienia",

        // Home
        "welcome": "Witaj",
        "daily_practice": "Codzienna praktyka",
        "daily_practice_desc": "Trudne słowa wracają częściej.",
        "daily_practice_done": "Na dziś gotowe. Brawo!",
        "practice_more": "Poćwicz jeszcze",
        "continue_session": "Dokończ rozpoczętą sesję",
        "start_over": "Zacznij od nowa",
        "browse_sessions": "Wszystkie ćwiczenia",
        "recent_sessions": "Ostatnie sesje",
        "offline_note": "Brak połączenia. Pokazujemy wyniki z tego urządzenia.",
        "waiting_to_send": "Czeka na wysłanie: {count}",
        "login_again": "Zaloguj się ponownie, żeby wysłać wyniki. Do tego czasu są na tym urządzeniu.",

        // Exercise list
        "all": "Wszystkie",
        "search_sessions": "Szukaj",
        "no_sessions_found": "Nie ma takich ćwiczeń",
        "difficulty_beginner": "Łatwe",
        "difficulty_intermediate": "Średnie",
        "difficulty_advanced": "Trudne",
        "content_language_note": "Ćwiczenia są dostępne po polsku i po angielsku.",

        // Exercise types
        "word_naming": "Nazywanie",
        "sentence_completion": "Dokończ zdanie",
        "comprehension": "Słuchanie",
        "repetition": "Powtarzanie",
        "reading": "Czytanie",
        "writing": "Pisanie",
        "mixed": "Codzienna praktyka",

        // Doing an exercise
        "question": "Pytanie",
        "question_progress": "Pytanie {current} z {total}",
        "instruction_listening": "Posłuchaj. Wybierz obrazek.",
        "instruction_reading": "Przeczytaj. Wybierz obrazek.",
        "instruction_repetition": "Posłuchaj i powtórz.",
        "instruction_completion": "Dokończ zdanie.",
        "listen": "Posłuchaj",
        "listen_again": "Posłuchaj jeszcze raz",
        "picture_to_name": "Obrazek do nazwania",
        "your_answer": "Twoja odpowiedź",
        "type_answer": "Wpisz odpowiedź",
        "or_type_answer": "Albo wpisz odpowiedź",
        "check_answer": "Sprawdź",
        "correct": "Dobrze!",
        "almost": "Prawie!",
        "incorrect": "Nie tym razem",
        "answer_is": "Odpowiedź to: {answer}",
        "try_with_hint": "Jeszcze nie. Oto podpowiedź. Spróbuj ponownie.",
        "try_another": "To nie to. Spróbuj ponownie.",
        "hint": "Podpowiedź",
        "skip": "Pomiń",
        "finish_session": "Zakończ",
        "leave_session": "Przerwij",
        "leave_question": "Przerwać bez zapisywania?",
        "leave_desc": "Odpowiedzi z tej sesji przepadną.",
        "leave_confirm": "Przerwij",
        "no_exercises": "W tej sesji nie ma ćwiczeń.",

        // Answering by voice
        "say_it": "Powiedz",
        "speak_now": "Mów teraz",
        "speak_now_desc": "Nie spiesz się.",
        "stop_recording": "Gotowe",
        "heard": "Usłyszano: „{text}”",
        "nothing_heard": "Nic nie było słychać. Spróbuj ponownie.",
        "microphone_off": "Mikrofon jest wyłączony dla tej aplikacji. Możesz wpisać odpowiedź albo sprawdzić się samodzielnie.",
        "voice_unavailable": "Rozpoznawanie mowy teraz nie działa. Możesz wpisać odpowiedź albo sprawdzić się samodzielnie.",
        "voice_unavailable_repeat": "Rozpoznawanie mowy teraz nie działa. Możesz sprawdzić się samodzielnie.",
        "self_check": "Sprawdzę się samodzielnie",
        "self_check_question": "Udało się to powiedzieć?",
        "self_check_yes": "Tak",
        "self_check_almost": "Prawie",
        "self_check_no": "Nie",

        // Cues
        "cue_meaning": "Znaczenie",
        "cue_clue": "Wskazówka",
        "cue_first_sound": "Pierwsza głoska",
        "cue_first_sound_text": "Zaczyna się na „{sound}”.",
        "cue_syllables": "Sylaby",
        "cue_syllables_text": "Ma {count}.",
        "cue_letters": "Litery",
        "cue_word": "Słowo",
        "cue_word_text": "To słowo to „{word}”. Powiedz je na głos.",
        "cue_written": "Zapis",
        "cue_spoken": "Na głos",
        "cue_spoken_text": "Posłuchaj tego słowa.",
        "cue_slow": "Wolniej",
        "cue_slow_text": "Posłuchaj jeszcze raz, wolniej.",

        // Counted nouns
        "syllable_one": "sylabę",
        "syllable_few": "sylaby",
        "syllable_many": "sylab",
        "exercise_one": "ćwiczenie",
        "exercise_few": "ćwiczenia",
        "exercise_many": "ćwiczeń",
        "minute_one": "minuta",
        "minute_few": "minuty",
        "minute_many": "minut",
        "day_one": "dzień",
        "day_few": "dni",
        "day_many": "dni",
        "session_one": "sesja",
        "session_few": "sesje",
        "session_many": "sesji",

        // Results
        "session_complete": "Sesja ukończona!",
        "your_score": "Twój wynik",
        "correct_answers": "Dobre odpowiedzi",
        "on_your_own": "Samodzielnie",
        "hints_used": "Podpowiedzi",
        "time_taken": "Czas",
        "back": "Gotowe",

        // Progress
        "total_sessions": "Sesje",
        "average_score": "Średni wynik",
        "time_spent": "Czas ćwiczeń",
        "current_streak": "Dni z rzędu",
        "words_mastered": "Opanowane słowa",
        "words_in_practice": "Ćwiczone słowa",
        "performance_chart": "Wyniki w czasie",
        "performance_by_type": "Wyniki według typu",
        "session_history": "Historia",
        "no_progress_yet": "Nie ma jeszcze wyników. Ukończ sesję, a pojawią się tutaj.",
        "range_week": "Tydzień",
        "range_month": "Miesiąc",
        "range_year": "Rok",
        "range_all": "Całość",
        "chart_date": "Data",
        "chart_score": "Wynik",

        // Settings
        "account": "Konto",
        "profile_saved": "Zmiany zapisane",
        "profile_not_saved": "Nie udało się zapisać zmian. Spróbuj później.",
        "language_preference": "Język",
        "ai_translation": "Tłumaczenie AI",
        "ai_translation_desc": "Tłumaczy przyciski i menu na inne języki. Ćwiczenia nigdy nie są tłumaczone przez AI.",
        "appearance": "Wygląd",
        "screen_colors": "Kolory ekranu",
        "appearance_system": "Jak w urządzeniu",
        "appearance_light": "Jasne",
        "appearance_dark": "Ciemne",
        "high_contrast": "Wysoki kontrast",
        "large_text": "Duży tekst",
        "sound_and_voice": "Dźwięk i głos",
        "speech_rate": "Tempo mowy",
        "rate_very_slow": "Bardzo wolne",
        "rate_slow": "Wolne",
        "rate_normal": "Normalne",
        "voice_sample": "Tak będą brzmiały pytania.",
        "play_sample": "Odtwórz próbkę",
        "auto_read": "Czytaj pytania na głos",
        "sound_effects": "Efekty dźwiękowe",
        "haptic_feedback": "Wibracje",
        "voice_on_device": "To, co mówisz, jest rozpoznawane na tym urządzeniu.",
        "voice_on_server": "To, co mówisz, jest wysyłane do Apple, żeby je rozpoznać.",
        "practice": "Ćwiczenia",
        "auto_save": "Zapisuj niedokończone sesje",
        "daily_reminder": "Codzienne przypomnienie",
        "reminder_time": "Godzina",
        "reminder_title": "Czas na ćwiczenia",
        "reminder_body": "Codzienna praktyka czeka.",
        "notifications_off": "Powiadomienia są wyłączone dla tej aplikacji. Włącz je w Ustawieniach.",
        "about": "O aplikacji",
        "version": "Wersja",
        "about_text": "Ćwiczenia dla osób z afazją: nazywanie, słuchanie, powtarzanie, czytanie i kończenie zdań.",
        "about_disclaimer": "Aplikacja wspiera terapię. Nie zastępuje neurologopedy.",
        "contact": "Kontakt",
        "website": "Strona internetowa",
        "how_to_practice": "Jak ćwiczyć",
        "how_step_1": "Ćwicz po trochu, codziennie.",
        "how_step_2": "Naciśnij Posłuchaj, żeby usłyszeć pytanie.",
        "how_step_3": "Powiedz odpowiedź albo ją wpisz.",
        "how_step_4": "Trudno? Naciśnij żarówkę, a dostaniesz podpowiedź.",
        "how_step_5": "Zmęczenie? Przerwij. Dokończysz później.",

        // Language picker
        "search_languages": "Szukaj języka",
        "current_language": "Wybrany język",
        "languages_european": "Języki europejskie",
        "languages_asian": "Języki azjatyckie",
        "languages_middle_eastern": "Języki Bliskiego Wschodu",
        "languages_other": "Inne języki",
        "ai_languages_note": "Języki z gwiazdką tłumaczy AI. Jakość może być różna.",
        "ai_language": "Tłumaczenie AI",
        "ai_not_set_up": "Tłumaczenie AI nie jest skonfigurowane. W innych językach teksty będą na razie po angielsku."
    ]
}
