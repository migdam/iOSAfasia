//
//  AnswerInputViews.swift
//  AphasiaTherapy
//
//  The ways to answer: pick a picture or a text, speak, type, or check yourself
//

import SwiftUI
import UIKit

// MARK: - Choosing

struct AnswerChoicesView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.horizontalSizeClass) private var sizeClass

    let exercise: Exercise
    /// Language of the exercise.
    let language: String
    let eliminated: [String]
    let isFinished: Bool
    @Binding var selection: String

    private var options: [String] { exercise.options ?? [] }

    var body: some View {
        if let pictures = exercise.optionEmojis {
            // Two columns on a phone, one row of four on an iPad or a Mac.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
                ForEach(options.indices, id: \.self) { index in
                    choice(at: index) {
                        VStack(spacing: 4) {
                            let picture = pictures[options[index]]
                            if let picture, !picture.isEmpty {
                                EmojiPicture(emoji: picture, size: sizeClass == .regular ? 100 : 72)
                            }
                            if showsWord(options[index]) || (picture ?? "").isEmpty {
                                Text(options[index]).textStyle(.headline)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: sizeClass == .regular ? 160 : 120)
                    }
                    .accessibilityLabel(options[index])
                }
            }
        } else {
            VStack(spacing: 12) {
                ForEach(options.indices, id: \.self) { index in
                    HStack(spacing: 8) {
                        choice(at: index) {
                            Text(options[index])
                                .textStyle(.title3)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                        if SpeechService.shared.canSpeak(language) {
                            Button {
                                SpeechService.shared.speak(options[index], languageCode: language)
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel("\(localizationManager.localize("listen")): \(options[index])")
                        }
                    }
                }
            }
        }
    }

    /// Before the answer, words would turn this into matching letters. After it, those of
    /// the other pictures would give away what is to be named later on.
    private func showsWord(_ option: String) -> Bool {
        isFinished && [.right, .wrong].contains(state(of: option))
    }

    private func choice<Content: View>(at index: Int, @ViewBuilder content: () -> Content) -> some View {
        let option = options[index]
        return Button {
            selection = option
            FeedbackService.shared.selected()
        } label: {
            content()
        }
        .buttonStyle(ChoiceButtonStyle(state: state(of: option)))
        .disabled(isFinished || eliminated.contains(option))
        .accessibilityAddTraits(selection == option ? .isSelected : [])
        .accessibilityIdentifier("option-\(index)")
        // The keys 1 to 9, for an external keyboard and on a Mac.
        .modifier(NumberShortcut(number: index + 1))
    }

    private func state(of option: String) -> ChoiceButtonStyle.State {
        if isFinished, let answer = exercise.correctAnswer, AnswerEvaluator.isSameOption(option, answer) { return .right }
        if eliminated.contains(option) || (isFinished && selection == option) { return .wrong }
        return selection == option ? .selected : .idle
    }
}

private struct NumberShortcut: ViewModifier {
    let number: Int

    func body(content: Content) -> some View {
        if let key = "\(number)".first, number < 10 {
            content.keyboardShortcut(KeyEquivalent(key), modifiers: [])
        } else {
            content
        }
    }
}

struct ChoiceButtonStyle: ButtonStyle {
    enum State { case idle, selected, right, wrong }

    @Environment(\.theme) private var theme
    let state: State

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(theme.text)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(edge, lineWidth: state == .idle ? 1.5 : 3.5))
            // A mark as well as a color: not everyone can tell red from green.
            .overlay(alignment: .topTrailing) {
                if let mark {
                    Image(systemName: mark)
                        .textStyle(.title2)
                        .foregroundColor(edge)
                        .padding(8)
                }
            }
            .opacity(state == .wrong ? 0.55 : configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }

    private var edge: Color {
        switch state {
        case .idle: return theme.border
        case .selected: return theme.accent
        case .right: return theme.success
        case .wrong: return theme.error
        }
    }

    private var fill: Color {
        switch state {
        case .idle: return theme.card
        case .selected: return theme.tint(\.accent)
        case .right: return theme.tint(\.success)
        case .wrong: return theme.tint(\.error)
        }
    }

    private var mark: String? {
        switch state {
        case .idle: return nil
        case .selected: return "circle.inset.filled"
        case .right: return "checkmark.circle.fill"
        case .wrong: return "xmark.circle.fill"
        }
    }
}

// MARK: - Speaking and typing

enum SpokenAnswer: Equatable {
    case heard(String)
    case nothing
}

