//
//  ToneSynthesizer.swift
//  AphasiaTherapy
//
//  Makes the short sounds that accompany a result, so no audio files are needed
//

import Foundation

enum ToneSynthesizer {
    struct Note {
        let frequency: Double // in hertz
        let duration: Double // in seconds
    }

    /// Two rising notes.
    static let success = [Note(frequency: 659.25, duration: 0.12), Note(frequency: 880, duration: 0.2)]
    /// One soft, low note. Not a buzzer: a mistake is not an alarm.
    static let tryAgain = [Note(frequency: 392, duration: 0.18)]

    /// Renders the notes as a mono 16-bit WAV file.
    static func wav(_ notes: [Note], sampleRate: Int = 22_050, volume: Double = 0.35) -> Data {
        var samples: [Int16] = []
        for note in notes {
            let count = Int(note.duration * Double(sampleRate))
            // Fade in and out over 10 ms, or the sound starts and ends with a click.
            let fade = min(Double(sampleRate) * 0.01, Double(count) / 2)
            for index in 0..<count {
                let position = Double(index)
                let envelope = min(1, position / fade, Double(count - 1 - index) / fade)
                let wave = sin(2 * .pi * note.frequency * position / Double(sampleRate))
                samples.append(Int16(wave * envelope * volume * Double(Int16.max)))
            }
        }

        let dataSize = samples.count * 2
        var data = Data()
        data.append(contentsOf: Array("RIFF".utf8))
        data.appendInteger(UInt32(36 + dataSize))
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        data.appendInteger(UInt32(16)) // size of the format block
        data.appendInteger(UInt16(1)) // PCM
        data.appendInteger(UInt16(1)) // mono
        data.appendInteger(UInt32(sampleRate))
        data.appendInteger(UInt32(sampleRate * 2)) // bytes per second
        data.appendInteger(UInt16(2)) // bytes per sample
        data.appendInteger(UInt16(16)) // bits per sample
        data.append(contentsOf: Array("data".utf8))
        data.appendInteger(UInt32(dataSize))
        samples.forEach { data.appendInteger($0) }
        return data
    }
}

private extension Data {
    mutating func appendInteger<T: FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
