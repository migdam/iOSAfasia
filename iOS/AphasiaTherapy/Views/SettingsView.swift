//
//  SettingsView.swift
//  AphasiaTherapy
//
//  Account, appearance, voice, practice and language. Every setting here takes effect
//  at once and is remembered.
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    @EnvironmentObject private var localizationManager: LocalizationManager
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.theme) private var theme

    @State private var isAskingToLogOut = false
    @State private var isReminderNotAllowed = false
    @State private var isVoiceOnDevice: Bool?

    private var phrases: Phrasebook { localizationManager.phrasebook }
    /// Exercises are spoken and recognised in this language.
    private var contentLanguage: String {
        SampleContent.contentLanguage(for: localizationManager.currentLanguage.rawValue)
    }

    var body: some View {
        NavigationStack {
            List {
                Group {
                    accountSection
                    appearanceSection
                    soundSection
                    practiceSection
                    languageSection
                    aboutSection
                }
                .listRowBackground(theme.card)
                .foregroundColor(theme.text)
            }
            .scrollContentBackground(.hidden)
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(phrases.text("profile"))
            .alert(phrases.text("logout_question"), isPresented: $isAskingToLogOut) {
                Button(phrases.text("logout"), role: .destructive) { authManager.logout() }
                Button(phrases.text("cancel"), role: .cancel) {}
            }
        }
        .task(id: reminder) { await updateReminder() }
        .task(id: contentLanguage) {
            isVoiceOnDevice = await SpeechRecognitionService.worksOnDevice(for: contentLanguage)
        }
    }

    // MARK: - Account

    private var accountSection: some View {
        Section(header: header("account")) {
            if let user = authManager.currentUser, authManager.isAuthenticated {
                NavigationLink(destination: ProfileEditorView(user: user)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(user.name).textStyle(.headline)
                        Text(user.email).textStyle(.subheadline).foregroundColor(theme.secondaryText)
                    }
                }
                Button(phrases.text("logout")) { isAskingToLogOut = true }
                    .foregroundColor(theme.error)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(phrases.text("guest")).textStyle(.headline)
                    Text(phrases.text("guest_desc")).textStyle(.subheadline).foregroundColor(theme.secondaryText)
                }
                // Leads back to the first screen; results on this device are kept.
                Button(phrases.text("login_or_register")) { authManager.logout() }
                    .foregroundColor(theme.accent)
            }
        }
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        Section(header: header("appearance")) {
            Picker(phrases.text("screen_colors"), selection: $settings.preferences.appearance) {
                ForEach(AppPreferences.Appearance.allCases, id: \.self) {
                    Text(phrases.text($0.localizationKey)).tag($0)
                }
            }
            Toggle(phrases.text("high_contrast"), isOn: $settings.preferences.highContrast)
                .accessibilityIdentifier("high-contrast")
            Toggle(phrases.text("large_text"), isOn: $settings.preferences.largeText)
                .accessibilityIdentifier("large-text")
        }
    }

    // MARK: - Sound and voice

    private var soundSection: some View {
        Section(header: header("sound_and_voice"), footer: voiceNote) {
            Picker(phrases.text("speech_rate"), selection: $settings.preferences.speechRate) {
                ForEach(AppPreferences.SpeechRate.allCases, id: \.self) {
                    Text(phrases.text($0.localizationKey)).tag($0)
                }
            }
            if SpeechService.shared.canSpeak(contentLanguage) {
                Button {
                    SpeechService.shared.speak(
                        Phrasebook(language: contentLanguage).text("voice_sample"),
                        languageCode: contentLanguage
                    )
                } label: {
                    Label(phrases.text("play_sample"), systemImage: "speaker.wave.2.fill")
                }
                .foregroundColor(theme.accent)
            }
            Toggle(phrases.text("auto_read"), isOn: $settings.preferences.autoReadAloud)
            Toggle(phrases.text("sound_effects"), isOn: $settings.preferences.soundEffects)
            #if !targetEnvironment(macCatalyst)
            Toggle(phrases.text("haptic_feedback"), isOn: $settings.preferences.hapticFeedback)
                .accessibilityIdentifier("haptics")
            #endif
        }
    }

    /// What a patient says is sensitive, so it should be clear where it goes.
    @ViewBuilder
    private var voiceNote: some View {
        if let isVoiceOnDevice {
            Text(isVoiceOnDevice ? phrases.text("voice_on_device") : phrases.text("voice_on_server"))
                .textStyle(.body)
                .foregroundColor(theme.text)
        }
    }

    // MARK: - Practice

    private var practiceSection: some View {
        Section(header: header("practice")) {
            Toggle(phrases.text("auto_save"), isOn: $settings.preferences.autoSave)
            Toggle(phrases.text("daily_reminder"), isOn: $settings.preferences.dailyReminder)
                .accessibilityIdentifier("reminder")
            if settings.preferences.dailyReminder {
                DatePicker(phrases.text("reminder_time"), selection: reminderTime, displayedComponents: .hourAndMinute)
            }
            if isReminderNotAllowed {
                Text(phrases.text("notifications_off")).foregroundColor(theme.warning)
                Button(phrases.text("open_settings"), action: SystemSettings.openNotifications)
                    .foregroundColor(theme.accent)
            }
        }
    }

    private struct Reminder: Equatable {
        let isOn: Bool, hour: Int, minute: Int, language: Language
    }

    private var reminder: Reminder {
        Reminder(isOn: settings.preferences.dailyReminder, hour: settings.preferences.reminderHour,
                 minute: settings.preferences.reminderMinute, language: localizationManager.currentLanguage)
    }

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: settings.preferences.reminderHour,
                                  minute: settings.preferences.reminderMinute, second: 0, of: Date()) ?? Date()
        } set: { date in
            let time = Calendar.current.dateComponents([.hour, .minute], from: date)
            var changed = settings.preferences
            changed.reminderHour = time.hour ?? changed.reminderHour
            changed.reminderMinute = time.minute ?? changed.reminderMinute
            settings.preferences = changed
        }
    }

    private func updateReminder() async {
        let reminder = self.reminder
        guard reminder.isOn else {
            ReminderService.cancel()
            return
        }
        isReminderNotAllowed = false
        if await !ReminderService.schedule(hour: reminder.hour, minute: reminder.minute, phrasebook: phrases) {
            // Do not show a reminder as on when it will never come.
            settings.preferences.dailyReminder = false
            isReminderNotAllowed = true
        }
    }

    // MARK: - Language and about

    private var languageSection: some View {
        Section(header: header("language_preference")) {
            NavigationLink(destination: LanguageSelectorView()) {
                Text("\(localizationManager.currentLanguage.flag) \(localizationManager.currentLanguage.displayName)")
            }
            .accessibilityIdentifier("language")
            if localizationManager.isAITranslationAvailable {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(phrases.text("ai_translation"), isOn: Binding(
                        get: { localizationManager.useAITranslation },
                        set: { localizationManager.toggleAITranslation($0) }
                    ))
                    Text(phrases.text("ai_translation_desc"))
                        .textStyle(.subheadline)
                        .foregroundColor(theme.secondaryText)
                }
                if localizationManager.isLoadingTranslations {
                    ProgressView(phrases.text("loading"))
                }
            }
        }
    }

    private var aboutSection: some View {
        Section(header: header("about")) {
            NavigationLink(phrases.text("how_to_practice"), destination: HowToPracticeView())
            NavigationLink(phrases.text("about"), destination: AboutView())
        }
    }

    private func header(_ key: String) -> some View {
        Text(localizationManager.localize(key))
            .foregroundColor(theme.secondaryText)
    }
}

