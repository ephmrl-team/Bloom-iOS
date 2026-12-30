//
//  ChatRecordingWaveformView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Live animated waveform shown while the peer records a voice message.
final class ChatRecordingWaveformView: UIView {
    var barCount: Int
    var barWidth: CGFloat
    var spacing: CGFloat
    var maxBarHeight: CGFloat
    var color: UIColor {
        didSet { setNeedsDisplay() }
    }

    private var displayLink: CADisplayLink?
    private var wantsAnimation = false
    private var startTime: CFTimeInterval = 0

    init(
        barCount: Int = 15,
        barWidth: CGFloat = 2,
        spacing: CGFloat = 1.5,
        maxBarHeight: CGFloat = 22,
        color: UIColor = UIColor(Theme.colors.secondaryText)
    ) {
        self.barCount = barCount
        self.barWidth = barWidth
        self.spacing = spacing
        self.maxBarHeight = maxBarHeight
        self.color = color
        super.init(frame: .zero)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        isUserInteractionEnabled = false
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            stopLink()
        } else if wantsAnimation {
            startLink()
        }
    }

    func start() {
        wantsAnimation = true
        guard window != nil else {
            setNeedsDisplay()
            return
        }
        startLink()
    }

    func stop() {
        wantsAnimation = false
        stopLink()
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard barCount > 0, bounds.width > 0, bounds.height > 0 else { return }
        let time = UIAccessibility.isReduceMotionEnabled || !wantsAnimation
            ? 0.7
            : CACurrentMediaTime() - startTime
        let total = CGFloat(barCount) * barWidth + CGFloat(barCount - 1) * spacing
        let scale = total > bounds.width ? bounds.width / total : 1
        let width = barWidth * scale
        let gap = spacing * scale
        let startX = (bounds.width - (CGFloat(barCount) * width + CGFloat(barCount - 1) * gap)) / 2
        let resolved = color.resolvedColor(with: traitCollection)
        resolved.setFill()
        for index in 0 ..< barCount {
            let phase = Double(index) * 1.15
            let wave = 0.5 + 0.5 * sin(time * 3.1 + phase + sin(time * 1.7 + phase * 0.6))
            let height = max(3, min(maxBarHeight, bounds.height) * CGFloat(0.28 + 0.72 * wave))
            let rect = CGRect(
                x: startX + CGFloat(index) * (width + gap),
                y: (bounds.height - height) / 2,
                width: width,
                height: height
            )
            UIBezierPath(roundedRect: rect, cornerRadius: width / 2).fill()
        }
    }

    private func startLink() {
        guard displayLink == nil, !UIAccessibility.isReduceMotionEnabled else {
            setNeedsDisplay()
            return
        }
        startTime = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(handleTick))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func handleTick() {
        setNeedsDisplay()
    }
}
