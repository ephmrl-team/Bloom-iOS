//
//  ChatBubbleView+Layout.swift
//  Bloom
//

import SwiftUI
import UIKit

extension ChatBubbleView {
    func layoutMedia(_ metrics: ChatMediaMetrics, radius: CGFloat) {
        mediaView?.frame = bounds
        mediaView?.layer.cornerRadius = radius
        mediaView?.clipsToBounds = true
        timePill.frame = metrics.timePillFrame
        timeLabel.isHidden = true
        statusView.isHidden = true
    }

    func layoutEmoji(_ metrics: ChatBubbleMetrics) {
        let height = isExpanded
            ? max(ChatStatusPillView.expandedHeight, metrics.timeFrame.height)
            : metrics.timeFrame.height
        let textWidth = ceil((expandedText as NSString).size(withAttributes: [.font: ChatBubbleLayout.timeFont]).width)
        let width = isExpanded ? textWidth + 20 : metrics.timeFrame.width + (status == nil ? 0 : 18)
        let pillFrame = CGRect(
            x: isExpanded || isOutgoing ? bounds.width - width : metrics.timeFrame.minX,
            y: metrics.timeFrame.maxY - height,
            width: width,
            height: height
        )
        timePill.trailingInset = status == nil || isExpanded ? 0 : 18
        timePill.frame = pillFrame
        timePill.setText(isExpanded ? expandedText : timeText, color: UIColor(Theme.colors.text))
        statusView.isHidden = status == nil || isExpanded
        guard !isExpanded else { return }
        layoutStatus(pillFrame)
    }

    private func layoutStatus(_ pillFrame: CGRect) {
        let trailing: CGFloat = status == .sending || status == .failed ? 26 : 24
        statusView.frame = CGRect(x: pillFrame.maxX - trailing, y: pillFrame.midY - 6, width: 16, height: 12)
        firstCheck.frame = CGRect(x: status == .read ? 0 : 2, y: 0, width: 12, height: 12)
        secondCheck.frame = CGRect(x: 4, y: 0, width: 12, height: 12)
        spinner.center = CGPoint(x: statusView.bounds.midX, y: statusView.bounds.midY)
        failedLabel.frame = statusView.bounds
    }
}
