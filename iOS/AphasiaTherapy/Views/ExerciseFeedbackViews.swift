//
//  ExerciseFeedbackViews.swift
//  AphasiaTherapy
//
//  The result of an answer, and the cues that help to find it
//

import SwiftUI

/// The result once an exercise is over, with the word that was asked for.
struct AnswerFeedbackView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    let exercise: Exercise
    let accuracy: AnswerAccuracy

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .textStyle(.title)
                .foregroundColor(color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(localizationManager.localize(accuracy.localizationKey))
                    .textStyle(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(color)
                    .accessibilityIdentifier("result")
                if let answer = exercise.correctAnswer, !answer.isEmpty {
                    if accuracy != .correct {
                        Text(localizationManager.phrasebook.fill("answer_is", ["answer": answer]))
                            .textStyle(.title3)
                            .foregroundColor(theme.text)
                    } else if !exercise.isChoice, exercise.prompt != answer {
                        // Seeing the picture and the word together helps to connect them.
                        Text(answer)
                            .textStyle(.title)
                            .fontWeight(.semibold)
                            .foregroundColor(theme.text)
                    }
                }
            }
        }
        .card(tint: tint)
    }

    private var tint: KeyPath<Palette, RGB> {
        switch accuracy {
        case .correct: return \.success
        case .approximate: return \.accent
        case .incorrect: return \.warning
        }
    }

    private var color: Color { Color(theme.palette[keyPath: tint]) }

    private var icon: String {
        switch accuracy {
        case .correct: return "checkmark.circle.fill"
        case .approximate: return "checkmark.circle"
        case .incorrect: return "arrow.right.circle"
        }
    }
}

/// After a wrong attempt, while another one is possible.
struct RetryBanner: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    let isChoice: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.counterclockwise.circle.fill")
                .textStyle(.title2)
                .accessibilityHidden(true)
            Text(isChoice ? localizationManager.localize("try_another") : localizationManager.localize("try_with_hint"))
                .textStyle(.headline)
                .accessibilityIdentifier("retry")
        }
        .foregroundColor(theme.warning)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The cues revealed so far, together on one card so that the answer stays in view.
struct RevealedCuesView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.theme) private var theme

    let cues: [Cue]
    /// Language of the exercise.
    let language: String

    var body: some View {
        if !cues.isEmpty {
            VStack(spacing: 8) {
                ForEach(cues) { cue in
                    if cue != cues.first { Divider() }
                    row(cue)
                }
            }
            .card()
        }
    }

    private func row(_ cue: Cue) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(cue.label)
                    .textStyle(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(theme.warning)
                Text(cue.text)
                    .textStyle(.title3)
                    .foregroundColor(theme.text)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("cue")

            Spacer(minLength: 0)

            if let spoken = cue.spoken, SpeechService.shared.canSpeak(language) {
                Button {
                    SpeechService.shared.speak(spoken, languageCode: language, slower: cue.kind == .slowModel)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .textStyle(.title3)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("\(localizationManager.localize("listen")): \(cue.label)")
            }
        }
    }
}
