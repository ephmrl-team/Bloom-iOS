//
//  AudioCapture.swift
//  Bloom
//

import AVFoundation
import BloomCore
import OSLog

enum AudioCaptureError: LocalizedError {
    case failedToStart

    var errorDescription: String? {
        "The recorder did not start."
    }
}

/// Owns the audio session, the `AVAudioRecorder` and metering, so none of it runs
/// on the main actor. Levels are published at 20 Hz through `AsyncStream`.
actor AudioCapture {
    private static let sampleInterval = Duration.milliseconds(50)
    private static let minDecibels: Float = -60
    private static let attack: CGFloat = 0.85
    private static let release: CGFloat = 0.3

    private var recorder: AVAudioRecorder?
    private var meteringTask: Task<Void, Never>?
    private var levels: AsyncStream<CGFloat>.Continuation?
    private var fileURL: URL?
    private var lastLevel: CGFloat = 0

    deinit {
        meteringTask?.cancel()
        recorder?.stop()
        if let fileURL {
            try? FileManager.default.removeItem(at: fileURL)
        }
    }

    func start() throws -> AsyncStream<CGFloat> {
        discardPrevious()

        let session = AVAudioSession.sharedInstance()
        let fileManager = FileManager.default
        let url = fileManager.temporaryDirectory.appendingPathComponent("voice-recording-source.caf")

        do {
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetoothHFP]
            )
            try session.setActive(true)
            try prepareFile(at: url, in: fileManager)

            let recorder = try AVAudioRecorder(url: url, settings: Self.settings)
            recorder.isMeteringEnabled = true
            recorder.prepareToRecord()
            guard recorder.record() else { throw AudioCaptureError.failedToStart }

            return begin(recorder: recorder, url: url)
        } catch {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            throw error
        }
    }

    private func begin(recorder: AVAudioRecorder, url: URL) -> AsyncStream<CGFloat> {
        self.recorder = recorder
        self.fileURL = url
        lastLevel = 0

        let (stream, continuation) = AsyncStream.makeStream(of: CGFloat.self)
        levels = continuation
        startMetering()
        return stream
    }

    func stop() -> URL? {
        meteringTask?.cancel()
        meteringTask = nil

        levels?.finish()
        levels = nil

        recorder?.stop()
        recorder = nil

        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            Logger.bloom.error("audio session deactivate failed: \(error, privacy: .public)")
        }
        return fileURL
    }

    func discard() {
        _ = stop()
        if let fileURL {
            try? FileManager.default.removeItem(at: fileURL)
        }
        fileURL = nil
    }

    private func discardPrevious() {
        if recorder != nil {
            _ = stop()
        }
    }

    /// Fresh protected file for the recording; the previous one is never reused.
    private func prepareFile(at url: URL, in fileManager: FileManager) throws {
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
        _ = fileManager.createFile(atPath: url.path, contents: nil)
        try fileManager.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: url.path
        )
    }

    private func startMetering() {
        meteringTask?.cancel()
        meteringTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.sampleInterval)
                await self?.publishLevel()
            }
        }
    }

    private func publishLevel() {
        guard let recorder, recorder.isRecording else { return }
        recorder.updateMeters()

        let average = recorder.averagePower(forChannel: 0)
        let peak = recorder.peakPower(forChannel: 0)
        let power = average * 0.6 + peak * 0.4
        let normalized = min(max((power - Self.minDecibels) / -Self.minDecibels, 0), 1)
        let target = pow(CGFloat(normalized), 1.2)
        let factor = target > lastLevel ? Self.attack : Self.release
        lastLevel += (target - lastLevel) * factor
        levels?.yield(lastLevel)
    }

    private static var settings: [String: Any] {
        [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 48000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
    }
}
