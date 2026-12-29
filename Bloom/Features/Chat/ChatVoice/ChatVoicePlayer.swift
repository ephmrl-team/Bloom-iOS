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
    private(set) var currentID: String?
    private(set) var isPlaying = false
    private(set) var isLoading = false
    private(set) var progress: Double = 0
    private(set) var playbackRate: Float = 1
    var onUpdate: ((String?, Double, Bool, Bool) -> Void)?
    var onFinish: ((String) -> Void)?
    private static let speeds: [Float] = [1, 1.5, 2]
    private var engine: AVAudioEngine?
    private var node: AVAudioPlayerNode?
    private var timePitch: AVAudioUnitTimePitch?
    private var file: AVAudioFile?
    private var task: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private var token = 0
    private var scheduleStart: AVAudioFramePosition = 0
    private var resumeFrame: AVAudioFramePosition?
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
        playbackRate = Self.speeds[(index + 1) % Self.speeds.count]
        timePitch?.rate = playbackRate
    }

    private func load(
        _ attachment: MediaAttachment,
        resolveURL: @escaping @MainActor (MediaAttachment) async -> URL?
    ) {
        if let cached = ChatVoiceCache.cachedURL(for: attachment) {
            if prepare(url: cached) {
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
        startPlayback()
    }

    private func startPlayback() {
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

    private func stopInternal() {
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

    private func notify() {
        onUpdate?(currentID, progress, isPlaying, isLoading)
    }
}

extension ChatVoicePlayer {
    private func prepare(url: URL) -> Bool {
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
