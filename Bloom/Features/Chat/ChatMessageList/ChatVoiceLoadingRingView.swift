//
//  ChatVoiceLoadingRingView.swift
//  Bloom
//

import UIKit

/// Rounded spinner ring shown inside a voice play button while the attachment loads.
final class ChatVoiceLoadingRingView: UIView {
    private let trackLayer = CAShapeLayer()
    private let arcLayer = CAShapeLayer()
    private var isSpinning = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
        isHidden = true
        for shape in [trackLayer, arcLayer] {
            shape.fillColor = UIColor.clear.cgColor
            shape.lineWidth = 3
            shape.lineCap = .round
            layer.addSublayer(shape)
        }
        arcLayer.strokeEnd = 0.35
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        applyTint()
    }

    func setTint(_ color: UIColor) {
        tintColor = color
        applyTint()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = max(0, min(bounds.width, bounds.height) / 2 - 1.5)
        let path = UIBezierPath(
            arcCenter: center,
            radius: radius,
            startAngle: -.pi / 2,
            endAngle: 1.5 * .pi,
            clockwise: true
        ).cgPath
        trackLayer.frame = bounds
        arcLayer.frame = bounds
        trackLayer.path = path
        arcLayer.path = path
    }

    func setAnimating(_ animating: Bool) {
        isHidden = !animating
        guard animating else {
            stopSpin()
            return
        }
        startSpin()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            stopSpin()
        } else if isSpinning {
            startSpin()
        }
    }

    private func applyTint() {
        trackLayer.strokeColor = tintColor.withAlphaComponent(0.25).cgColor
        arcLayer.strokeColor = tintColor.cgColor
    }

    private func startSpin() {
        guard !UIAccessibility.isReduceMotionEnabled, arcLayer.animation(forKey: "spin") == nil else { return }
        isSpinning = true
        let rotation = CABasicAnimation(keyPath: "transform.rotation.z")
        rotation.fromValue = 0
        rotation.toValue = 2 * Double.pi
        rotation.duration = 0.9
        rotation.repeatCount = .infinity
        rotation.isRemovedOnCompletion = false
        arcLayer.add(rotation, forKey: "spin")
    }

    private func stopSpin() {
        isSpinning = false
        arcLayer.removeAnimation(forKey: "spin")
    }
}
