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
        guard !recorder.isEncoding,
              let url = recorder.recordingURL
        else { return }
        recorder.stopPlayback()
        let isOgg = url.pathExtension.lowercased() == "ogg"
        let durationMs = Int64((recorder.lastRecordedDuration * 1000).rounded())
        let waveform = recorder.waveformData()
        let placeholder = makeVoicePlaceholder(
            isOgg: isOgg, durationMs: durationMs, waveform: waveform
        )
        guard let pendingID = store.beginAttachmentUpload(placeholder) else { return }
        let input = makeVoiceInput(
            url: url, isOgg: isOgg, durationMs: durationMs, waveform: waveform
        )
        guard let cleanupURLs = recorder.takeRecordingForUpload() else {
            store.removePendingAttachment(id: pendingID)
            return
        }
        startVoiceUpload(
            input: input,
            placeholderID: placeholder.id,
            pendingID: pendingID,
            cleanupURLs: cleanupURLs
        )
    }

    private func startVoiceUpload(
        input: MediaUploadInput,
        placeholderID: String,
        pendingID: Int,
        cleanupURLs: [URL]
    ) {
        Task { @MainActor in
            await uploadVoice(
                input: input,
                placeholderID: placeholderID,
                pendingID: pendingID,
                cleanupURLs: cleanupURLs
            )
        }
    }

    private func uploadVoice(
        input: MediaUploadInput,
        placeholderID: String,
        pendingID: Int,
        cleanupURLs: [URL]
    ) async {
        let attachment = await bloomManager.uploadMedia(input, progressID: placeholderID)
        if let attachment {
            await store.completeAttachmentUpload(pendingID: pendingID, attachment: attachment)
        } else {
            store.removePendingAttachment(id: pendingID)
        }
        await recorder.removeFiles(cleanupURLs)
    }

    private func makeVoiceInput(
        url: URL,
        isOgg: Bool,
        durationMs: Int64,
        waveform: Data
    ) -> MediaUploadInput {
        MediaUploadInput(
            path: url.path,
            name: isOgg ? "voice.ogg" : "voice.caf",
            mimeType: isOgg ? "audio/ogg;codecs=opus" : "audio/x-caf",
            kind: "voice",
            durationMs: durationMs,
            waveform: waveform
        )
    }

    private func makeVoicePlaceholder(
        isOgg: Bool,
        durationMs: Int64,
        waveform: Data
    ) -> MediaAttachment {
        MediaAttachment(
            id: "local-\(UUID().uuidString)",
            kind: "voice",
            name: isOgg ? "voice.ogg" : "voice.caf",
            mimeType: isOgg ? "audio/ogg;codecs=opus" : "audio/x-caf",
            size: 0,
            durationMs: durationMs,
            waveform: waveform,
            fileUrl: "",
            encryptedSize: 0,
            chunkSize: 0
        )
    }

    func updateRecordingStatus(_ recording: Bool) {
        let chatID = store.chatID
        Task { @MainActor in
            if recording {
                await bloomManager.startRecording(chatID: chatID)
            } else {
                await bloomManager.stopRecording(chatID: chatID)
            }
        }
    }
}