// MARK: - Profile

private struct ProfileEditorView: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    @EnvironmentObject private var localizationManager: LocalizationManager
    @EnvironmentObject private var settings: SettingsStore

    @State private var name: String
    @State private var email: String
    @State private var resultKey: String?

    init(user: User) {
        _name = State(initialValue: user.name)
        _email = State(initialValue: user.email)
    }

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        Form {
            TextField(phrases.text("name"), text: $name)
                .textContentType(.name)
            TextField(phrases.text("email"), text: $email)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .keyboardType(.emailAddress)
            Button(phrases.text("save"), action: save)
                .disabled(authManager.isLoading || name.isEmpty || email.isEmpty)
            if let resultKey {
                Text(phrases.text(resultKey))
            }
        }
        .navigationTitle(phrases.text("account"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() {
        let profile = UserProfile(
            name: name,
            email: email,
            preferredLanguage: localizationManager.currentLanguage.rawValue,
            settings: settings.preferences.accountSettings
        )
        resultKey = nil
        Task {
            resultKey = await authManager.updateProfile(profile) ? "profile_saved" : "profile_not_saved"
        }
    }
}

// MARK: - Help and about

private struct HowToPracticeView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    private struct Step: Identifiable {
        let id: String // key of the text
        let icon: String
    }

    private let steps = [
        Step(id: "how_step_1", icon: "calendar"),
        Step(id: "how_step_2", icon: "speaker.wave.2.fill"),
        Step(id: "how_step_3", icon: "mic.fill"),
        Step(id: "how_step_4", icon: "lightbulb.fill"),
        Step(id: "how_step_5", icon: "pause.circle.fill")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(steps) { step in
                    HStack(spacing: 16) {
                        Image(systemName: step.icon)
                            .textStyle(.title)
                            .foregroundColor(theme.accent)
                            .frame(width: 44)
                            .accessibilityHidden(true)
                        Text(localizationManager.localize(step.id))
                            .textStyle(.title3)
                            .foregroundColor(theme.text)
                    }
                    .card()
                }
            }
            .padding(16)
            .readableWidth()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle(localizationManager.localize("how_to_practice"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AboutView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    private var phrases: Phrasebook { localizationManager.phrasebook }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 80))
                    .foregroundColor(theme.accent)
                    .accessibilityHidden(true)
                Text(phrases.text("app_name"))
                    .textStyle(.largeTitle)
                    .fontWeight(.bold)
                Text(phrases.text("about_text"))
                    .textStyle(.title3)
                Text(phrases.text("about_disclaimer"))
                    .textStyle(.title3)
                    .foregroundColor(theme.warning)
                    .card(tint: \.warning)

                VStack(alignment: .leading, spacing: 12) {
                    row("contact") { Link("support@aphasiatherapy.com", destination: URL(string: "mailto:support@aphasiatherapy.com")!) }
                    row("website") { Link("aphasiatherapy.com", destination: URL(string: "https://aphasiatherapy.com")!) }
                    row("version") { Text(version) }
                }
                .card()
            }
            .foregroundColor(theme.text)
            .multilineTextAlignment(.center)
            .padding(16)
            .readableWidth()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle(phrases.text("about"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row<Value: View>(_ key: String, @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(localizationManager.localize(key))
                .textStyle(.subheadline)
                .foregroundColor(theme.secondaryText)
            value()
        }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
            .environmentObject(AuthenticationManager())
            .environmentObject(LocalizationManager())
            .environmentObject(SettingsStore.shared)
    }
}
