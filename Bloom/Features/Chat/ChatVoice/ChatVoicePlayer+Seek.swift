//
//  ChatVoicePlayer+Seek.swift
//  Bloom
//

import AVFoundation
import BloomCore
import OSLog

extension ChatVoicePlayer {
    func seek(to progress: Double) {
        guard let file, file.length > 0 else { return }
        let frame = Self.frame(for: progress, length: file.length)
        self.progress = Double(frame) / Double(file.length)
        resumeFrame = frame
        guard isPlaying else {
            notify()
            return
        }
        task?.cancel()
        task = nil
        token += 1
        node?.stop()
        engine?.stop()
        isPlaying = false
        startPlayback()
    }

    func seek(
        attachment: MediaAttachment,
        progress: Double,
        resolveURL: @escaping @MainActor (MediaAttachment) async -> URL?
    ) {
        if currentID == attachment.id, file != nil {
            seek(to: progress)
            return
        }
        stopInternal()
        currentID = attachment.id
        let clamped = min(max(progress, 0), 1)
        pendingProgress = clamped
        self.progress = clamped
        load(attachment, resolveURL: resolveURL)
    }

    func setSpeed(_ rate: Float) {
        guard Self.speeds.contains(rate) else { return }
        playbackRate = rate
        timePitch?.rate = rate
    }

    func setSpeedIndex(_ index: Int) {
        let clamped = min(max(index, 0), Self.speeds.count - 1)
        setSpeed(Self.speeds[clamped])
    }

    func stepSpeed(_ delta: Int) {
        let index = Self.speeds.firstIndex(of: playbackRate) ?? 0
        setSpeedIndex(index + delta)
    }

    func applyPendingProgress() {
        guard let pending = pendingProgress, let file, file.length > 0 else {
            pendingProgress = nil
            return
        }
        pendingProgress = nil
        let frame = Self.frame(for: pending, length: file.length)
        resumeFrame = frame
        progress = Double(frame) / Double(file.length)
    }

    private static func frame(for progress: Double, length: AVAudioFramePosition) -> AVAudioFramePosition {
        let clamped = min(max(progress, 0), 1)
        let last = max(length - 1, 0)
        return min(last, max(0, AVAudioFramePosition(Double(length) * clamped)))
    }

    func prepare(url: URL) -> Bool {
        do {
            let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
            let engine = AVAudioEngine()
            let node = AVAudioPlayerNode()
            let pitch = AVAudioUnitTimePitch()
            pitch.rate = playbackRate
            engine.attach(node)
            engine.attach(pitch)
            engine.connect(node, to: pitch, format: file.processingFormat)
            engine.connect(pitch, to: engine.mainMixerNode, format: file.processingFormat)
            engine.prepare()
            self.file = file
            self.engine = engine
            self.node = node
            self.timePitch = pitch
            resumeFrame = nil
            return true
        } catch {
            Logger.bloom.error("voice bubble load failed: \(error, privacy: .public)")
            return false
        }
    }
}
