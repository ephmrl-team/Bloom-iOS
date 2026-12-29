//
//  ChatVoicePolishTests.swift
//  Bloom
//

@testable import Bloom
import BloomCore
import CoreGraphics
import Foundation
import Testing

@MainActor
struct ChatVoicePolishTests {
    @Test func composerReplyToVoiceShowsVoiceLabel() {
        let voiceItem = MessageItem(
            id: 1,
            content: "",
            date: "",
            me: false,
            attachments: [Self.voice(id: "voice-1")]
        )
        let photoItem = MessageItem(id: 2, content: "", date: "", me: false)

        #expect(ChatComposerPreviews.replyPreviewText(for: voiceItem) == String(localized: "Voice message"))
        #expect(ChatComposerPreviews.replyPreviewText(for: photoItem) == String(localized: "Photo"))
    }

    @Test func externalReplyLeavesTheInputCapsule() {
        let target = MessageItem(id: 1, content: "hello", date: "", me: false)
        let inline = ChatComposerPreviews.State(replyTarget: target, linkState: nil, text: "")
        let separate = ChatComposerPreviews.State(
            replyTarget: target,
            linkState: nil,
            text: "",
            externalReply: true
        )

        #expect(inline.inlineReply != nil)
        #expect(!inline.hasSeparate)
        #expect(separate.separateReply != nil)
        #expect(separate.inlineReply == nil)
        #expect(separate.hasSeparate)
    }

    @Test func nextVoicePicksTheNewerVoiceMessage() {
        let controller = ChatMessageCollectionController()
        let oldVoice = MessageItem(
            id: 1,
            content: "",
            date: "",
            me: false,
            attachments: [Self.voice(id: "v1")]
        )
        let text = MessageItem(id: 2, content: "hi", date: "", me: false)
        let newerVoice = MessageItem(
            id: 3,
            content: "",
            date: "",
            me: false,
            attachments: [Self.voice(id: "v2")]
        )
        controller.rows = [
            .message(item: oldVoice, isGroupStart: true, isGroupEnd: true),
            .message(item: text, isGroupStart: true, isGroupEnd: true),
            .message(item: newerVoice, isGroupStart: true, isGroupEnd: true),
        ].reversed()

        #expect(controller.nextVoiceAttachment(after: "v1")?.id == "v2")
        #expect(controller.nextVoiceAttachment(after: "v2") == nil)
    }

    @Test func cachedVoiceURLFindsTheLocalFileSynchronously() throws {
        let id = "test-\(UUID().uuidString)"
        let attachment = Self.voice(id: id)
        let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VoiceMessages", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("\(id).ogg")
        defer { try? FileManager.default.removeItem(at: file) }

        #expect(ChatVoiceCache.cachedURL(for: attachment) == nil)
        try Data([0]).write(to: file)
        #expect(ChatVoiceCache.cachedURL(for: attachment)?.path == file.path)
    }

    @Test func miniPlayerCapsuleIsInsetBy16() {
        let bounds = CGRect(x: 0, y: 0, width: 393, height: ChatVoiceMiniPlayerView.height)
        let metrics = ChatVoiceMiniPlayerMetrics(bounds: bounds)

        #expect(metrics.capsuleFrame.minX == Theme.spacing.lg)
        #expect(metrics.capsuleFrame.width == bounds.width - Theme.spacing.lg * 2)
        #expect(metrics.waveformFrame.width > 0)
    }

    private static func voice(id: String) -> MediaAttachment {
        MediaAttachment(
            id: id,
            kind: "voice",
            name: "voice.ogg",
            mimeType: "audio/ogg;codecs=opus",
            size: 1024,
            durationMs: 1000,
            waveform: Data([128, 200]),
            fileUrl: "",
            encryptedSize: 1024,
            chunkSize: 1024
        )
    }
}
