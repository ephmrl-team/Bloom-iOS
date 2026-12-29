//
//  ChatComposerPreviews.swift
//  Bloom
//
//  Created by Аскольд on 28.12.2026.
//

import BloomCore
import Foundation
import SwiftUI

struct ChatComposerPreviews: View {
    struct State {
        let separateReply: MessageItem?
        let inlineReply: MessageItem?
        let linkPreview: LinkPreview?
        let linkIsLoading: Bool

        init(
            replyTarget: MessageItem?,
            linkState: LinkPreviewState?,
            text: String,
            externalReply: Bool = false
        ) {
            let link = Self.resolveLink(linkState, text: text)
            let hasLink = link.preview != nil || link.isLoading
            let showsSeparately = hasLink || externalReply
            separateReply = showsSeparately ? replyTarget : nil
            inlineReply = showsSeparately ? nil : replyTarget
            linkPreview = link.preview
            linkIsLoading = link.isLoading
        }

        var hasSeparate: Bool {
            separateReply != nil
        }

        var hasInline: Bool {
            inlineReply != nil || hasLink
        }

        var hasLink: Bool {
            linkPreview != nil || linkIsLoading
        }

        private static func resolveLink(
            _ state: LinkPreviewState?,
            text: String
        ) -> (preview: LinkPreview?, isLoading: Bool) {
            guard let state else { return (nil, false) }
            let url = state.url ?? state.preview?.url ?? firstURL(in: text)
            guard let url, !url.isEmpty, matches(url: url, text: text) else {
                return (nil, false)
            }
            switch state.status {
            case .fetching:
                return (state.preview, true)
            case .fetchingImage:
                if let preview = state.preview, ChatBubbleLayout.hasPreviewContent(preview) {
                    return (preview, false)
                }
                return (nil, true)
            case .ready:
                guard let preview = state.preview, ChatBubbleLayout.hasPreviewContent(preview) else {
                    return (nil, false)
                }
                return (preview, false)
            case .idle, .failed:
                return (nil, false)
            }
        }

        private static func firstURL(in text: String) -> String? {
            text.split(whereSeparator: \.isWhitespace)
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?)]}")) }
                .first { $0.hasPrefix("https://") || $0.hasPrefix("http://") }
        }

        private static func matches(url: String, text: String) -> Bool {
            let lowerText = text.lowercased()
            if lowerText.contains(url.lowercased()) {
                return true
            }
            if let host = URL(string: url)?.host(), lowerText.contains(host.lowercased()) {
                return true
            }
            return false
        }
    }

    let state: State
    let namespace: Namespace.ID
    let isInline: Bool
    let onCancelReply: () -> Void

    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false

    var body: some View {
        if isInline {
            inlineContent
        } else if let target = state.separateReply {
            ChatReplyPreview(
                text: Self.replyPreviewText(for: target),
                clearGlass: clearGlass,
                namespace: namespace,
                onCancel: onCancelReply
            )
        }
    }

    @ViewBuilder
    private var inlineContent: some View {
        if state.hasLink {
            ChatComposerLinkPreview(
                preview: state.linkPreview,
                isLoading: state.linkIsLoading
            )
        } else if let target = state.inlineReply {
            ChatReplyPreview(
                text: Self.replyPreviewText(for: target),
                clearGlass: clearGlass,
                namespace: namespace,
                onCancel: onCancelReply,
                isInline: true
            )
        }
    }

    static func replyPreviewText(for target: MessageItem) -> String {
        let content = target.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard content.isEmpty else { return content }
        if ChatBubbleLayout.voiceAttachment(in: target) != nil {
            return String(localized: "Voice message")
        }
        return String(localized: "Photo")
    }
}
