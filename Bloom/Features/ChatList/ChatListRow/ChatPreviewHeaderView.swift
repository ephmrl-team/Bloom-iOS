//
//  ChatPreviewHeaderView.swift
//  Bloom
//

import BloomCore
import BlurUIKit
import SwiftUI
import UIKit

/// UIKit header for the chat-list context preview: avatar, name and live presence.
final class ChatPreviewHeaderView: UIView {
    private let blurView = BlurUIKit.VariableBlurView(frame: .zero)
    private let avatarView = ChatListAvatarView()
    private let nameLabel = UILabel()
    private let presenceLabel = UILabel()
    private var chat: ChatResponse?
    private var accent: AppAccent = .blue
    private var isTyping = false
    private var isRecording = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        configureBlur()
        addSubview(avatarView)
        nameLabel.font = UIFont.rounded(size: 17, weight: .semibold)
        nameLabel.textColor = UIColor(Theme.colors.text)
        nameLabel.lineBreakMode = .byTruncatingTail
        addSubview(nameLabel)
        presenceLabel.font = UIFont.rounded(size: 15, weight: .medium)
        presenceLabel.lineBreakMode = .byTruncatingTail
        addSubview(presenceLabel)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func configure(chat: ChatResponse, accent: AppAccent, isTyping: Bool, isRecording: Bool = false) {
        self.chat = chat
        self.accent = accent
        self.isTyping = isTyping
        self.isRecording = isRecording
        let name = chat.recipient?.displayName ?? chat.recipient?.username ?? chat.title ?? "Chat"
        nameLabel.text = name
        let avatarID = chat.recipient?.id ?? String(chat.id)
        let avatarSeed = chat.recipient?.username ?? String(chat.id)
        avatarView.layer.cornerRadius = AvatarSize.md.dimension / 2
        avatarView.configure(
            image: chat.recipient?.avatar,
            thumbhash: chat.recipient?.avatarThumbhash,
            id: avatarID,
            seed: avatarSeed
        )
        updatePresence()
    }

    func updatePresence() {
        guard let chat else { return }
        let typing = isTyping && !isRecording
        let title: String
        if isRecording {
            title = String(localized: "Recording voice")
        } else if typing {
            title = String(localized: "typing…")
        } else if chat.online {
            title = String(localized: "Online")
        } else if let lastSeenAt = chat.lastSeenAt {
            if lastSeenAt > Date.now.addingTimeInterval(-60) {
                title = String(localized: "Last seen recently")
            } else {
                title = String(localized: "Last seen \(Self.shortAgo(for: Date.now.timeIntervalSince(lastSeenAt))) ago")
            }
        } else {
            title = String(localized: "Last seen recently")
        }
        presenceLabel.text = title
        presenceLabel.textColor = UIColor(
            chat.online && !typing && !isRecording ? accent.color : Theme.colors.secondaryText
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        blurView.frame = bounds
        let side = AvatarSize.md.dimension
        avatarView.frame = CGRect(x: Theme.spacing.lg, y: Theme.spacing.md, width: side, height: side)
        let leading = avatarView.frame.maxX + Theme.spacing.md
        let trailing = Theme.spacing.lg
        let width = max(0, bounds.width - leading - trailing)
        nameLabel.frame = CGRect(x: leading, y: Theme.spacing.md, width: width, height: 22)
        presenceLabel.frame = CGRect(
            x: leading,
            y: nameLabel.frame.maxY + Theme.spacing.xs,
            width: width,
            height: 20
        )
    }

    private func configureBlur() {
        blurView.direction = .down
        blurView.maximumBlurRadius = Bloom.VariableBlurView.maximumBlurRadius
        blurView.dimmingClearExtension = Bloom.VariableBlurView.dimmingClearExtension
        blurView.dimmingAlpha = Bloom.VariableBlurView.dimmingAlpha
        blurView.dimmingTintColor = UIColor(Theme.colors.background)
        blurView.isUserInteractionEnabled = false
        addSubview(blurView)
    }

    private static func shortAgo(for interval: TimeInterval) -> String {
        agoFormatter.string(from: interval) ?? ""
    }

    private static let agoFormatter: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .hour, .day]
        formatter.maximumUnitCount = 1
        formatter.unitsStyle = .abbreviated
        return formatter
    }()
}
