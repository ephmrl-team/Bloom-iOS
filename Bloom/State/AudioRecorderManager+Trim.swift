//
//  AudioRecorderManager+Trim.swift
//  Bloom
//

import BloomCore
import Foundation
import OSLog

extension AudioRecorderManager {
    private static let minimumTrimDuration: TimeInterval = 0.2
    private static let waveformByteCount = 64

    func setTrimStart(_ value: Double) {
        let maxStart = max(0, trimEnd - minimumSpan)
        trimStart = min(max(value, 0), maxStart)
        resetPlaybackForTrim()
    }

    func setTrimEnd(_ value: Double) {
        let minEnd = min(1, trimStart + minimumSpan)
        trimEnd = min(max(value, minEnd), 1)
        resetPlaybackForTrim()
    }

    func commitTrim() {
        guard let source = sourceURL else { return }
        let start = trimStart
        let end = trimEnd
        guard abs(start - committedTrimStart) > 0.001
            || abs(end - committedTrimEnd) > 0.001
        else { return }
        lastRecordedDuration = sourceDuration * (end - start)
        resetPlaybackForTrim()
        scheduleTrimEncode(source: source, start: start, end: end)
    }

    func waveformData() -> Data {
        let samples = trimmedSamples()
        guard !samples.isEmpty else { return Data() }
        let count = Self.waveformByteCount
        var bytes: [UInt8] = []
        bytes.reserveCapacity(count)
        for index in 0 ..< count {
            let value = averagedValue(samples, index: index, count: count)
            bytes.append(UInt8(max(0, min(255, (value * 255).rounded()))))
        }
        return Data(bytes)
    }

    private func trimmedSamples() -> [AudioSample] {
        guard !recordedSamples.isEmpty else { return [] }
        let start = Int(Double(recordedSamples.count) * trimStart)
        let end = max(start + 1, Int(Double(recordedSamples.count) * trimEnd))
        let clampedEnd = min(end, recordedSamples.count)
        guard start < clampedEnd else { return [] }
        return Array(recordedSamples[start ..< clampedEnd])
    }

    private func averagedValue(_ samples: [AudioSample], index: Int, count: Int) -> CGFloat {
        guard samples.count >= count else {
            let position = (Double(index) + 0.5) * Double(samples.count) / Double(count)
            return samples[min(samples.count - 1, Int(position))].value
        }
        let start = index * samples.count / count
        let end = min(samples.count, max(start + 1, (index + 1) * samples.count / count))
        let sum = samples[start ..< end].reduce(CGFloat.zero) { $0 + $1.value }
        return sum / CGFloat(end - start)
    }

    private var minimumSpan: Double {
        min(1, Self.minimumTrimDuration / max(sourceDuration, 0.01))
    }

    private func scheduleTrimEncode(source: URL, start: Double, end: Double) {
        trimTask?.cancel()
        isEncoding = true
        trimTask = Task { [weak self] in
            await self?.encodeTrim(source: source, start: start, end: end)
        }
    }

    private func encodeTrim(source: URL, start: Double, end: Double) async {
        do {
            let result = try await encoder.encode(sourceURL: source, startFraction: start, endFraction: end)
            guard !Task.isCancelled,
                  sourceURL == source,
                  trimStart == start,
                  trimEnd == end
            else {
                await encoder.remove([result.url])
                return
            }
            await applyTrimResult(result, start: start, end: end)
        } catch {
            Logger.bloom.error("voice trim failed: \(error, privacy: .public)")
            isEncoding = false
            guard sourceURL == source, trimStart == start, trimEnd == end else { return }
            trimStart = committedTrimStart
            trimEnd = committedTrimEnd
            lastRecordedDuration = sourceDuration * (committedTrimEnd - committedTrimStart)
        }
    }

    private func applyTrimResult(
        _ result: (url: URL, duration: TimeInterval),
        start: Double,
        end: Double
    ) async {
        let old = recordingURL
        recordingURL = result.url
        committedTrimStart = start
        committedTrimEnd = end
        lastRecordedDuration = result.duration
        playbackProgress = 0
        isEncoding = false
        if let old, old != result.url, old != sourceURL {
            await encoder.remove([old])
        }
    }

    private func resetPlaybackForTrim() {
        stopPlayback()
        isPlaying = false
        playbackProgress = 0
    }
}
