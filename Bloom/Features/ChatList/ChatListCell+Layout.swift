//
//  ChatListCell+Layout.swift
//  Bloom
//

import SwiftUI
import UIKit

extension ChatListCell {
    func layoutContent(width: CGFloat) {
        guard width > 0 else { return }
        avatarView.frame = CGRect(
            x: ChatListLayout.horizontalInset,
            y: ChatListLayout.verticalTop,
            width: ChatListLayout.avatarSize,
            height: ChatListLayout.avatarSize
        )
        layoutNameRow(width: width)
        layoutMessageRow(width: width)
    }

    func configureSubviews() {
        configureText()
        configureIcons()
        for subview in [
            avatarView, nameLabel, timeLabel, mutedIconView, lastMessageLabel,
            typingContainer, chatAccessoryView, pinIconView,
        ] {
            contentView.addSubview(subview)
        }
    }

    private func configureText() {
        nameLabel.font = ChatListLayout.nameFont
        nameLabel.textColor = UIColor(Theme.colors.text)
        nameLabel.lineBreakMode = .byTruncatingTail
        timeLabel.font = ChatListLayout.timeFont
        timeLabel.textColor = UIColor(Theme.colors.secondaryText)
        timeLabel.textAlignment = .right
        lastMessageLabel.font = ChatListLayout.messageFont
        lastMessageLabel.textColor = UIColor(Theme.colors.secondaryText)
        lastMessageLabel.numberOfLines = 2
        lastMessageLabel.lineBreakMode = .byTruncatingTail
        typingLabel.font = ChatListLayout.messageFont
        typingLabel.textColor = UIColor(Theme.colors.secondaryText)
        typingLabel.text = String(localized: "typing")
        typingContainer.isHidden = true
        typingContainer.addSubview(typingLabel)
        typingContainer.addSubview(typingDots)
        recordingWaveform.isHidden = true
        typingContainer.addSubview(recordingWaveform)
    }

    private func configureIcons() {
        mutedIconView.image = UIImage(named: "bell.slashed")?.withRenderingMode(.alwaysTemplate)
        mutedIconView.tintColor = UIColor(Theme.colors.secondaryText)
        mutedIconView.contentMode = .scaleAspectFit
        mutedIconView.isHidden = true
        pinIconView.image = UIImage(named: "star")?.withRenderingMode(.alwaysTemplate)
        pinIconView.tintColor = UIColor(Theme.colors.secondaryText)
        pinIconView.contentMode = .scaleAspectFit
        pinIconView.isHidden = true
    }

    private func layoutNameRow(width: CGFloat) {
        let trailingLeading = layoutNameTrailing(width: width)
        let nameWidth = max(0, trailingLeading - ChatListLayout.trailingGap - ChatListLayout.contentX)
        nameLabel.frame = CGRect(
            x: ChatListLayout.contentX,
            y: ChatListLayout.verticalTop,
            width: nameWidth,
            height: ChatListLayout.nameFont.lineHeight
        )
    }

    private func layoutNameTrailing(width: CGFloat) -> CGFloat {
        let trailingEdge = width - ChatListLayout.horizontalInset
        let timeSize = timeLabel.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: 100))
        let timeWidth = ceil(timeSize.width)
        let timeY = ChatListLayout.verticalTop
            + ChatListLayout.nameFont.ascender
            - ChatListLayout.timeFont.ascender
        timeLabel.frame = CGRect(
            x: trailingEdge - timeWidth,
            y: timeY,
            width: timeWidth,
            height: ChatListLayout.timeFont.lineHeight
        )
        guard !mutedIconView.isHidden else { return trailingEdge - timeWidth }
        let iconX = trailingEdge - timeWidth - ChatListLayout.muteSpacing - ChatListLayout.mutedIconSize
        mutedIconView.frame = CGRect(
            x: iconX,
            y: timeLabel.frame.midY - ChatListLayout.mutedIconSize / 2,
            width: ChatListLayout.mutedIconSize,
            height: ChatListLayout.mutedIconSize
        )
        return iconX
    }

    private func layoutMessageRow(width: CGFloat) {
        let secondY = ChatListLayout.secondRowY
        let trailingLeading = layoutSecondTrailing(width: width, secondY: secondY)
        let textWidth = max(0, trailingLeading - ChatListLayout.trailingGap - ChatListLayout.contentX)
        let maxTextHeight = ChatListLayout.messageFont.lineHeight * 2
        let fitted = lastMessageLabel.sizeThatFits(CGSize(width: textWidth, height: maxTextHeight))
        lastMessageLabel.frame = CGRect(
            x: ChatListLayout.contentX,
            y: secondY,
            width: textWidth,
            height: min(fitted.height, maxTextHeight)
        )
        layoutTyping(width: textWidth, secondY: secondY)
    }

    private func layoutSecondTrailing(width: CGFloat, secondY: CGFloat) -> CGFloat {
        let trailingEdge = width - ChatListLayout.horizontalInset
        let trailingLeading = layoutPinIcon(trailingEdge: trailingEdge, secondY: secondY)
        let accessoryWidth = chatAccessoryView.preferredWidth
        guard accessoryWidth > 0 else {
            chatAccessoryView.frame = .zero
            return trailingLeading
        }
        let gap = pinIconView.isHidden ? 0 : ChatListLayout.secondTrailingGap
        let accessoryX = trailingLeading - gap - accessoryWidth
        chatAccessoryView.frame = CGRect(
            x: accessoryX,
            y: secondY,
            width: accessoryWidth,
            height: ChatListLayout.accessorySize.height
        )
        return accessoryX
    }

    private func layoutPinIcon(trailingEdge: CGFloat, secondY: CGFloat) -> CGFloat {
        guard !pinIconView.isHidden else { return trailingEdge }
        let pinX = trailingEdge - ChatListLayout.pinIconSize
        pinIconView.frame = CGRect(
            x: pinX,
            y: secondY + (ChatListLayout.accessorySize.height - ChatListLayout.pinIconSize) / 2,
            width: ChatListLayout.pinIconSize,
            height: ChatListLayout.pinIconSize
        )
        return pinX
    }

    private func layoutTyping(width: CGFloat, secondY: CGFloat) {
        let accessoryWidth = model?.isRecording == true
            ? ChatListLayout.recordingWaveformSize.width
            : ChatListLayout.typingDotsSize.width
        let textX = accessoryWidth + ChatListLayout.typingSpacing
        let lineHeight = ChatListLayout.messageFont.lineHeight
        let typingWidth = ceil(
            typingLabel.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: 100)).width
        )
        typingContainer.frame = CGRect(
            x: ChatListLayout.contentX, y: secondY, width: width, height: lineHeight
        )
        typingLabel.frame = CGRect(
            x: textX, y: 0, width: min(typingWidth, max(0, width - textX)), height: lineHeight
        )
        layoutTypingAccessories(lineHeight: lineHeight)
    }

    private func layoutTypingAccessories(lineHeight: CGFloat) {
        let dotsSize = ChatListLayout.typingDotsSize
        typingDots.frame = CGRect(
            x: 0,
            y: (lineHeight - dotsSize.height) / 2,
            width: dotsSize.width,
            height: dotsSize.height
        )
        let waveSize = ChatListLayout.recordingWaveformSize
        recordingWaveform.frame = CGRect(
            x: 0,
            y: (lineHeight - waveSize.height) / 2,
            width: waveSize.width,
            height: waveSize.height
        )
    }
}
