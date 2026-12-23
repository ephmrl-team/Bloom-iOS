//
//  ChatListCell.swift
//  Bloom
//

import SwiftUI
import UIKit

/// One chat row. All frames are computed from fixed metrics; scrolling never measures text.
final class ChatListCell: UITableViewCell {
    static let reuseID = "ChatListCell"

    let avatarView = ChatListAvatarView()
    let nameLabel = UILabel()
    let timeLabel = UILabel()
    let mutedIconView = UIImageView()
    let lastMessageLabel = UILabel()
    let typingContainer = UIView()
    let typingLabel = UILabel()
    let typingDots = ChatTypingDotsView(diameter: 6, spacing: 4)
    let chatAccessoryView = ChatListAccessoryView()
    let pinIconView = UIImageView()
    private var model: ChatListRowModel?
    private var appliedAccent: AppAccent?
    private var appliedReduceMotion = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectionStyle = .default
        isAccessibilityElement = true
        accessibilityTraits = .button
        configureSubviews()
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        transform = .identity
        alpha = 1
        layer.zPosition = 0
        avatarView.reset()
        chatAccessoryView.reset()
        typingDots.stop()
        model = nil
        appliedAccent = nil
        appliedReduceMotion = false
        accessibilityIdentifier = nil
        accessibilityLabel = nil
        lastMessageLabel.alpha = 1
        typingContainer.alpha = 1
    }

    func configure(model: ChatListRowModel, accent: AppAccent, reduceMotion: Bool) {
        if let current = self.model, current == model,
           appliedAccent == accent, appliedReduceMotion == reduceMotion
        {
            return
        }
        let typingChanged = self.model.map { $0.isTyping != model.isTyping } ?? false
        self.model = model
        appliedAccent = accent
        appliedReduceMotion = reduceMotion
        accessibilityIdentifier = "chatRow_\(model.chatID)"
        accessibilityLabel = model.accessibilityDescription
        contentView.backgroundColor = .clear
        configureContent(model)
        configureAccessory(model: model, accent: accent, reduceMotion: reduceMotion)
        applyTyping(model.isTyping, changed: typingChanged, reduceMotion: reduceMotion)
        setNeedsLayout()
    }

    private func configureContent(_ model: ChatListRowModel) {
        nameLabel.text = model.name
        timeLabel.text = model.time
        configureMessageLabel(model)
        mutedIconView.isHidden = !model.isMuted
        pinIconView.isHidden = !model.showsPinIcon
        avatarView.configure(
            image: model.avatarImage,
            thumbhash: model.avatarThumbhash,
            id: model.avatarID,
            seed: model.avatarSeed
        )
    }

    private func configureMessageLabel(_ model: ChatListRowModel) {
        guard let draft = model.draftText else {
            lastMessageLabel.attributedText = nil
            lastMessageLabel.text = model.lastMessage
            lastMessageLabel.textColor = UIColor(Theme.colors.secondaryText)
            return
        }
        let attributed = NSMutableAttributedString(
            string: String(localized: "Draft:") + " ",
            attributes: [
                .font: ChatListLayout.messageFont,
                .foregroundColor: UIColor(Theme.colors.red),
            ]
        )
        attributed.append(NSAttributedString(
            string: draft,
            attributes: [
                .font: ChatListLayout.messageFont,
                .foregroundColor: UIColor(Theme.colors.secondaryText),
            ]
        ))
        lastMessageLabel.attributedText = attributed
    }

    private func configureAccessory(model: ChatListRowModel, accent: AppAccent, reduceMotion: Bool) {
        chatAccessoryView.configure(
            unreadCount: model.unreadCount,
            receipt: model.receipt,
            appearance: ChatListAccessoryView.Appearance(
                accent: UIColor(accent.color),
                content: UIColor(accent.contentColor),
                reduceMotion: reduceMotion
            )
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutContent(width: contentView.bounds.width)
    }

    private func applyTyping(_ isTyping: Bool, changed: Bool, reduceMotion: Bool) {
        let animated = changed && !reduceMotion && window != nil
        if animated {
            crossfadeTyping(isTyping)
        } else {
            setTypingVisibility(isTyping)
        }
        if isTyping {
            typingDots.start()
        } else {
            typingDots.stop()
        }
    }

    private func setTypingVisibility(_ isTyping: Bool) {
        lastMessageLabel.isHidden = isTyping
        typingContainer.isHidden = !isTyping
        lastMessageLabel.alpha = 1
        typingContainer.alpha = 1
    }

    private func crossfadeTyping(_ isTyping: Bool) {
        lastMessageLabel.isHidden = false
        typingContainer.isHidden = false
        UIView.animate(
            withDuration: 0.2,
            delay: 0,
            options: [.curveEaseInOut, .allowUserInteraction, .beginFromCurrentState]
        ) {
            self.lastMessageLabel.alpha = isTyping ? 0 : 1
            self.typingContainer.alpha = isTyping ? 1 : 0
        } completion: { _ in
            guard self.model?.isTyping == isTyping else { return }
            self.setTypingVisibility(isTyping)
        }
    }
}
