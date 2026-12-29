//
//  ChatFooterView+Recording.swift
//  Bloom
//

import BloomCore
import Foundation
import SwiftUI

extension ChatFooterView {
    func stopRecording(_ duration: TimeInterval) {
        isRecordingLocked = false
        if duration < 1 || recorder.recordingURL == nil {
            recorder.discardRecording()
        }
        withAnimation(.smooth(duration: 0.235)) {
            inputBarHeight = Theme.composer.controlSize
        }
    }

    func deleteRecording() {
        recorder.discardRecording()
    }

    func sendRecording() {
        guard !isSendingRecording,
              !recorder.isEncoding,
              let url = recorder.recordingURL
        else { return }
        isSendingRecording = true
        recorder.stopPlayback()
        let isOgg = url.pathExtension.lowercased() == "ogg"
        let input = MediaUploadInput(
            path: url.path,
            name: isOgg ? "voice.ogg" : "voice.caf",
            mimeType: isOgg ? "audio/ogg;codecs=opus" : "audio/x-caf",
            kind: "voice",
            durationMs: Int64((recorder.lastRecordedDuration * 1000).rounded()),
            waveform: recorder.waveformData()
        )
        Task { @MainActor in
            let attachment = await bloomManager.uploadMedia(input)
            guard let attachment else {
                isSendingRecording = false
                return
            }
            store.send(attachments: [attachment])
            recorder.discardRecording()
            isSendingRecording = false
        }
    }
}
