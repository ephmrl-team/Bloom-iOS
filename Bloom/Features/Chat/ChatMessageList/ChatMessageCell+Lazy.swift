//
//  ChatMessageCell+Lazy.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCell {
    @discardableResult
    func ensureStatusHost() -> ChatStatusHostView {
        if let statusHost {
            return statusHost
        }
        let host = ChatStatusHostView(model: statusPill)
        contentView.addSubview(host)
        statusHost = host
        return host
    }

    @discardableResult
    func ensureBlurView() -> UIVisualEffectView {
        if let blurView {
            return blurView
        }
        let view = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
        view.layer.cornerRadius = ChatBubbleLayout.cornerRadius
        view.clipsToBounds = true
        view.isUserInteractionEnabled = false
        view.isHidden = true
        view.bounds = bubble.bounds
        view.center = bubble.center
        if let statusHost {
            contentView.insertSubview(view, belowSubview: statusHost)
        } else {
            contentView.addSubview(view)
        }
        blurView = view
        return view
    }

    @discardableResult
    func ensureQuoteView() -> ChatQuoteView {
        if let quoteView {
            return quoteView
        }
        let view = ChatQuoteView()
        view.isHidden = true
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleQuoteTap)))
        contentView.insertSubview(view, belowSubview: bubble)
        quoteView = view
        return view
    }

    @discardableResult
    func ensureThreadView() -> ChatThreadBadgeView {
        if let threadView {
            return threadView
        }
        let view = ChatThreadBadgeView()
        view.isHidden = true
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleThreadTap)))
        if let blurView {
            contentView.insertSubview(view, belowSubview: blurView)
        } else {
            contentView.insertSubview(view, aboveSubview: bubble)
        }
        threadView = view
        return view
    }
}
