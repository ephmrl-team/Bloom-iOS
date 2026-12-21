//
//  ChatListAccessoryView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// The trailing slot of a chat row: an unread badge or a message receipt.
final class ChatListAccessoryView: UIView {
    struct Appearance {
        let accent: UIColor
        let content: UIColor
        let reduceMotion: Bool
    }

    private let badgeLabel = UILabel()
    private let receiptView = ChatListReceiptView()
    private(set) var preferredWidth: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        badgeLabel.font = ChatListLayout.badgeFont
        badgeLabel.textColor = UIColor(Theme.colors.white)
        badgeLabel.textAlignment = .center
        badgeLabel.backgroundColor = UIColor(Theme.colors.primary)
        badgeLabel.layer.cornerRadius = 10
        badgeLabel.clipsToBounds = true
        badgeLabel.isHidden = true
        addSubview(badgeLabel)
        addSubview(receiptView)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        badgeLabel.frame = CGRect(x: 0, y: 1, width: preferredWidth, height: 20)
        receiptView.frame = bounds
    }

    func configure(unreadCount: Int, receipt: ChatListRowModel.Receipt?, appearance: Appearance) {
        if let receipt {
            showReceipt(receipt, appearance: appearance)
        } else if unreadCount > 0 {
            showBadge(unreadCount, appearance: appearance)
        } else {
            clear()
        }
        setNeedsLayout()
    }

    func reset() {
        receiptView.reset()
        clear()
    }

    private func showReceipt(_ receipt: ChatListRowModel.Receipt, appearance: Appearance) {
        badgeLabel.isHidden = true
        badgeLabel.text = nil
        receiptView.isHidden = false
        receiptView.configure(
            receipt: receipt,
            accent: appearance.accent,
            reduceMotion: appearance.reduceMotion
        )
        preferredWidth = ChatListLayout.accessorySize.width
        accessibilityLabel = Self.label(for: receipt)
    }

    private func showBadge(_ count: Int, appearance: Appearance) {
        receiptView.reset()
        receiptView.isHidden = true
        badgeLabel.backgroundColor = appearance.accent
        badgeLabel.textColor = appearance.content
        badgeLabel.text = "\(count)"
        badgeLabel.isHidden = false
        let textWidth = badgeLabel.sizeThatFits(
            CGSize(width: CGFloat.greatestFiniteMagnitude, height: 20)
        ).width
        preferredWidth = max(20, ceil(textWidth) + 12)
        accessibilityLabel = String(format: String(localized: "Unread: %lld"), Int64(count))
    }

    private func clear() {
        receiptView.reset()
        receiptView.isHidden = true
        badgeLabel.isHidden = true
        badgeLabel.text = nil
        preferredWidth = 0
        accessibilityLabel = nil
    }

    private static func label(for receipt: ChatListRowModel.Receipt) -> String {
        switch receipt {
        case .sending: String(localized: "Sending…")
        case .sent: String(localized: "Sent")
        case .read: String(localized: "Read")
        }
    }
}
