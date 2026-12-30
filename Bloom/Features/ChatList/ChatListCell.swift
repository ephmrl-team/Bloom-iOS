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
    let recordingWaveform = ChatRecordingWaveformView(
        barCount: 4,
        barWidth: 2,
        spacing: 2,
        maxBarHeight: 14,
        color: UIColor(Theme.colors.secondaryText)
    )
    let chatAccessoryView = ChatListAccessoryView()
    let pinIconView = UIImageView()
    var model: ChatListRowModel?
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
        recordingWaveform.stop()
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
        let statusChanged = self.model.map {
            $0.isTyping != model.isTyping || $0.isRecording != model.isRecording
        } ?? false
        self.model = model
        appliedAccent = accent
        appliedReduceMotion = reduceMotion
        accessibilityIdentifier = "chatRow_\(model.chatID)"
        accessibilityLabel = model.accessibilityDescription
        contentView.backgroundColor = .clear
        configureContent(model)
        configureAccessory(model: model, accent: accent, reduceMotion: reduceMotion)
        applyTyping(
            typing: model.isTyping,
            recording: model.isRecording,
            changed: statusChanged,
            reduceMotion: reduceMotion
        )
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
            configureLastMessage(model)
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
                accent: accent.uiColor,
                content: accent.uiContentColor,
                reduceMotion: reduceMotion
            )
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutContent(width: contentView.bounds.width)
    }

    private func applyTyping(typing: Bool, recording: Bool, changed: Bool, reduceMotion: Bool) {
        let visible = typing || recording
        typingLabel.text = recording ? String(localized: "Recording voice") : String(localized: "typing")
        typingDots.isHidden = recording
        recordingWaveform.isHidden = !recording
        let animated = changed && !reduceMotion && window != nil
        if animated {
            crossfadeTyping(visible)
        } else {
            setTypingVisibility(visible)
        }
        if recording {
            typingDots.stop()
            recordingWaveform.start()
        } else {
            recordingWaveform.stop()
            if typing {
                typingDots.start()
            } else {
                typingDots.stop()
            }
        }
    }

    private func setTypingVisibility(_ visible: Bool) {
        lastMessageLabel.isHidden = visible
        typingContainer.isHidden = !visible
        lastMessageLabel.alpha = 1
        typingContainer.alpha = 1
    }

    private func crossfadeTyping(_ visible: Bool) {
        lastMessageLabel.isHidden = false
        typingContainer.isHidden = false
        UIView.animate(
            withDuration: 0.2,
            delay: 0,
            options: [.curveEaseInOut, .allowUserInteraction, .beginFromCurrentState]
        ) {
            self.lastMessageLabel.alpha = visible ? 0 : 1
            self.typingContainer.alpha = visible ? 1 : 0
        } completion: { _ in
            guard let model = self.model,
                  (model.isTyping || model.isRecording) == visible
            else { return }
            self.setTypingVisibility(visible)
        }
    }
}
