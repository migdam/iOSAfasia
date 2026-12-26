//
//  SpeechRecognitionService.swift
//  AphasiaTherapy
//
//  Lets a person answer by speaking.
//
//  Naming is about saying a word, and typing it is a different and often more
//  impaired skill; a weak or paralysed hand is common as well. Recognition is not
//  reliable with impaired speech, though, so it is tuned to be lenient (it knows
//  which word to expect and offers several readings), it waits for almost a minute, and
//  the app always offers another way to answer.
//

import AVFoundation
import Combine
import Foundation
import Speech

@MainActor
final class SpeechRecognitionService: ObservableObject {
    enum State: Equatable {
        case idle
        case starting
        case listening
        /// The person did not allow it. The system asks for both one after the other.
        case notAllowed(Permission)
        /// No recognition for this language, no connection, or no microphone.
        case unavailable
    }

    enum Permission: Equatable { case speechRecognition, microphone }

    @Published private(set) var state: State = .idle
    /// What has been heard so far.
    @Published private(set) var heard = ""

    /// Recognition over the network stops after about a minute.
    private static let maxDuration: TimeInterval = 55
    /// How long to keep listening once the answer was heard. The start of a longer
    /// word can sound like the answer.
    private static let settlingTime: TimeInterval = 0.8
    /// How long to wait for the last words after the person has finished.
    private static let closingTime: TimeInterval = 2

    private var capture: SpeechCapture?
    private var readings: [String] = []
    private var isExpected: ([String]) -> Bool = { _ in false }
    private var onResult: ([String]) -> Void = { _ in }
    private var starting: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var settling: Task<Void, Never>?
    private var readingAloud: AnyCancellable?

    init() {
        // The microphone would hear the app itself and might take that for the answer.
        readingAloud = SpeechService.shared.$isSpeaking.sink { [weak self] isSpeaking in
            if isSpeaking, let self, self.isActive { self.cancel() }
        }
    }

    var isActive: Bool { state == .starting || state == .listening }

    /// Listens until the expected answer is heard or `finish()` is called.
    ///
    /// - Parameters:
    ///   - expected: Words that are likely to be said; recognition favors them.
    ///   - isExpected: Whether one of the readings is the answer.
    ///   - onResult: Receives the possible readings, or nothing when no one spoke.
    func start(
        language: String,
        expected: [String],
        isExpected: @escaping ([String]) -> Bool,
        onResult: @escaping ([String]) -> Void
    ) {
        guard !isActive else { return }
        SpeechService.shared.stop()
        self.isExpected = isExpected
        self.onResult = onResult
        readings = []
        heard = ""
        state = .starting

        #if DEBUG
        if let scripted = ProcessInfo.processInfo.environment["UITEST_SPEECH"] {
            pretendToHear(scripted)
            return
        }
        #endif

        // Each step can take a while, and the person may move on in the meantime.
        starting = Task {
            let refused = await Permission.requestAll()
            guard !Task.isCancelled else { return }
            if let refused { return stop(as: .notAllowed(refused)) }

            let isOnDevice = await Self.worksOnDevice(for: language)
            guard !Task.isCancelled else { return }
            guard let isOnDevice, let recognizer = Self.recognizer(for: language), recognizer.isAvailable else {
                return stop(as: .unavailable)
            }

            do {
                try await AudioSession.prepareForRecording()
                guard !Task.isCancelled else { return }
                capture = try SpeechCapture(
                    recognizer: recognizer, isOnDevice: isOnDevice, expected: expected
                ) { [weak self] event in
                    Task { @MainActor [weak self] in self?.handle(event) }
                }
                state = .listening
                timer = after(Self.maxDuration) { $0.finish() }
            } catch {
                if !Task.isCancelled { stop(as: .unavailable) }
            }
        }
    }

    /// The person is done speaking.
    func finish() {
        guard state == .listening else { return cancel() }
        settling?.cancel()
        timer?.cancel()
        capture?.endAudio()
        timer = after(Self.closingTime) { $0.deliver() }
    }

    /// Stops without a result.
    func cancel() {
        stop(as: .idle)
    }

    /// Whether speech is recognised on the device itself, so no audio leaves it, or nil
    /// when it is not recognised at all. The system may need more than a second to
    /// answer, so this must not be asked on the main thread.
    nonisolated static func worksOnDevice(for language: String) async -> Bool? {
        let locale = Locale(identifier: SpeechService.bcp47(for: language))
        return await Task.detached { SFSpeechRecognizer(locale: locale)?.supportsOnDeviceRecognition }.value
    }

