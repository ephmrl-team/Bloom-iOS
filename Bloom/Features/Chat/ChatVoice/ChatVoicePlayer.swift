//
//  ChatVoicePlayer.swift
//  Bloom
//

import AVFoundation
import BloomCore
import OSLog

/// Plays one received voice message at a time; Ogg Opus is decoded through AVAudioFile.
@MainActor
final class ChatVoicePlayer {
    var currentID: String?
    var isPlaying = false
    private(set) var isLoading = false
    var progress: Double = 0
    var playbackRate: Float = 1
    var onUpdate: ((String?, Double, Bool, Bool) -> Void)?
    var onFinish: ((String) -> Void)?
    static let speeds: [Float] = [1, 1.5, 2]
    var engine: AVAudioEngine?
    var node: AVAudioPlayerNode?
    var timePitch: AVAudioUnitTimePitch?
    var file: AVAudioFile?
    var task: Task<Void, Never>?
    var loadTask: Task<Void, Never>?
    var token = 0
    var scheduleStart: AVAudioFramePosition = 0
    var resumeFrame: AVAudioFramePosition?
    var pendingProgress: Double?
    func toggle(
        attachment: MediaAttachment,
        resolveURL: @escaping @MainActor (MediaAttachment) async -> URL?
    ) {
        if currentID == attachment.id {
            if isLoading {
                return
            }
            if isPlaying {
                pause()
            } else if file != nil {
                startPlayback()
            } else {
                load(attachment, resolveURL: resolveURL)
            }
            return
        }
        stopInternal()
        currentID = attachment.id
        load(attachment, resolveURL: resolveURL)
    }

    func stop() {
        stopInternal()
        currentID = nil
        notify()
    }

    func cycleSpeed() {
        let index = Self.speeds.firstIndex(of: playbackRate) ?? 0
        setSpeedIndex((index + 1) % Self.speeds.count)
    }

    func load(
        _ attachment: MediaAttachment,
        resolveURL: @escaping @MainActor (MediaAttachment) async -> URL?
    ) {
        if let cached = ChatVoiceCache.cachedURL(for: attachment) {
            if prepare(url: cached) {
                applyPendingProgress()
                startPlayback()
            } else {
                currentID = nil
                notify()
            }
            return
        }
        isLoading = true
        progress = 0
        notify()
        let id = attachment.id
        let currentToken = token
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            let url = await resolveURL(attachment)
            guard !Task.isCancelled, let self, self.token == currentToken, self.currentID == id else { return }
            await self.finishLoad(url: url)
        }
    }

    private func finishLoad(url: URL?) async {
        isLoading = false
        guard let url, prepare(url: url) else {
            currentID = nil
            notify()
            return
        }
        applyPendingProgress()
        startPlayback()
    }

    func startPlayback() {
        guard let file, let engine, let node else { return }
        do {
            timePitch?.rate = playbackRate
            try activateSession()
            let start = resumeFrame ?? 0
            let count = AVAudioFrameCount(max(0, file.length - start))
            guard count > 0 else { return }
            if !engine.isRunning {
                try engine.start()
            }
            schedule(file: file, node: node, start: start, count: count)
            node.play()
            isPlaying = true
            notify()
            startProgress()
        } catch {
            Logger.bloom.error("voice bubble playback failed: \(error, privacy: .public)")
        }
    }

    private func activateSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
    }

    private func schedule(
        file: AVAudioFile,
        node: AVAudioPlayerNode,
        start: AVAudioFramePosition,
        count: AVAudioFrameCount
    ) {
        token += 1
        let currentToken = token
        scheduleStart = start
        node.scheduleSegment(
            file,
            startingFrame: start,
            frameCount: count,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor in
                self?.finish(token: currentToken)
            }
        }
    }

    private func pause() {
        updateFrame()
        task?.cancel()
        task = nil
        token += 1
        node?.stop()
        engine?.stop()
        isPlaying = false
        notify()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func finish(token: Int) {
        guard token == self.token else { return }
        let finishedID = currentID
        task?.cancel()
        task = nil
        node?.stop()
        engine?.stop()
        isPlaying = false
        progress = 0
        resumeFrame = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        if let finishedID {
            onFinish?(finishedID)
        }
        guard currentID == finishedID else { return }
        currentID = nil
        notify()
    }

    private func startProgress() {
        task?.cancel()
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard let self else { return }
                self.updateFrame()
                self.notify()
            }
        }
    }

    private func updateFrame() {
        guard let node, let nodeTime = node.lastRenderTime,
              let playerTime = node.playerTime(forNodeTime: nodeTime)
        else { return }
        let frame = scheduleStart + Int64(playerTime.sampleTime)
        resumeFrame = frame
        let total = max(file?.length ?? 0, 1)
        progress = min(max(Double(frame) / Double(total), 0), 1)
    }

    func stopInternal() {
        task?.cancel()
        task = nil
        loadTask?.cancel()
        loadTask = nil
        token += 1
        node?.stop()
        engine?.stop()
        engine = nil
        node = nil
        timePitch = nil
        file = nil
        resumeFrame = nil
        isPlaying = false
        isLoading = false
        progress = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func notify() {
        onUpdate?(currentID, progress, isPlaying, isLoading)
    }
}
