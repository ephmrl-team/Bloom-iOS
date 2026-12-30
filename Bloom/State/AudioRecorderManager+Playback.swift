//
//  AudioRecorderManager+Playback.swift
//  Bloom
//

import AVFoundation
import BloomCore
import OSLog

extension AudioRecorderManager {
    func togglePlayback() {
        if isPlaying {
            pausePlayback()
        } else {
            startPlayback()
        }
    }

    func stopPlayback() {
        let hadPlayback = playbackEngine != nil || playbackNode != nil || isPlaying
        playbackTask?.cancel()
        playbackTask = nil
        playbackToken += 1
        playbackNode?.stop()
        playbackNode = nil
        playbackEngine?.stop()
        playbackEngine = nil
        playbackFile = nil
        playbackFileURL = nil
        playbackFrame = nil
        isPlaying = false
        playbackProgress = 0
        if hadPlayback {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func startPlayback() {
        guard let url = recordingURL else { return }
        do {
            let file = try preparePlayback(for: url)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            try beginPlayback(file: file)
        } catch {
            Logger.bloom.error("voice playback failed: \(error, privacy: .public)")
        }
    }

    private func beginPlayback(file: AVAudioFile) throws {
        guard let engine = playbackEngine, let node = playbackNode else { return }
        let range = playbackRange(total: file.length)
        let count = AVAudioFrameCount(range.end - range.start)
        guard count > 0 else { return }
        if !engine.isRunning {
            try engine.start()
        }
        playbackToken += 1
        let token = playbackToken
        playbackScheduleStart = range.start
        node.scheduleSegment(
            file,
            startingFrame: range.start,
            frameCount: count,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor in
                self?.finishPlayback(token: token)
            }
        }
        node.play()
        isPlaying = true
        startPlaybackProgress()
    }

    private func playbackRange(total: Int64) -> (start: Int64, end: Int64) {
        let start = Int64(Double(total) * trimStart)
        let end = min(total, max(start + 1, Int64(Double(total) * trimEnd)))
        var startFrame = playbackFrame ?? start
        if startFrame < start || startFrame >= end {
            startFrame = start
        }
        return (startFrame, end)
    }

    private func preparePlayback(for url: URL) throws -> AVAudioFile {
        if playbackFileURL == url, let playbackFile {
            return playbackFile
        }
        stopPlayback()
        let file = try AVAudioFile(
            forReading: url,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        let engine = AVAudioEngine()
        let node = AVAudioPlayerNode()
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: file.processingFormat)
        engine.prepare()
        playbackFile = file
        playbackFileURL = url
        playbackEngine = engine
        playbackNode = node
        return file
    }

    private func pausePlayback() {
        updatePlaybackFrame()
        playbackTask?.cancel()
        playbackTask = nil
        playbackToken += 1
        playbackNode?.stop()
        playbackEngine?.stop()
        isPlaying = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func finishPlayback(token: Int) {
        guard token == playbackToken else { return }
        playbackTask?.cancel()
        playbackTask = nil
        playbackNode?.stop()
        playbackNode = nil
        playbackEngine?.stop()
        playbackEngine = nil
        playbackFile = nil
        playbackFileURL = nil
        playbackFrame = nil
        isPlaying = false
        playbackProgress = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startPlaybackProgress() {
        playbackTask?.cancel()
        playbackTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard let self else { return }
                self.updatePlaybackFrame()
            }
        }
    }

    private func updatePlaybackFrame() {
        guard let node = playbackNode,
              let nodeTime = node.lastRenderTime,
              let playerTime = node.playerTime(forNodeTime: nodeTime)
        else { return }
        let frame = playbackScheduleStart + Int64(playerTime.sampleTime)
        playbackFrame = frame
        let start = Int64(Double(playbackTotalFrames) * trimStart)
        let end = max(start + 1, Int64(Double(playbackTotalFrames) * trimEnd))
        let span = max(end - start, 1)
        playbackProgress = min(max(Double(frame - start) / Double(span), 0), 1)
    }

    private var playbackTotalFrames: Int64 {
        playbackFile?.length ?? 0
    }
}
