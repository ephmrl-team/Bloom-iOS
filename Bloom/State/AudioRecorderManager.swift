//
//  AudioRecorderManager.swift
//  Bloom
//
//  Created by Аскольд on 16.08.2026.
//

import AVFoundation
import BloomCore
import OSLog
import SwiftUI

struct AudioSample: Identifiable, Equatable {
    let id = UUID()
    let value: CGFloat
}

@Observable
@MainActor
final class AudioRecorderManager {
    private(set) var samples: [AudioSample] = []
    private(set) var recordedSamples: [AudioSample] = []
    private(set) var isRecording = false
    private(set) var permissionDenied = false
    private(set) var recordingStartDate: Date?
    private(set) var sourceDuration: TimeInterval = 0
    var lastRecordedDuration: TimeInterval = 0
    var recordingURL: URL?
    var sourceURL: URL?
    var trimStart: Double = 0
    var trimEnd: Double = 1
    var committedTrimStart: Double = 0
    var committedTrimEnd: Double = 1
    var isEncoding = false
    var isPlaying = false
    var playbackProgress: Double = 0

    @ObservationIgnored let encoder = VoiceOpusEncoder()
    @ObservationIgnored private let capture = AudioCapture()
    @ObservationIgnored private var levelTask: Task<Void, Never>?
    @ObservationIgnored var trimTask: Task<Void, Never>?
    @ObservationIgnored var playbackTask: Task<Void, Never>?
    @ObservationIgnored var playbackEngine: AVAudioEngine?
    @ObservationIgnored var playbackNode: AVAudioPlayerNode?
    @ObservationIgnored var playbackFile: AVAudioFile?
    @ObservationIgnored var playbackFileURL: URL?
    @ObservationIgnored var playbackFrame: AVAudioFramePosition?
    @ObservationIgnored var playbackScheduleStart: AVAudioFramePosition = 0
    @ObservationIgnored var playbackToken = 0

    private let maxMemorySamples = 55

    func startRecording() async -> Bool {
        guard !isRecording else { return true }

        guard await Self.requestPermission() else {
            permissionDenied = true
            return false
        }
        permissionDenied = false
        await prepareForRecording()

        do {
            let levels = try await capture.start()
            beginRecording(levels: levels)
            return true
        } catch {
            Logger.bloom.error("recording failed to start: \(error, privacy: .public)")
            return false
        }
    }

    private func prepareForRecording() async {
        stopPlayback()
        trimTask?.cancel()
        trimTask = nil
        let old = [sourceURL, recordingURL].compactMap { $0 }
        sourceURL = nil
        recordingURL = nil
        trimStart = 0
        trimEnd = 1
        committedTrimStart = 0
        committedTrimEnd = 1
        isEncoding = false
        playbackProgress = 0
        await encoder.remove(old)
    }

    private func beginRecording(levels: AsyncStream<CGFloat>) {
        samples.removeAll()
        recordedSamples.removeAll()
        lastRecordedDuration = 0
        sourceDuration = 0
        playbackProgress = 0
        recordingStartDate = .now
        isRecording = true

        levelTask = Task { @MainActor [weak self] in
            for await level in levels {
                self?.appendSample(level)
            }
        }
    }

    func stopRecording() async -> TimeInterval {
        guard isRecording else { return lastRecordedDuration }

        isRecording = false
        let elapsed = recordingStartDate.map { Date.now.timeIntervalSince($0) } ?? 0
        recordingStartDate = nil
        levelTask?.cancel()
        levelTask = nil

        let source = await capture.stop()
        sourceURL = source
        trimStart = 0
        trimEnd = 1
        committedTrimStart = 0
        committedTrimEnd = 1
        guard let source else {
            lastRecordedDuration = elapsed
            return elapsed
        }
        return await finishRecording(source: source, elapsed: elapsed)
    }

    private func finishRecording(source: URL, elapsed: TimeInterval) async -> TimeInterval {
        do {
            let result = try await encoder.encode(sourceURL: source, startFraction: 0, endFraction: 1)
            recordingURL = result.url
            sourceDuration = result.duration
            lastRecordedDuration = result.duration
            return result.duration
        } catch {
            Logger.bloom.error("voice encode failed: \(error, privacy: .public)")
            recordingURL = source
            sourceDuration = elapsed
            lastRecordedDuration = elapsed
            return elapsed
        }
    }

    /// Hands the finished recording to an upload task without deleting its files.
    /// The uploader owns cleanup so a new recording can start immediately.
    func takeRecordingForUpload() -> [URL]? {
        guard let url = recordingURL else { return nil }
        let urls = [sourceURL, url].compactMap { $0 }
        isRecording = false
        recordingStartDate = nil
        resetPendingState()
        sourceURL = nil
        recordingURL = nil
        levelTask?.cancel()
        levelTask = nil
        trimTask?.cancel()
        trimTask = nil
        stopPlayback()
        samples.removeAll()
        recordedSamples.removeAll()
        return urls
    }

    func removeFiles(_ urls: [URL]) async {
        await encoder.remove(urls)
    }

    func discardRecording() {
        isRecording = false
        recordingStartDate = nil
        resetPendingState()
        let old = [sourceURL, recordingURL].compactMap { $0 }
        sourceURL = nil
        recordingURL = nil
        levelTask?.cancel()
        levelTask = nil
        trimTask?.cancel()
        trimTask = nil
        stopPlayback()
        samples.removeAll()
        recordedSamples.removeAll()
        Task {
            await encoder.remove(old)
            await capture.discard()
        }
    }

    private func resetPendingState() {
        sourceDuration = 0
        lastRecordedDuration = 0
        playbackProgress = 0
        trimStart = 0
        trimEnd = 1
        committedTrimStart = 0
        committedTrimEnd = 1
        isEncoding = false
    }

    private func appendSample(_ level: CGFloat) {
        samples.append(AudioSample(value: level))
        if samples.count > maxMemorySamples {
            samples.removeFirst(samples.count - maxMemorySamples)
        }
        recordedSamples.append(AudioSample(value: level))
    }

    private static func requestPermission() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return true
        case .denied:
            return false
        case .undetermined:
            return await AVAudioApplication.requestRecordPermission()
        @unknown default:
            return false
        }
    }
}
