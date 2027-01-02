//
//  ExercisePromptView.swift
//  AphasiaTherapy
//
//  What an exercise asks: a picture, a text, or something to listen to
//

import SwiftUI
import UIKit

/// An emoji drawn as a picture. As text, assistive technology could read out its name,
/// which is the answer.
struct EmojiPicture: View {
    let emoji: String
    let size: CGFloat

    private static let cache = NSCache<NSString, UIImage>()

    var body: some View {
        let picture = Self.picture(of: emoji, size: size)
        Image(uiImage: picture)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: picture.size.width, maxHeight: picture.size.height)
    }

    private static func picture(of emoji: String, size: CGFloat) -> UIImage {
        let key = "\(emoji) \(size)" as NSString
        if let known = cache.object(forKey: key) { return known }
        let text = NSAttributedString(string: emoji, attributes: [.font: UIFont.systemFont(ofSize: size)])
        let picture = UIGraphicsImageRenderer(size: text.size()).image { _ in text.draw(at: .zero) }
        cache.setObject(picture, forKey: key)
        return picture
    }
}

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
            .textStyle(.subheadline)
            .foregroundColor(theme.secondaryText)

            ProgressView(value: Double(current), total: Double(max(total, 1)))
                .accessibilityHidden(true)
        }
    }
}

struct ExercisePromptView: View {
    @EnvironmentObject private var localizationManager: LocalizationManager
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.theme) private var theme

    let exercise: Exercise
    let skill: SessionType
    /// Language of the exercise.
    let language: String
    let showsText: Bool
    let isFinished: Bool
    /// Leaves room for cues or the result.
    let isCompact: Bool

    private var phrases: Phrasebook { localizationManager.phrasebook }

    var body: some View {
        VStack(spacing: 16) {
            if let instruction {
                Text(phrases.text(instruction))
                    .textStyle(.headline)
                    .foregroundColor(theme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if hasPicture || showsText {
                pictureAndQuestion {
                    picture
                    if showsText { question }
                }
            }

            // Listening is the task here, so the button is the main thing to see.
            if offersListening, exercise.isAudioFirst {
                listenButton { Label(phrases.text("listen_again"), systemImage: "speaker.wave.2.fill") }
                    .buttonStyle(.secondary)
            }
        }
        .card()
    }

    private var hasPicture: Bool { !(exercise.emoji ?? "").isEmpty || exercise.imageURL != nil }

    /// Side by side where every line counts, as above the keyboard of a phone: what is to
    /// be named has to stay in view.
    private var pictureAndQuestion: AnyLayout {
        isCompact && sizeClass != .regular
            ? AnyLayout(HStackLayout(spacing: 12))
            : AnyLayout(VStackLayout(spacing: 16))
    }

    @ViewBuilder
    private var picture: some View {
        if let emoji = exercise.emoji, !emoji.isEmpty {
            // VoiceOver adds that it is an image.
            EmojiPicture(emoji: emoji, size: pictureSize)
                .accessibilityLabel(phrases.text("picture_to_name"))
                .accessibilityIdentifier("picture")
        }
        if let imageURL = exercise.imageURL.flatMap(URL.init(string:)) {
            AsyncImage(url: imageURL) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit()
                } else if phase.error != nil {
                    Image(systemName: "photo")
                        .textStyle(.largeTitle)
                        .foregroundColor(theme.secondaryText)
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: isCompact ? 130 : 200)
            .accessibilityLabel(phrases.text("picture_to_name"))
        }
    }

    private var question: some View {
        HStack(spacing: 12) {
            Text(prompt)
                .textStyle(exercise.isAudioFirst || skill == .reading || skill == .repetition ? .largeTitle : .title2)
                .fontWeight(.semibold)
                .foregroundColor(theme.text)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("prompt")
            if offersListening, !exercise.isAudioFirst {
                listenButton { Image(systemName: "speaker.wave.2.fill").textStyle(.title2) }
                    .buttonStyle(.compactSecondary)
            }
        }
    }

    private func listenButton<Content: View>(@ViewBuilder label: () -> Content) -> some View {
        Button {
            SpeechService.shared.speak(prompt, languageCode: language)
        } label: {
            label()
        }
        .keyboardShortcut("l", modifiers: .command)
        .accessibilityLabel(phrases.text(exercise.isAudioFirst ? "listen_again" : "listen"))
        .accessibilityIdentifier("listen")
    }

    /// With the result, the whole sentence.
    private var prompt: String { isFinished ? exercise.completedPrompt ?? exercise.prompt : exercise.prompt }

    private var pictureSize: CGFloat {
        if sizeClass == .regular { return isCompact ? 140 : 200 }
        return isCompact ? 90 : 130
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
