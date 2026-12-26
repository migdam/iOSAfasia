//
//  ExercisePromptView.swift
//  AphasiaTherapy
//
//  What an exercise asks: a picture, a text, or something to listen to
//

import SwiftUI

struct SessionProgressBar: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    let current: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(localizationManager.phrasebook.fill(
                "question_progress", ["current": "\(current)", "total": "\(total)"]
            ))
            .font(.subheadline)
            .foregroundColor(theme.secondaryText)

            ProgressView(value: Double(current), total: Double(max(total, 1)))
                .accessibilityHidden(true)
        }
    }
}

struct ExercisePromptView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    let exercise: Exercise
    let skill: SessionType
    /// Language of the exercise.
    let language: String
    let showsText: Bool

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        VStack(spacing: 16) {
            if let instruction {
                Text(phrases.text(instruction))
                    .font(.headline)
                    .foregroundColor(theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let emoji = exercise.emoji {
                Text(emoji)
                    .font(.system(size: 140))
                    .minimumScaleFactor(0.5)
                    // VoiceOver would read out the name of the picture, which is the answer.
                    .accessibilityLabel(phrases.text("picture_to_name"))
                    .accessibilityIdentifier("picture")
            }

            if let imageURL = exercise.imageURL.flatMap(URL.init(string:)) {
                AsyncImage(url: imageURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit()
                    } else if phase.error != nil {
                        Image(systemName: "photo")
                            .font(.largeTitle)
                            .foregroundColor(theme.secondaryText)
                    } else {
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .accessibilityLabel(phrases.text("picture_to_name"))
            }

            if showsText {
                Text(exercise.prompt)
                    .font(exercise.isAudioFirst || skill == .reading || skill == .repetition ? .largeTitle : .title2)
                    .fontWeight(.semibold)
                    .foregroundColor(theme.text)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("prompt")
            }

            if offersListening {
                Button {
                    SpeechService.shared.speak(exercise.prompt, languageCode: language)
                } label: {
                    Label(phrases.text(exercise.isAudioFirst ? "listen_again" : "listen"), systemImage: "speaker.wave.2.fill")
                }
                .buttonStyle(.secondary)
                .keyboardShortcut("l", modifiers: .command)
                .accessibilityIdentifier("listen")
            }
        }
        .card()
    }

    /// In a reading task, hearing the word is a cue and not a starting point.
    private var offersListening: Bool {
        !(skill == .reading && exercise.optionEmojis != nil) && SpeechService.shared.canSpeak(language)
    }

    private var instruction: String? {
        if exercise.isAudioFirst { return "instruction_listening" }
        switch skill {
        case .reading where exercise.optionEmojis != nil: return "instruction_reading"
        case .repetition: return "instruction_repetition"
        case .sentenceCompletion: return "instruction_completion"
        // Here the prompt says it all: "What is this?"
        default: return exercise.emoji == nil && exercise.skill == nil ? "question" : nil
        }
    }
}