    static func isSupported(for language: String) -> Bool {
        recognizer(for: language) != nil
    }

    // MARK: - Private

    /// Kept, because views ask for them each time they are drawn.
    private static var recognizers: [String: SFSpeechRecognizer?] = [:]

    private static func recognizer(for language: String) -> SFSpeechRecognizer? {
        if let known = recognizers[language] { return known }
        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: SpeechService.bcp47(for: language)))
        recognizers[language] = .some(recognizer)
        return recognizer
    }

    private func handle(_ event: SpeechCapture.Event) {
        guard state == .listening else { return }
        switch event {
        case .heard(let readings, let isFinal):
            self.readings = readings
            heard = readings.first ?? ""
            if isFinal {
                deliver()
            } else if !isExpected(readings) {
                settling?.cancel()
                settling = nil
            } else if settling == nil {
                settling = after(Self.settlingTime) { $0.finish() }
            }
        case .ended:
            deliver()
        case .failed:
            if readings.isEmpty { stop(as: .unavailable) } else { deliver() }
        }
    }

    private func deliver() {
        let result = readings
        let report = onResult
        stop(as: .idle)
        report(result)
    }

    private func stop(as newState: State) {
        starting?.cancel()
        timer?.cancel()
        settling?.cancel()
        starting = nil
        timer = nil
        settling = nil
        capture?.cancel()
        capture = nil
        if isActive { AudioSession.release() }
        onResult = { _ in }
        state = newState
    }

    private func after(
        _ delay: TimeInterval,
        _ action: @escaping @MainActor (SpeechRecognitionService) -> Void
    ) -> Task<Void, Never> {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            action(self)
        }
    }

    #if DEBUG
    /// Interface tests cannot speak, so they say in advance what will be "heard".
    private func pretendToHear(_ text: String) {
        state = .listening
        timer = after(2.5) {
            $0.readings = text.isEmpty ? [] : [text]
            $0.heard = text
            $0.deliver()
        }
    }
    #endif
}

// MARK: - Permission

private extension SpeechRecognitionService.Permission {
    /// Asks for what has not been decided yet. Returns the first one that is refused.
    static func requestAll() async -> Self? {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return .speechRecognition }
        let microphone = await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { continuation.resume(returning: $0) }
        }
        return microphone ? nil : .microphone
    }
}

// MARK: - Microphone

/// Owns the microphone and one recognition request. The system calls back on its own
/// threads, so this is kept apart from the main actor. Needs an audio session that is
/// ready for recording.
private final class SpeechCapture {
    enum Event: Sendable {
        case heard([String], isFinal: Bool)
        /// Nothing more to come, e.g. because no one spoke.
        case ended
        case failed
    }

    private struct NoMicrophone: Error {}

    private let engine = AVAudioEngine()
    private let request = SFSpeechAudioBufferRecognitionRequest()
    private var task: SFSpeechRecognitionTask?

    init(
        recognizer: SFSpeechRecognizer,
        isOnDevice: Bool,
        expected: [String],
        onEvent: @escaping @Sendable (Event) -> Void
    ) throws {
        request.shouldReportPartialResults = true
        request.contextualStrings = expected
        request.taskHint = (expected.first ?? "").contains(" ") ? .dictation : .search
        request.addsPunctuation = false
        // What a patient says is private: keep it on the device wherever possible.
        request.requiresOnDeviceRecognition = isOnDevice

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // Tapping an input without channels would crash.
        guard format.sampleRate > 0, format.channelCount > 0 else { throw NoMicrophone() }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [request] buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }

        task = recognizer.recognitionTask(with: request) { result, error in
            if let result {
                onEvent(.heard(result.transcriptions.map(\.formattedString), isFinal: result.isFinal))
            } else if let error {
                onEvent(Self.meansNoSpeech(error as NSError) ? .ended : .failed)
            }
        }
    }

    func endAudio() {
        guard engine.isRunning else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request.endAudio()
    }

    func cancel() {
        endAudio()
        task?.cancel()
        task = nil
    }

    /// Silence and a cancelled request are reported as errors too.
    private static func meansNoSpeech(_ error: NSError) -> Bool {
        error.domain == "kAFAssistantErrorDomain" && [203, 216, 1110].contains(error.code)
            || error.domain == "kLSRErrorDomain" && error.code == 301
    }
}
