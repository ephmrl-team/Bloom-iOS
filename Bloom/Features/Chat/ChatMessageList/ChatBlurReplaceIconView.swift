//
//  ChatBlurReplaceIconView.swift
//  Bloom
//

import UIKit

/// UIKit equivalent of SwiftUI's `.blurReplace(.downUp)` transition for an icon swap.
final class ChatBlurReplaceIconView: UIView {
    private let outgoingView = UIImageView()
    private let incomingView = UIImageView()
    private var displayedIcon: String
    private var targetIcon: String
    private var transitionFrom = ""
    private var transitionTo = ""
    private var transitionStart: CFTimeInterval = 0
    private var isReduceMotion = false
    private var displayLink: CADisplayLink?

    init(iconName: String, iconSize: CGFloat) {
        displayedIcon = iconName
        targetIcon = iconName
        super.init(frame: .zero)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
        for view in [outgoingView, incomingView] {
            view.contentMode = .center
            view.isHidden = true
            addSubview(view)
        }
        ChatBlurIconRenderer.preload(["play", "pause"])
        showStatic(iconName)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        outgoingView.tintColor = tintColor
        incomingView.tintColor = tintColor
    }

    func setIcon(_ name: String, animated: Bool) {
        guard name != targetIcon else { return }
        if displayLink != nil {
            finishTransition()
        }
        let from = displayedIcon
        targetIcon = name
        guard animated else {
            showStatic(name)
            return
        }
        startTransition(from: from, to: name)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let expanded = bounds.insetBy(dx: -ChatBlurIconRenderer.margin, dy: -ChatBlurIconRenderer.margin)
        outgoingView.frame = expanded
        incomingView.frame = expanded
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window == nil else { return }
        displayLink?.invalidate()
        displayLink = nil
        showStatic(targetIcon)
    }

    private func showStatic(_ name: String) {
        displayLink?.invalidate()
        displayLink = nil
        displayedIcon = name
        targetIcon = name
        outgoingView.isHidden = true
        outgoingView.alpha = 0
        outgoingView.transform = .identity
        incomingView.isHidden = false
        incomingView.image = ChatBlurIconRenderer.levels(for: name)?.first ?? sharpImage(name)
        incomingView.alpha = 1
        incomingView.transform = .identity
    }

    private func startTransition(from: String, to destination: String) {
        transitionFrom = from
        transitionTo = destination
        isReduceMotion = UIAccessibility.isReduceMotionEnabled
        let fromLevels = ChatBlurIconRenderer.levels(for: from) ?? sharpLevels(from)
        let toLevels = ChatBlurIconRenderer.levels(for: destination) ?? sharpLevels(destination)
        guard !fromLevels.isEmpty, !toLevels.isEmpty else {
            showStatic(destination)
            return
        }
        outgoingView.isHidden = false
        outgoingView.image = fromLevels[0]
        outgoingView.alpha = 1
        outgoingView.transform = .identity
        incomingView.isHidden = false
        incomingView.image = isReduceMotion ? toLevels[0] : toLevels[toLevels.count - 1]
        incomingView.alpha = 0
        incomingView.transform = isReduceMotion ? .identity : CGAffineTransform(scaleX: 0.86, y: 0.86)
        transitionStart = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        displayLink = link
        step()
    }

    @objc private func step() {
        let elapsed = CACurrentMediaTime() - transitionStart
        let raw = min(max(elapsed / 0.18, 0), 1)
        let progress = CGFloat(raw * raw * (3 - 2 * raw))
        if isReduceMotion {
            outgoingView.alpha = 1 - progress
            incomingView.alpha = progress
        } else {
            applyFrame(progress)
        }
        if raw >= 1 {
            finishTransition()
        }
    }

    private func applyFrame(_ progress: CGFloat) {
        let fromLevels = ChatBlurIconRenderer.levels(for: transitionFrom) ?? sharpLevels(transitionFrom)
        let toLevels = ChatBlurIconRenderer.levels(for: transitionTo) ?? sharpLevels(transitionTo)
        guard !fromLevels.isEmpty, !toLevels.isEmpty else {
            finishTransition()
            return
        }
        let maxLevel = CGFloat(max(fromLevels.count - 1, 1))
        let outIndex = min(Int((progress * maxLevel).rounded()), fromLevels.count - 1)
        let inIndex = min(Int(((1 - progress) * maxLevel).rounded()), toLevels.count - 1)
        outgoingView.image = fromLevels[outIndex]
        incomingView.image = toLevels[inIndex]
        outgoingView.alpha = 1 - progress
        incomingView.alpha = progress
        let outScale = 1 + (0.86 - 1) * progress
        let inScale = 0.86 + (1 - 0.86) * progress
        outgoingView.transform = CGAffineTransform(scaleX: outScale, y: outScale)
        incomingView.transform = CGAffineTransform(scaleX: inScale, y: inScale)
    }

    private func finishTransition() {
        displayLink?.invalidate()
        displayLink = nil
        showStatic(transitionTo.isEmpty ? targetIcon : transitionTo)
    }

    private func sharpImage(_ name: String) -> UIImage? {
        UIImage(named: name)?.withRenderingMode(.alwaysTemplate)
    }

    private func sharpLevels(_ name: String) -> [UIImage] {
        sharpImage(name).map { [$0] } ?? []
    }
}
