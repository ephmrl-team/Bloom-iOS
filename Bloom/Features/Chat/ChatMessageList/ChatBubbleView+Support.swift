//
//  ChatBubbleView+Support.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatBubbleView {
    /// SwiftUI's `.spring(response: 0.34, dampingFraction: 0.68)` as UIKit spring constants, so the
    /// emoji time pill expands on the same curve as the separate receipt pill.
    static let expandSpring: UISpringTimingParameters = {
        let response: CGFloat = 0.34
        let dampingFraction: CGFloat = 0.68
        let frequency = 2 * CGFloat.pi / response
        return UISpringTimingParameters(
            mass: 1,
            stiffness: frequency * frequency,
            damping: 2 * frequency * dampingFraction,
            initialVelocity: .zero
        )
    }()

    func attributedText(item: MessageItem, color: UIColor, reservesTime: Bool = true) -> NSAttributedString {
        ChatTextCache.attributedText(item: item, color: color, reservesTime: reservesTime)
    }

    @objc func handleTextTap(_ gesture: UITapGestureRecognizer) {
        guard let label = gesture.view as? UILabel else { return }
        switch ChatTextLinks.target(at: gesture.location(in: label), in: label) {
        case let .link(url):
            onOpenLink?(url)
        case let .mention(username):
            guard let renderID else { return }
            onOpenMention?(username, renderID)
        case nil:
            break
        }
    }
}
