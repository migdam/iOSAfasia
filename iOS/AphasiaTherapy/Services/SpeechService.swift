//
//  SpeechService.swift
//  AphasiaTherapy
//
//  Text-to-speech (read-aloud) support.
//
//  Reading prompts and answer options aloud is essential for users with alexia,
//  auditory/reading comprehension deficits, or low literacy — all common in
//  aphasia. It also enables true auditory-comprehension tasks (hear it, choose it).
//

import AVFoundation
import Foundation

final class SpeechService: NSObject, ObservableObject {
    static let shared = SpeechService()

    @Published private(set) var isSpeaking = false

    private let synthesizer = AVSpeechSynthesizer()
    private var current: AVSpeechUtterance?
    /// Voices looked up so far; nil where the device has none.
    private var voices: [String: AVSpeechSynthesisVoice?] = [:]

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Makes the system load its list of voices, which can take a moment the first
    /// time, before a screen needs it.
    static func warmUp() {
        DispatchQueue.global(qos: .userInitiated).async { _ = AVSpeechSynthesisVoice.speechVoices() }
    }

    /// Speaks the given text at the speed chosen in the settings.
    ///
    /// `languageCode` is the language the text is written in (a `Language.rawValue`),
    /// which is not always the language of the interface.
    func speak(_ text: String, languageCode: String, slower: Bool = false, delay: TimeInterval = 0.1) {
        let prepared = SpokenText.prepare(text)
        guard !prepared.isEmpty, let voice = voice(for: languageCode) else { return }

        // Interrupt anything already playing so repeated taps feel responsive.
        stop()

        let rate = SettingsStore.shared.preferences.speechRate
        let utterance = AVSpeechUtterance(string: prepared)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * (slower ? rate.slower : rate).multiplier
        utterance.preUtteranceDelay = delay
        current = utterance
        isSpeaking = true
        AudioSession.prepareForPlayback {
            // It may have been stopped, or replaced by a newer text, in the meantime.
            guard utterance === self.current else { return }
            self.synthesizer.speak(utterance)
        }
    }

    func stop() {
        current = nil
        isSpeaking = false
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    /// Whether there is a voice for the language. Without one, nothing is spoken: a
    /// Polish word read by an English voice confuses more than silence.
    func canSpeak(_ languageCode: String) -> Bool {
        voice(for: languageCode) != nil
    }

    // MARK: - Private

    private func voice(for languageCode: String) -> AVSpeechSynthesisVoice? {
        if let known = voices[languageCode] { return known }
        let tag = Self.bcp47(for: languageCode)
        // Prefer a natural-sounding voice if the person has downloaded one.
        let better = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == tag && $0.quality != .default }
            .max { $0.quality.rawValue < $1.quality.rawValue }
        let voice = better ?? AVSpeechSynthesisVoice(language: tag)
        voices[languageCode] = .some(voice)
        return voice
    }

    private func finished(_ utterance: AVSpeechUtterance) {
        DispatchQueue.main.async {
            // A newer text may have started in the meantime.
            guard utterance === self.current else { return }
            self.current = nil
            self.isSpeaking = false
            AudioSession.release()
        }
    }

    /// Maps a `Language.rawValue` to a BCP-47 locale that the speech frameworks understand.
    static func bcp47(for code: String) -> String {
        switch code {
        case "en": return "en-US"
        case "pl": return "pl-PL"
        case "es": return "es-ES"
        case "fr": return "fr-FR"
        case "de": return "de-DE"
        case "it": return "it-IT"
        case "pt": return "pt-PT"
        case "nl": return "nl-NL"
        case "ru": return "ru-RU"
        case "uk": return "uk-UA"
        case "cs": return "cs-CZ"
        case "ro": return "ro-RO"
        case "el": return "el-GR"
        case "sv": return "sv-SE"
        case "no": return "nb-NO"
        case "da": return "da-DK"
        case "fi": return "fi-FI"
        case "hu": return "hu-HU"
        case "tr": return "tr-TR"
        case "zh": return "zh-CN"
        case "ja": return "ja-JP"
        case "ko": return "ko-KR"
        case "hi": return "hi-IN"
        case "th": return "th-TH"
        case "vi": return "vi-VN"
        case "id": return "id-ID"
        case "ar": return "ar-SA"
        case "he": return "he-IL"
        default: return code
        }
    }
}

extension SpeechService: AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finished(utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finished(utterance)
    }
}

// MARK: - Audio session

/// Shares the device's audio between reading aloud, sounds and the microphone.
///
/// The system can take a second or longer to answer. It is therefore asked in the
/// background, where the screen does not have to wait, and one request at a time.
enum AudioSession {
    private static let queue = DispatchQueue(label: "AudioSession", qos: .userInitiated)

    /// Heard even when the ringer is silent; other audio is lowered, not stopped.
    /// Calls `play` on the main thread once everything is ready.
    static func prepareForPlayback(then play: @escaping () -> Void) {
        queue.async {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try? session.setActive(true)
            DispatchQueue.main.async { play() }
        }
    }

    static func prepareForRecording() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                continuation.resume(with: Result {
                    let session = AVAudioSession.sharedInstance()
                    try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
                    try session.setActive(true, options: .notifyOthersOnDeactivation)
                })
            }
        }
    }

    /// Lets music or a podcast return to its normal volume.
    static func release() {
        queue.async {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