struct ProducedAnswerView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    @ObservedObject var recognizer: SpeechRecognitionService
    /// Typing makes no sense when the task is to say something.
    let allowsTyping: Bool
    let allowsVoice: Bool
    let spokenAnswer: SpokenAnswer?
    @Binding var answer: String
    let onSpeak: () -> Void
    let onSubmit: () -> Void
    let onSelfCheck: () -> Void

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        if recognizer.state == .starting {
            starting
        } else if recognizer.state == .listening {
            listening
        } else {
            VStack(spacing: 12) {
                if allowsVoice, canSpeak {
                    Button(action: onSpeak) {
                        Label(phrases.text("say_it"), systemImage: "mic.fill")
                    }
                    .buttonStyle(.primary)
                    .accessibilityIdentifier("say-it")
                }
                voiceNote

                if allowsTyping {
                    TextField(phrases.text(allowsVoice ? "or_type_answer" : "type_answer"), text: $answer)
                        .textStyle(.title3)
                        .foregroundColor(theme.text)
                        // Correcting the spelling would hide what is being practiced.
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .submitLabel(.done)
                        .onSubmit(onSubmit)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 56)
                        .background(RoundedRectangle(cornerRadius: 14).fill(theme.card))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1.5))
                        .accessibilityLabel(phrases.text("your_answer"))
                        .accessibilityIdentifier("answer-field")
                }

                Button(phrases.text("self_check"), action: onSelfCheck)
                    .textStyle(.headline)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("self-check")
            }
        }
    }

    private var canSpeak: Bool {
        switch recognizer.state {
        case .notAllowed, .unavailable: return false
        case .idle, .starting, .listening: return true
        }
    }

    /// Not "Speak now": the microphone is not on yet, and the first sounds would be lost.
    private var starting: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(phrases.text("one_moment"))
                .textStyle(.title2)
                .foregroundColor(theme.text)
        }
        .frame(maxWidth: .infinity)
        .card(tint: \.accent)
    }

    private var listening: some View {
        VStack(spacing: 12) {
            Image(systemName: "waveform")
                .font(.system(size: 44))
                .foregroundColor(theme.accent)
                .accessibilityHidden(true)
            Text(phrases.text("speak_now"))
                .textStyle(.title2)
                .fontWeight(.semibold)
                .foregroundColor(theme.text)
            Text(recognizer.heard.isEmpty ? phrases.text("speak_now_desc") : recognizer.heard)
                .textStyle(.title3)
                .foregroundColor(theme.secondaryText)
                .multilineTextAlignment(.center)
            Button(phrases.text("stop_recording")) { recognizer.finish() }
                .buttonStyle(.primary)
                .accessibilityIdentifier("stop-recording")
        }
        .frame(maxWidth: .infinity)
        .card(tint: \.accent)
    }

    @ViewBuilder
    private var voiceNote: some View {
        switch recognizer.state {
        case .notAllowed(let permission):
            note(permission == .microphone ? "microphone_off" : "speech_recognition_off")
            Button(phrases.text("open_settings")) { SystemSettings.open(permission) }
                .buttonStyle(.secondary)
        case .unavailable:
            note("voice_unavailable")
        default:
            switch spokenAnswer {
            case .heard(let text): line(phrases.fill("heard", ["text": text]))
            case .nothing: line(phrases.text("nothing_heard"))
            case nil: EmptyView()
            }
        }
    }

    /// Why speaking is not possible, and what is.
    private func note(_ key: String) -> some View {
        line(phrases.text(key) + " " + phrases.text(allowsTyping ? "type_or_self_check" : "only_self_check"))
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .textStyle(.body)
            .foregroundColor(theme.secondaryText)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("voice-note")
    }
}

// MARK: - Checking yourself

/// Shows and plays the answer and lets the person compare. For when speech is not
/// recognised, or simply preferred.
struct SelfCheckView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    /// Nil when the answer is visible elsewhere.
    let answer: String?
    let onListen: () -> Void
    let onRate: (AnswerAccuracy) -> Void

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        VStack(spacing: 12) {
            if let answer {
                Text(answer)
                    .textStyle(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(theme.text)
                    .multilineTextAlignment(.center)
            }
            Button(action: onListen) {
                Label(phrases.text("listen_again"), systemImage: "speaker.wave.2.fill")
            }
            .buttonStyle(.secondary)

            Text(phrases.text("self_check_question"))
                .textStyle(.title3)
                .foregroundColor(theme.text)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ratings }
                VStack(spacing: 8) { ratings }
            }
        }
        .frame(maxWidth: .infinity)
        .card(tint: \.accent)
    }

    @ViewBuilder
    private var ratings: some View {
        rating("self_check_yes", icon: "checkmark", .correct)
        rating("self_check_almost", icon: "circle.lefthalf.filled", .approximate)
        rating("self_check_no", icon: "xmark", .incorrect)
    }

    private func rating(_ key: String, icon: String, _ accuracy: AnswerAccuracy) -> some View {
        Button {
            onRate(accuracy)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                Text(phrases.text(key)).lineLimit(2).minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.secondary)
        .accessibilityIdentifier(key)
    }
}

// MARK: - System settings

enum SystemSettings {
    @MainActor
    static func open(_ permission: SpeechRecognitionService.Permission) {
        #if targetEnvironment(macCatalyst)
        let list = permission == .microphone ? "Privacy_Microphone" : "Privacy_SpeechRecognition"
        open("x-apple.systempreferences:com.apple.preference.security?\(list)")
        #else
        open(UIApplication.openSettingsURLString)
        #endif
    }

    @MainActor
    static func openNotifications() {
        #if targetEnvironment(macCatalyst)
        open("x-apple.systempreferences:com.apple.preference.notifications")
        #else
        open(UIApplication.openNotificationSettingsURLString)
        #endif
    }

    @MainActor
    private static func open(_ address: String) {
        if let url = URL(string: address) { UIApplication.shared.open(url) }
    }
}
