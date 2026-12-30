//
//  ChatMessageCell+Replies.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCell {
    func configureActions(_ state: ChatCellState) {
        onLongPress = state.onLongPress
        onStatusTap = state.onStatusTap
        onOpenThread = state.onOpenThread
        onVoiceTap = state.onVoiceTap
        onVoiceSeek = state.onVoiceSeek
        onReplySwipe = state.onReplySwipe
        configureVoiceCallbacks()
        bubble.onTimePillTap = { [weak self] in
            guard let self, let renderID = self.renderID else { return }
            self.onStatusTap?(renderID)
        }
        bubble.onOpenLink = state.onOpenLink
        bubble.onOpenMention = state.onOpenMention
        bubble.loadPreviewImage = state.loadPreviewImage
        statusPill.onLayerChange = { [weak self] in self?.handleStatusLayerChange($0) }
    }

    func resetCallbacks() {
        onLongPress = nil
        onStatusTap = nil
        onOpenThread = nil
        onVoiceTap = nil
        onVoiceSeek = nil
        onReplySwipe = nil
    }

    private func configureVoiceCallbacks() {
        bubble.onVoicePlay = { [weak self] in
            guard let self, let item = self.item,
                  let attachment = ChatBubbleLayout.voiceAttachment(in: item)
            else { return }
            self.onVoiceTap?(attachment)
        }
        bubble.onVoiceSeek = { [weak self] progress in
            guard let self, let item = self.item,
                  let attachment = ChatBubbleLayout.voiceAttachment(in: item)
            else { return }
            self.onVoiceSeek?(attachment, progress)
        }
    }

    func configureReplyViews(metrics: ChatBubbleMetrics, item: MessageItem) {
        hasQuote = metrics.quoteSize != nil
        hasThread = metrics.threadText != nil
        if let preview = item.replyPreview, hasQuote {
            ensureQuoteView().apply(preview: preview, me: item.me)
        }
        if let text = metrics.threadText, hasThread {
            ensureThreadView().apply(text: text, me: item.me)
        }
        quoteView?.isHidden = !hasQuote
        threadView?.isHidden = !hasThread
    }

    func updateVoice(
        progress: Double,
        isPlaying: Bool,
        isLoading: Bool,
        uploadProgress: Double? = nil
    ) {
        bubble.updateVoice(
            progress: progress,
            isPlaying: isPlaying,
            isLoading: isLoading,
            uploadProgress: uploadProgress
        )
    }

    func updateVoiceUpload(progress: Double?) {
        bubble.updateVoiceUpload(progress: progress)
    }

    func layoutBubble(metrics: ChatBubbleMetrics, state: ChatCellState, isGroupStart: Bool) {
        let top = state.isAfterDay ? 0 : (isGroupStart ? Theme.spacing.lg : Theme.spacing.micro)
        let quote = metrics.quoteSize
        let thread = metrics.threadSize
        let bubbleTop = top + (quote?.height ?? 0) + (quote == nil ? 0 : ChatBubbleLayout.quoteGap)
        // A reconfigure during the reveal (a pending message becoming the server one) can change
        // the bubble's height. Set bounds/center, not frame: assigning a frame while translated
        // cancels the +135 offset and the reveal snaps.
        let frame = CGRect(
            x: alignedX(metrics.size.width, state: state),
            y: bubbleTop,
            width: metrics.size.width,
            height: metrics.size.height
        )
        bubbleFrame = frame
        bubble.bounds = CGRect(origin: .zero, size: frame.size)
        bubble.center = CGPoint(x: frame.midX, y: frame.midY)
        blurView?.bounds = bubble.bounds
        blurView?.center = bubble.center
        if let quote {
            place(ensureQuoteView(), size: quote, top: top, state: state)
        }
        if let thread {
            let threadTop = bubbleTop + metrics.size.height + ChatBubbleLayout.threadGap
            place(ensureThreadView(), size: thread, top: threadTop, state: state)
        }
    }

    private func place(_ view: UIView, size: CGSize, top: CGFloat, state: ChatCellState) {
        view.frame = CGRect(x: alignedX(size.width, state: state), y: top, width: size.width, height: size.height)
    }

    private func alignedX(_ width: CGFloat, state: ChatCellState) -> CGFloat {
        item?.me == true
            ? state.width - ChatBubbleLayout.horizontalMargin - width
            : ChatBubbleLayout.horizontalMargin
    }
}
