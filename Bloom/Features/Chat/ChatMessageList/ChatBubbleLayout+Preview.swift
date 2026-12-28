//
//  ChatBubbleLayout+Preview.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatBubbleLayout {
    static let previewInset: CGFloat = 4
    static let previewPaddingH: CGFloat = 12
    static let previewPaddingV: CGFloat = 10
    static let previewTitleDescriptionGap: CGFloat = 4
    static let previewSiteGap: CGFloat = 8
    static let previewTextSpacing: CGFloat = 12
    static let previewImageGap: CGFloat = 8
    static let previewCornerRadius: CGFloat = 20
    static let previewMinWidth: CGFloat = 240
    static let previewMinImageHeight: CGFloat = 120
    static let previewMaxImageHeight: CGFloat = 240
    nonisolated(unsafe) static let previewTitleFont = rounded(size: 15, weight: .semibold)
    nonisolated(unsafe) static let previewDescriptionFont = rounded(size: 13, weight: .regular)
    nonisolated(unsafe) static let previewSiteFont = rounded(size: 12, weight: .regular)

    private struct MetadataFrames {
        let title: CGRect?
        let description: CGRect?
        let site: CGRect?
        let bottom: CGFloat

        var hasContent: Bool {
            title != nil || description != nil || site != nil
        }
    }

    static func hasPreviewContent(_ preview: LinkPreview) -> Bool {
        preview.image != nil
            || !trimmed(preview.title).isEmpty
            || !trimmed(preview.description).isEmpty
            || !trimmed(preview.siteName).isEmpty
    }

    static func previewMetrics(
        _ item: MessageItem,
        _ preview: LinkPreview,
        _ maxWidth: CGFloat
    ) -> ChatBubbleMetrics {
        let text = text(for: item, reservesTime: false)
        let natural = measure(text, width: unlimited)
        let width = previewWidth(preview, naturalWidth: natural.width, maxWidth: maxWidth)
        let textWidth = max(1, width - textInsets.left - textInsets.right)
        let measured = measure(text, width: textWidth)
        let top = textInsets.top + measured.height + previewTextSpacing
        let card = cardLayout(preview, date: item.date, width: width, top: top)
        var metrics = ChatBubbleMetrics(
            size: CGSize(width: width, height: card.cardFrame.maxY + previewInset),
            textFrame: CGRect(
                x: textInsets.left,
                y: textInsets.top,
                width: textWidth,
                height: measured.height
            ),
            timeFrame: .zero,
            emoji: false
        )
        metrics.attachPreview(card)
        return metrics
    }

    private static func previewWidth(
        _ preview: LinkPreview,
        naturalWidth: CGFloat,
        maxWidth: CGFloat
    ) -> CGFloat {
        guard preview.image == nil else { return maxWidth }
        let textBubbleWidth = naturalWidth + textInsets.left + textInsets.right
        return min(maxWidth, max(minWidth, max(textBubbleWidth, previewMinWidth)))
    }

    private static func cardLayout(
        _ preview: LinkPreview,
        date: String,
        width: CGFloat,
        top: CGFloat
    ) -> ChatLinkPreviewMetrics {
        let cardWidth = max(1, width - previewInset * 2)
        let metadata = metadataFrames(preview, cardWidth: cardWidth)
        let image = preview.image.map { attachment in
            let imageY = metadata.hasContent ? metadata.bottom + previewImageGap : 0
            let height = imageHeight(for: attachment, width: cardWidth)
            return CGRect(x: 0, y: imageY, width: cardWidth, height: height)
        }
        let cardHeight = image?.maxY ?? (metadata.bottom + previewPaddingV)
        let cardFrame = CGRect(x: previewInset, y: top, width: cardWidth, height: cardHeight)
        return ChatLinkPreviewMetrics(
            cardFrame: cardFrame,
            titleFrame: metadata.title,
            descriptionFrame: metadata.description,
            siteFrame: metadata.site,
            imageFrame: image,
            timePillFrame: timePillFrame(date: date, cardWidth: cardWidth, cardHeight: cardHeight)
        )
    }

    private static func imageHeight(for attachment: MediaAttachment, width: CGFloat) -> CGFloat {
        let aspect: CGFloat
        if let sourceWidth = attachment.width, let sourceHeight = attachment.height,
           sourceWidth > 0, sourceHeight > 0
        {
            aspect = CGFloat(sourceHeight) / CGFloat(sourceWidth)
        } else {
            aspect = 9.0 / 16.0
        }
        let height = width * aspect
        return min(previewMaxImageHeight, max(previewMinImageHeight, height))
    }

    private static func metadataFrames(
        _ preview: LinkPreview,
        cardWidth: CGFloat
    ) -> MetadataFrames {
        let metadataX = previewPaddingH
        let width = max(1, cardWidth - previewPaddingH * 2)
        var cursorY = previewPaddingV
        var bottom = previewPaddingV
        var title: CGRect?
        var description: CGRect?
        var site: CGRect?
        if let text = metadataText(preview.title, font: previewTitleFont, width: width, lines: 2) {
            title = CGRect(x: metadataX, y: cursorY, width: width, height: text.height)
            bottom = title?.maxY ?? bottom
            cursorY = bottom + previewTitleDescriptionGap
        }
        if let text = metadataText(preview.description, font: previewDescriptionFont, width: width, lines: 2) {
            description = CGRect(x: metadataX, y: cursorY, width: width, height: text.height)
            bottom = description?.maxY ?? bottom
            cursorY = bottom
        }
        if let text = metadataText(preview.siteName, font: previewSiteFont, width: width, lines: 1) {
            let siteY = bottom > previewPaddingV ? bottom + previewSiteGap : cursorY
            site = CGRect(x: metadataX, y: siteY, width: width, height: text.height)
            bottom = site?.maxY ?? bottom
        }
        return MetadataFrames(title: title, description: description, site: site, bottom: bottom)
    }

    private static func metadataText(
        _ text: String?,
        font: UIFont,
        width: CGFloat,
        lines: Int
    ) -> CGSize? {
        let value = trimmed(text)
        guard !value.isEmpty else { return nil }
        let measured = measure(NSAttributedString(string: value, attributes: [.font: font]), width: width)
        return CGSize(width: width, height: min(measured.height, ceil(font.lineHeight * CGFloat(lines))))
    }

    private static func timePillFrame(date: String, cardWidth: CGFloat, cardHeight: CGFloat) -> CGRect {
        let time = measure(NSAttributedString(string: date, attributes: [.font: timeFont]), width: unlimited)
        let size = CGSize(width: time.width + 20, height: time.height + 10)
        return CGRect(
            x: cardWidth - size.width - 10,
            y: cardHeight - size.height - 10,
            width: size.width,
            height: size.height
        )
    }

    private static func trimmed(_ value: String?) -> String {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
