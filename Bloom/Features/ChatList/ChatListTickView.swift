//
//  ChatListTickView.swift
//  Bloom
//

import UIKit

/// One checkmark tick, matching the SwiftUI template image masked by the status check stroke.
final class ChatListTickView: UIView {
    private enum Metrics {
        static let checkSize: CGFloat = 15
        static let checkStroke: CGFloat = 2.2 * (checkSize / 12)
        static let cutoutStroke: CGFloat = 3.2 * (checkSize / 12)
        static let backOffset: CGFloat = -4
    }

    private let imageView = UIImageView()
    private let strokeMask = CAShapeLayer()
    private let cutoutMask = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        imageView.image = UIImage(named: "checkmark")?.withRenderingMode(.alwaysTemplate)
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)
        strokeMask.fillColor = nil
        strokeMask.strokeColor = UIColor.white.cgColor
        strokeMask.lineWidth = Metrics.checkStroke
        strokeMask.lineCap = .round
        strokeMask.lineJoin = .round
        imageView.layer.mask = strokeMask
        cutoutMask.fillColor = UIColor.white.cgColor
        cutoutMask.fillRule = .evenOdd
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
        let scale = window?.screen.scale ?? traitCollection.displayScale
        strokeMask.contentsScale = scale
        cutoutMask.contentsScale = scale
        strokeMask.frame = imageView.bounds
        strokeMask.path = Self.checkPath(originX: 0)
        cutoutMask.frame = bounds
        cutoutMask.path = Self.cutoutMaskPath()
    }

    func configure(accent: UIColor, drawn: Bool, cutout: Bool, animate: Bool) {
        imageView.tintColor = accent
        strokeMask.removeAnimation(forKey: "strokeEnd")
        strokeMask.strokeEnd = drawn ? 1 : 0
        layer.mask = cutout ? cutoutMask : nil
        guard animate, drawn else { return }
        let animation = CASpringAnimation(keyPath: "strokeEnd")
        animation.fromValue = 0
        animation.toValue = 1
        animation.mass = 1
        animation.stiffness = 438.6
        animation.damping = 41.9
        animation.initialVelocity = 0
        animation.duration = animation.settlingDuration
        strokeMask.add(animation, forKey: "strokeEnd")
        if cutout {
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0
            fade.toValue = 1
            fade.duration = 0.3
            cutoutMask.add(fade, forKey: "opacity")
        }
    }

    private static func checkPath(originX: CGFloat) -> CGPath {
        let rect = CGRect(
            x: originX,
            y: 0,
            width: Metrics.checkSize,
            height: Metrics.checkSize
        )
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.13, y: rect.minY + rect.height * 0.53))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.minY + rect.height * 0.78))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.88, y: rect.minY + rect.height * 0.21))
        return path
    }

    private static func cutoutMaskPath() -> CGPath {
        let rect = CGRect(x: 0, y: 0, width: Metrics.checkSize, height: Metrics.checkSize)
        let backPath = checkPath(originX: Metrics.backOffset)
        let hole = backPath.copy(
            strokingWithWidth: Metrics.cutoutStroke,
            lineCap: .round,
            lineJoin: .round,
            miterLimit: 10
        )
        let path = CGMutablePath()
        path.addRect(rect)
        path.addPath(hole)
        return path
    }
}
