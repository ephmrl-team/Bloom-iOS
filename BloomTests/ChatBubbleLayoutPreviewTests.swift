//
//  ChatBubbleLayoutPreviewTests.swift
//  Bloom
//

@testable import Bloom
import BloomCore
import Testing
import UIKit

struct ChatBubbleLayoutPreviewTests {
    @Test func previewImageFillsCardBelowMetadataAndPillSitsInset() throws {
        let metrics = previewMetrics()
        let card = try #require(metrics.preview)
        let image = try #require(card.imageFrame)
        let metadataBottom = card.siteFrame?.maxY ?? card.descriptionFrame?.maxY ?? card.titleFrame?.maxY ?? 0

        #expect(card.cardFrame.minX == ChatBubbleLayout.previewInset)
        #expect(card.cardFrame.width == metrics.size.width - ChatBubbleLayout.previewInset * 2)
        #expect(card.cardFrame.minY >= metrics.textFrame.maxY + ChatBubbleLayout.previewTextSpacing)
        #expect(ChatBubbleLayout.previewCornerRadius == 20)
        #expect(image.minX == 0)
        #expect(image.width == card.cardFrame.width)
        #expect(image.minY > metadataBottom)
        if let title = card.titleFrame, let description = card.descriptionFrame {
            #expect(description.minY == title.maxY + ChatBubbleLayout.previewTitleDescriptionGap)
        }
        if let site = card.siteFrame {
            let blockBottom = card.descriptionFrame?.maxY ?? card.titleFrame?.maxY
            #expect(blockBottom.map { site.minY == $0 + ChatBubbleLayout.previewSiteGap } ?? true)
        }
        #expect(card.timePillFrame.maxX == card.cardFrame.width - 10)
        #expect(card.timePillFrame.maxY == card.cardFrame.height - 10)
        #expect(metrics.size.height == card.cardFrame.maxY + ChatBubbleLayout.previewInset)
    }

    @Test func longTextWithPreviewMeasuresAtFinalWidth() throws {
        let preview = LinkPreview(
            url: "https://example.com",
            title: "Title",
            description: "Description",
            siteName: "example.com"
        )
        let content = String(repeating: "long message text with a link https://example.com ", count: 6)
        let item = MessageItem(id: 2, content: content, date: "9:41", me: true, preview: preview)
        let metrics = ChatBubbleLayout.metrics(for: item, width: 390)
        let attributed = NSAttributedString(
            string: content,
            attributes: [.font: ChatBubbleLayout.bodyFont]
        )
        let expected = ChatBubbleLayout.measure(attributed, width: metrics.textFrame.width)
        #expect(metrics.textFrame.height == expected.height)
        #expect(metrics.textFrame.maxY < metrics.preview?.cardFrame.minY ?? 0)
    }

    @Test func voiceDurationSitsUnderWaveformAlignedLeft() throws {
        let attachment = MediaAttachment(
            id: "voice-1",
            kind: "voice",
            name: "voice.ogg",
            mimeType: "audio/ogg;codecs=opus",
            size: 1024,
            durationMs: 17_000,
            waveform: Data([128, 200]),
            fileUrl: "",
            encryptedSize: 1024,
            chunkSize: 1024
        )
        let item = MessageItem(
            id: 3,
            content: "",
            date: "15:38",
            me: false,
            attachments: [attachment]
        )
        let metrics = ChatBubbleLayout.metrics(for: item, width: 390)
        let voice = try #require(metrics.voice)
        #expect(voice.durationFrame.minX == voice.waveformFrame.minX)
        #expect(voice.durationFrame.minY > voice.waveformFrame.maxY)
        #expect(voice.waveformFrame.maxX <= metrics.size.width)
        #expect(voice.durationFrame.maxX <= metrics.timeFrame.minX)
    }

    @Test func contextMenuPlateMatchesMessageCornerRadius() {
        #expect(ChatMenuConfiguration().plateCornerRadius == ChatBubbleLayout.cornerRadius)
    }

    private func previewMetrics() -> ChatBubbleMetrics {
        let attachment = MediaAttachment(
            id: "preview-image",
            kind: "image",
            name: "image.webp",
            mimeType: "image/webp",
            size: 1024,
            width: 800,
            height: 600,
            fileUrl: "",
            encryptedSize: 1024,
            chunkSize: 1024
        )
        let preview = LinkPreview(
            url: "https://example.com",
            title: "Title",
            description: "Description",
            siteName: "example.com",
            image: attachment
        )
        let item = MessageItem(id: 1, content: "https://example.com", date: "9:40", me: false, preview: preview)
        return ChatBubbleLayout.metrics(for: item, width: 300)
    }

    @Test func outgoingLinkKeepsBaseColorAndUnderline() {
        let base = UIColor.black
        let text = NSMutableAttributedString(string: "https://example.com")
        ChatTextLinks.apply(to: text, content: "https://example.com", baseColor: base, incoming: false)

        #expect(text.attribute(ChatTextLinks.linkAttribute, at: 0, effectiveRange: nil) is URL)
        #expect(text.attribute(.link, at: 0, effectiveRange: nil) == nil)
        #expect(text.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor == base)
        #expect(text.attribute(.underlineStyle, at: 0, effectiveRange: nil) as? Int == NSUnderlineStyle.single.rawValue)
    }
}
