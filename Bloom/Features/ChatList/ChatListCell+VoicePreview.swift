//
//  ChatListCell+VoicePreview.swift
//  Bloom
//

import SwiftUI
import UIKit

extension ChatListCell {
    func configureLastMessage(_ model: ChatListRowModel) {
        lastMessageLabel.textColor = UIColor(Theme.colors.secondaryText)
        if model.isVoiceMessage {
            lastMessageLabel.attributedText = voicePreview(model.lastMessage)
        } else {
            lastMessageLabel.attributedText = nil
            lastMessageLabel.text = model.lastMessage
        }
    }

    private func voicePreview(_ text: String) -> NSAttributedString {
        let attachment = NSTextAttachment()
        let color = UIColor(Theme.colors.secondaryText).resolvedColor(with: traitCollection)
        attachment.image = UIImage(named: "waveform")?
            .withRenderingMode(.alwaysTemplate)
            .withTintColor(color, renderingMode: .alwaysOriginal)
        let side: CGFloat = 16
        attachment.bounds = CGRect(
            x: 0,
            y: (ChatListLayout.messageFont.capHeight - side) / 2,
            width: side,
            height: side
        )
        let result = NSMutableAttributedString(attachment: attachment)
        result.append(NSAttributedString(
            string: " " + text,
            attributes: [
                .font: ChatListLayout.messageFont,
                .foregroundColor: UIColor(Theme.colors.secondaryText),
            ]
        ))
        return result
    }
}
