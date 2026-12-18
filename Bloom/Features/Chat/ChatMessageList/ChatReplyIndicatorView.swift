//
//  ChatReplyIndicatorView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Pure UIKit Liquid Glass reply indicator that morphs out of the right screen edge.
final class ChatReplyIndicatorView: UIView {
    private let glassContainer: UIVisualEffectView = {
        let effect = UIGlassContainerEffect()
        effect.spacing = ChatReplySwipeMetrics.containerSpacing
        let view = UIVisualEffectView(effect: effect)
        view.isUserInteractionEnabled = false
        view.clipsToBounds = false
        view.contentView.clipsToBounds = false
        view.contentView.isUserInteractionEnabled = false
        return view
    }()

    private let seedGlass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    private let indicatorGlass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    private let arrowView = ChatReplyArrowView()
    private var accent: AppAccent = .blue
    private var isActive = false
    private var isTriggered = false
    private var progress: CGFloat = 0
    private var centerY: CGFloat = 0
    private var bubbleMaxX: CGFloat = 0
    private var isClearGlass = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = false
        isUserInteractionEnabled = false
        configureViews()
    }

    required init?(coder: NSCoder) {
        nil
    }

    func begin(centerY: CGFloat, bubbleMaxX: CGFloat, accent: AppAccent) {
        self.centerY = centerY
        self.bubbleMaxX = bubbleMaxX
        self.accent = accent
        progress = 0
        isTriggered = false
        isActive = true
        cancelAnimations()
        updateGlassEffects(force: true)
        showGlass()
        layoutGlassElements()
    }

    func update(centerY: CGFloat, bubbleMaxX: CGFloat, progress: CGFloat, triggered: Bool) {
        guard isActive else { return }
        self.centerY = centerY
        self.bubbleMaxX = bubbleMaxX
        self.progress = progress
        if triggered != isTriggered {
            isTriggered = triggered
            applyIndicatorEffect(animated: true)
        }
        layoutGlassElements()
    }

    func end() {
        guard isActive else { return }
        isActive = false
        isTriggered = false
        progress = 0
        if UIAccessibility.isReduceMotionEnabled {
            fadeOut()
        } else {
            returnToSeed()
        }
    }

    private func fadeOut() {
        UIView.animate(
            withDuration: ChatReplySwipeMetrics.reduceMotionDuration,
            delay: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.indicatorGlass.alpha = 0
            self.seedGlass.alpha = 0
        } completion: { _ in
            self.hideGlassIfInactive()
        }
    }

    private func returnToSeed() {
        UIView.animate(
            withDuration: ChatReplySwipeMetrics.settleDuration,
            delay: 0,
            usingSpringWithDamping: 0.82,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.layoutGlassElements()
        } completion: { _ in
            self.hideGlassIfInactive()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard isActive else { return }
        layoutGlassElements()
    }

    private func configureViews() {
        glassContainer.isHidden = true
        addSubview(glassContainer)
        glassContainer.contentView.addSubview(seedGlass)
        glassContainer.contentView.addSubview(indicatorGlass)

        seedGlass.isHidden = true
        seedGlass.isUserInteractionEnabled = false
        seedGlass.clipsToBounds = true
        seedGlass.layer.cornerRadius = ChatReplySwipeMetrics.seedCornerRadius
        seedGlass.layer.cornerCurve = .continuous

        indicatorGlass.isHidden = true
        indicatorGlass.isUserInteractionEnabled = false
        indicatorGlass.clipsToBounds = true
        indicatorGlass.layer.cornerCurve = .continuous
        // Sibling of the glass so the blur halo can extend past the capsule edge.
        glassContainer.contentView.addSubview(arrowView)
    }

    private func updateGlassEffects(force: Bool) {
        let clear = UserDefaults.standard.bool(forKey: ClearGlassSetting.storageKey)
        guard force || clear != isClearGlass else { return }
        isClearGlass = clear
        let style: UIGlassEffect.Style = clear ? .clear : .regular
        let seedEffect = UIGlassEffect(style: style)
        seedEffect.tintColor = .black
        seedGlass.effect = seedEffect
        applyIndicatorEffect(animated: false)
    }

    private func applyIndicatorEffect(animated: Bool) {
        let style: UIGlassEffect.Style = isClearGlass ? .clear : .regular
        let effect = UIGlassEffect(style: style)
        effect.tintColor = ChatReplySwipeMetrics.indicatorTint(isTriggered: isTriggered, accent: accent)
        let arrowTint = ChatReplySwipeMetrics.arrowTint(isTriggered: isTriggered, accent: accent)
        let apply = {
            self.indicatorGlass.effect = effect
            self.arrowView.setTint(arrowTint)
        }
        guard animated, !UIAccessibility.isReduceMotionEnabled else {
            apply()
            return
        }
        UIView.transition(
            with: indicatorGlass,
            duration: ChatReplySwipeMetrics.tintDuration,
            options: [.transitionCrossDissolve, .allowUserInteraction],
            animations: apply
        )
    }

    private var displayedProgress: CGFloat {
        UIAccessibility.isReduceMotionEnabled ? (isActive ? 1 : 0) : progress
    }

    private func showGlass() {
        glassContainer.isHidden = false
        seedGlass.isHidden = false
        indicatorGlass.isHidden = false
        seedGlass.alpha = 1
        indicatorGlass.alpha = 1
    }

    private func hideGlassIfInactive() {
        guard !isActive else { return }
        seedGlass.isHidden = true
        indicatorGlass.isHidden = true
        glassContainer.isHidden = true
    }

    private func cancelAnimations() {
        glassContainer.layer.removeAllAnimations()
        seedGlass.layer.removeAllAnimations()
        indicatorGlass.layer.removeAllAnimations()
        arrowView.layer.removeAllAnimations()
    }

    private func layoutGlassElements() {
        let size = bounds.size
        guard size.width > 0, size.height > 0 else { return }
        let displayed = displayedProgress
        let seedFrame = ChatReplySwipeMetrics.seedFrame(in: size, centerY: centerY)
        let indicatorFrame = ChatReplySwipeMetrics.indicatorFrame(
            in: size,
            centerY: centerY,
            bubbleMaxX: bubbleMaxX,
            progress: displayed
        )
        layoutContainer(seedFrame: seedFrame, indicatorFrame: indicatorFrame)
        layoutArrow(progress: displayed)
    }

    private func layoutContainer(seedFrame: CGRect, indicatorFrame: CGRect) {
        let padding = ChatReplySwipeMetrics.containerSpacing
        let containerFrame = seedFrame.union(indicatorFrame).insetBy(dx: -padding, dy: -padding)
        glassContainer.frame = containerFrame
        let origin = containerFrame.origin
        seedGlass.frame = seedFrame.offsetBy(dx: -origin.x, dy: -origin.y)
        indicatorGlass.frame = indicatorFrame.offsetBy(dx: -origin.x, dy: -origin.y)
        indicatorGlass.layer.cornerRadius = indicatorFrame.width / 2
    }

    private func layoutArrow(progress: CGFloat) {
        let iconSize = ChatReplySwipeMetrics.iconSize
        let center = CGPoint(x: indicatorGlass.frame.midX, y: indicatorGlass.frame.midY)
        arrowView.frame = CGRect(
            x: center.x - iconSize / 2,
            y: center.y - iconSize / 2,
            width: iconSize,
            height: iconSize
        )
        arrowView.apply(progress: ChatReplySwipeMetrics.iconProgress(progress: progress))
    }
}
