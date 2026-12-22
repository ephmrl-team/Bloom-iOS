//
//  ChatTimePillView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// The glass time badge shared by emoji bubbles and link preview cards.
final class ChatTimePillView: UIView {
    private let glass = UIVisualEffectView(effect: ChatGlassEffect.regular)
    private let label = UILabel()
    private var isClearGlass = false
    var trailingInset: CGFloat = 0 {
        didSet { setNeedsLayout() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        isUserInteractionEnabled = false
        glass.isUserInteractionEnabled = false
        addSubview(glass)
        label.font = ChatBubbleLayout.timeFont
        label.textAlignment = .center
        addSubview(label)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func setText(_ text: String, color: UIColor) {
        label.text = text
        label.textColor = color
    }

    func setStyle(clearGlass: Bool) {
        guard clearGlass != isClearGlass else { return }
        isClearGlass = clearGlass
        glass.effect = ChatGlassEffect.effect(clearGlass: clearGlass)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        glass.frame = bounds
        layer.cornerRadius = bounds.height / 2
        label.frame = CGRect(
            x: 10,
            y: 5,
            width: max(0, bounds.width - 20 - trailingInset),
            height: max(0, bounds.height - 10)
        )
    }
}
