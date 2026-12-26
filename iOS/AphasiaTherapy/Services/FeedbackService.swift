//
//  FeedbackService.swift
//  AphasiaTherapy
//
//  Sounds and vibration, as far as the settings allow
//

import AVFoundation
import UIKit

@MainActor
final class FeedbackService {
    static let shared = FeedbackService()

    private var player: AVAudioPlayer?
    private lazy var success = ToneSynthesizer.wav(ToneSynthesizer.success)
    private lazy var tryAgain = ToneSynthesizer.wav(ToneSynthesizer.tryAgain)

    private var preferences: AppPreferences { SettingsStore.shared.preferences }

    private init() {}

    /// Accompanies the result of an answer.
    func answered(_ accuracy: AnswerAccuracy) {
        if preferences.hapticFeedback {
            UINotificationFeedbackGenerator().notificationOccurred(accuracy.isCredited ? .success : .warning)
        }
        if preferences.soundEffects {
            play(accuracy.isCredited ? success : tryAgain)
        }
    }

    /// Confirms a choice from a list.
    func selected() {
        if preferences.hapticFeedback {
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }

    private func play(_ sound: Data) {
        AudioSession.prepareForPlayback {
            self.player = try? AVAudioPlayer(data: sound, fileTypeHint: AVFileType.wav.rawValue)
            self.player?.play()
        }
    }
}
