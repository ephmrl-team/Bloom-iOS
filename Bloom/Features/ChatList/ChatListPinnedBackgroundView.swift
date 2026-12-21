//
//  ChatListPinnedBackgroundView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// The shared background behind the toolbar and the pinned chat block.
final class ChatListPinnedBackgroundView: UIView {
    private static let borderHeight: CGFloat = 1
    private let borderView = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = UIColor(Theme.colors.secondaryBackground)
        borderView.backgroundColor = UIColor(Theme.colors.border)
        borderView.isUserInteractionEnabled = false
        addSubview(borderView)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        borderView.frame = CGRect(
            x: 0,
            y: bounds.height - Self.borderHeight,
            width: bounds.width,
            height: Self.borderHeight
        )
    }
}
