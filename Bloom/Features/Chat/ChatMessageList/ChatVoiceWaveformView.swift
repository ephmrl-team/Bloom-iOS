//
//  ChatVoiceWaveformView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Draws the stored waveform of a voice message, filling it left to right as it plays.
final class ChatVoiceWaveformView: UIView {
    private static let progressDuration: TimeInterval = 0.12

    private let barWidth: CGFloat = 2
    private let barSpacing: CGFloat = 2
    private let minBarHeight: CGFloat = 3
    private let maxBarHeight: CGFloat = 22
    private var samples: [CGFloat] = []
    private var baseColor = UIColor(Theme.colors.secondaryText).withAlphaComponent(0.45)
    private var playedColor = UIColor(Theme.colors.text)
    private var isConfiguring = false
    private var displayedProgress: Double = 0
    private var animationFrom: Double = 0
    private var animationTarget: Double = 0
    private var animationStart: CFTimeInterval = 0
    private var displayLink: CADisplayLink?
    private var isScrubbing = false
    var onSeek: ((Double) -> Void)?

    var progress: Double = 0 {
        didSet {
            guard !isConfiguring, !isScrubbing, progress != oldValue else { return }
            animateProgress(to: progress)
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: ChatVoiceWaveformView, _) in
            view.setNeedsDisplay()
        }
        isUserInteractionEnabled = true
        isMultipleTouchEnabled = false
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window == nil else { return }
        stopProgressAnimation()
    }

    func configure(waveform: Data?, isOutgoing: Bool, accent: AppAccent) {
        isScrubbing = false
        samples = Self.normalized(waveform)
        if isOutgoing {
            let content = accent.uiContentColor
            baseColor = content.withAlphaComponent(0.4)
            playedColor = content
        } else {
            baseColor = UIColor(Theme.colors.secondaryText).withAlphaComponent(0.45)
            playedColor = UIColor(Theme.colors.text)
        }
        stopProgressAnimation()
        isConfiguring = true
        progress = 0
        isConfiguring = false
        displayedProgress = 0
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        let bounds = bounds
        let count = max(1, Int((bounds.width + barSpacing) / (barWidth + barSpacing)))
        let values = Self.resample(samples, to: count)
        let step = count > 1 ? (bounds.width - barWidth) / CGFloat(count - 1) : 0
        let centerY = bounds.midY
        let base = baseColor.resolvedColor(with: traitCollection)
        let played = playedColor.resolvedColor(with: traitCollection)
        let position = displayedProgress * Double(count)
        for (index, value) in values.enumerated() {
            let height = max(minBarHeight, value * maxBarHeight)
            let barRect = CGRect(
                x: CGFloat(index) * step,
                y: centerY - height / 2,
                width: barWidth,
                height: height
            )
            let path = UIBezierPath(roundedRect: barRect, cornerRadius: barWidth / 2)
            base.setFill()
            path.fill()
            let fraction = min(max(position - Double(index), 0), 1)
            if fraction > 0 {
                played.setFill()
                path.fill(with: .normal, alpha: CGFloat(fraction))
            }
        }
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            isScrubbing = true
            stopProgressAnimation()
            updateScrub(at: gesture.location(in: self))
        case .changed:
            updateScrub(at: gesture.location(in: self))
        case .ended:
            let value = scrubValue(at: gesture.location(in: self))
            finishScrub(value, seek: true)
        case .cancelled, .failed:
            isScrubbing = false
            setNeedsDisplay()
        default:
            break
        }
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let value = scrubValue(at: gesture.location(in: self))
        stopProgressAnimation()
        isScrubbing = true
        displayedProgress = value
        finishScrub(value, seek: true)
    }

    private func updateScrub(at point: CGPoint) {
        displayedProgress = scrubValue(at: point)
        setNeedsDisplay()
    }

    private func finishScrub(_ value: Double, seek: Bool) {
        isScrubbing = false
        displayedProgress = value
        setNeedsDisplay()
        if seek {
            onSeek?(value)
        }
    }

    private func scrubValue(at point: CGPoint) -> Double {
        guard bounds.width > 0 else { return 0 }
        return min(max(Double(point.x / bounds.width), 0), 1)
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: self)
        return abs(velocity.x) > abs(velocity.y)
    }

    private func animateProgress(to target: Double) {
        stopProgressAnimation()
        guard !UIAccessibility.isReduceMotionEnabled else {
            displayedProgress = target
            setNeedsDisplay()
            return
        }
        guard target != displayedProgress else { return }
        animationFrom = displayedProgress
        animationTarget = target
        animationStart = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(stepProgress))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func stepProgress() {
        let elapsed = CACurrentMediaTime() - animationStart
        let raw = min(max(elapsed / Self.progressDuration, 0), 1)
        let eased = raw * raw * (3 - 2 * raw)
        displayedProgress = animationFrom + (animationTarget - animationFrom) * eased
        setNeedsDisplay()
        if raw >= 1 {
            displayedProgress = animationTarget
            stopProgressAnimation()
            setNeedsDisplay()
        }
    }

    private func stopProgressAnimation() {
        displayLink?.invalidate()
        displayLink = nil
    }

    private static func normalized(_ data: Data?) -> [CGFloat] {
        guard let data, !data.isEmpty else {
            return Array(repeating: 0.35, count: 32)
        }
        return data.map { CGFloat($0) / 255 }
    }

    private static func resample(_ samples: [CGFloat], to count: Int) -> [CGFloat] {
        guard count > 0 else { return [] }
        guard !samples.isEmpty else {
            return Array(repeating: 0.35, count: count)
        }
        guard samples.count >= count else {
            return (0 ..< count).map { index in
                let position = (Double(index) + 0.5) * Double(samples.count) / Double(count)
                return samples[min(samples.count - 1, Int(position))]
            }
        }
        return (0 ..< count).map { index in
            let start = index * samples.count / count
            let end = min(samples.count, max(start + 1, (index + 1) * samples.count / count))
            let sum = samples[start ..< end].reduce(CGFloat.zero, +)
            return sum / CGFloat(end - start)
        }
    }
}
