//
//  VoiceOpusEncoder.swift
//  Bloom
//

import AVFoundation
import BloomCore
import Foundation
import OSLog

enum VoiceOpusEncoderError: Error {
    case emptyRange
    case bufferUnavailable
}

/// Encodes a PCM recording range into a single Ogg Opus file (48 kHz, mono, 32 kbps).
actor VoiceOpusEncoder {
    static let sampleRate: Double = 48000

    private static let opusSettings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatOpus),
        AVSampleRateKey: 48000.0,
        AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 32000,
    ]

    func encode(
        sourceURL: URL,
        startFraction: Double,
        endFraction: Double
    ) throws -> (url: URL, duration: TimeInterval) {
        let output = try writeOpus(
            sourceURL: sourceURL,
            startFraction: startFraction,
            endFraction: endFraction
        )
        let oggURL = output.caf.deletingPathExtension().appendingPathExtension("ogg")
        do {
            try OggOpusMuxer.mux(cafURL: output.caf, oggURL: oggURL)
            try? FileManager.default.removeItem(at: output.caf)
            return (oggURL, output.duration)
        } catch {
            Logger.bloom.error("ogg mux failed: \(error, privacy: .public)")
            return (output.caf, output.duration)
        }
    }

    private func writeOpus(
        sourceURL: URL,
        startFraction: Double,
        endFraction: Double
    ) throws -> (caf: URL, duration: TimeInterval) {
        let source = try AVAudioFile(
            forReading: sourceURL,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        let total = source.length
        let start = max(0, min(total, Int64(Double(total) * startFraction)))
        let end = max(start + 1, min(total, Int64(Double(total) * endFraction)))
        guard end > start else { throw VoiceOpusEncoderError.emptyRange }

        let temporary = FileManager.default.temporaryDirectory
        let cafURL = temporary.appendingPathComponent("voice-\(UUID().uuidString).caf")
        let opusFile = try AVAudioFile(
            forWriting: cafURL,
            settings: Self.opusSettings,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        try write(source: source, to: opusFile, start: start, end: end)
        return (cafURL, Double(end - start) / Self.sampleRate)
    }

    func remove(_ urls: [URL]) {
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func write(
        source: AVAudioFile,
        to opusFile: AVAudioFile,
        start: Int64,
        end: Int64
    ) throws {
        source.framePosition = start
        var remaining = end - start
        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: opusFile.processingFormat,
            frameCapacity: 8192
        ) else {
            throw VoiceOpusEncoderError.bufferUnavailable
        }
        while remaining > 0 {
            let frames = AVAudioFrameCount(min(Int64(buffer.frameCapacity), remaining))
            try source.read(into: buffer, frameCount: frames)
            guard buffer.frameLength > 0 else { break }
            try opusFile.write(from: buffer)
            remaining -= Int64(buffer.frameLength)
        }
    }
}
