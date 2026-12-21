//
//  ChatListBlurOverlayView.swift
//  Bloom
//

import BlurUIKit
import SwiftUI
import UIKit

/// The chat list's top variable blur, driven directly by the table's scroll offset.
final class ChatListBlurOverlayView: UIView {
    private struct ColorComponents {
        let red: CGFloat
        let green: CGFloat
        let blue: CGFloat
        let alpha: CGFloat
    }

    private let fillView = UIView()
    private let blurView = BlurUIKit.VariableBlurView(frame: .zero)
    private var backgroundComponents: ColorComponents?
    private var secondaryComponents: ColorComponents?
    private var lastTint: UIColor?
    private var lastTintProgress: CGFloat = .nan
    private var lastFillFrame: CGRect = .null
    private var lastBlurFrame: CGRect = .null

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        fillView.isHidden = true
        fillView.isUserInteractionEnabled = false
        addSubview(fillView)
        blurView.direction = .down
        blurView.maximumBlurRadius = Bloom.VariableBlurView.maximumBlurRadius
        blurView.dimmingClearExtension = Bloom.VariableBlurView.dimmingClearExtension
        blurView.dimmingAlpha = Bloom.VariableBlurView.dimmingAlpha
        blurView.isUserInteractionEnabled = false
        addSubview(blurView)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func setColors(background: UIColor, secondary: UIColor) {
        backgroundComponents = Self.components(of: background)
        secondaryComponents = Self.components(of: secondary)
        lastTint = nil
        lastTintProgress = .nan
    }

    func update(topInset: CGFloat, fill: CGFloat, tintProgress: CGFloat) {
        let tint = resolvedTint(fraction: tintProgress)
        let width = bounds.width

        fillView.isHidden = fill <= 0
        if fill > 0 {
            let frame = CGRect(x: 0, y: 0, width: width, height: topInset + fill)
            if frame != lastFillFrame {
                fillView.frame = frame
                lastFillFrame = frame
            }
            if !(fillView.backgroundColor?.isEqual(tint) ?? false) {
                fillView.backgroundColor = tint
            }
        }

        let blurFrame = CGRect(x: 0, y: 0, width: width, height: topInset + Bloom.VariableBlurView.overlap)
        if blurFrame != lastBlurFrame {
            blurView.frame = blurFrame
            lastBlurFrame = blurFrame
        }
        guard lastTintProgress != tintProgress || lastTint == nil else { return }
        lastTintProgress = tintProgress
        guard lastTint != tint else { return }
        lastTint = tint
        blurView.dimmingTintColor = tint
    }

    private func resolvedTint(fraction: CGFloat) -> UIColor {
        guard let backgroundComponents, let secondaryComponents else {
            return .clear
        }
        let amount = min(max(fraction, 0), 1)
        return UIColor(
            red: backgroundComponents.red + (secondaryComponents.red - backgroundComponents.red) * amount,
            green: backgroundComponents.green + (secondaryComponents.green - backgroundComponents.green) * amount,
            blue: backgroundComponents.blue + (secondaryComponents.blue - backgroundComponents.blue) * amount,
            alpha: backgroundComponents.alpha + (secondaryComponents.alpha - backgroundComponents.alpha) * amount
        )
    }

    private static func components(of color: UIColor) -> ColorComponents? {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        return ColorComponents(red: red, green: green, blue: blue, alpha: alpha)
    }
}
