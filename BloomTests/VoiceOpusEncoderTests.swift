//
//  VoiceOpusEncoderTests.swift
//  Bloom
//

import AVFoundation
@testable import Bloom
import Foundation
import Testing

struct VoiceOpusEncoderTests {
    @MainActor
    @Test("Encodes a trimmed PCM range to Ogg Opus")
    func encodesTrimmedRangeToOggOpus() async throws {
        let sourceURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("voice-test-\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: sourceURL) }
        try writeSource(to: sourceURL)

        let encoder = VoiceOpusEncoder()
        let result = try await encoder.encode(sourceURL: sourceURL, startFraction: 0.25, endFraction: 0.75)
        defer { Task { await encoder.remove([result.url]) } }

        #expect(result.url.pathExtension == "ogg")
        #expect(abs(result.duration - 1.0) < 0.02)
        let header = try Data(contentsOf: result.url).prefix(4)
        #expect(header == Data("OggS".utf8))
        let file = try AVAudioFile(
            forReading: result.url,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        #expect(file.length > 45000)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1024))
        try file.read(into: buffer)
        #expect(buffer.frameLength > 0)
    }

    @MainActor
    private func writeSource(to url: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 48000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let format = try #require(
            AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48000, channels: 1, interleaved: false)
        )
        let file = try AVAudioFile(
            forWriting: url,
            settings: settings,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 96000))
        try fill(buffer)
        try file.write(from: buffer)
        file.close()
    }

    private func fill(_ buffer: AVAudioPCMBuffer) throws {
        buffer.frameLength = 96000
        let samples = try #require(buffer.floatChannelData?[0])
        for index in 0 ..< 96000 {
            samples[index] = 0.2 * sin(2 * .pi * 440 * Float(index) / 48000)
        }
    }
}
