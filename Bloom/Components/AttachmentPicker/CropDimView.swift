//
//  CropDimView.swift
//  Bloom
//

import UIKit

/// Darkens everything outside the rounded crop window while leaving the window at normal brightness.
final class CropDimView: UIView {
    var holeRect: CGRect = .zero {
        didSet {
            guard holeRect != oldValue else { return }
            setNeedsDisplay()
        }
    }

    var holeCornerRadius: CGFloat = 0 {
        didSet {
            guard holeCornerRadius != oldValue else { return }
            setNeedsDisplay()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        context.setFillColor(UIColor.black.withAlphaComponent(0.55).cgColor)
        context.fill(bounds)
        let hole = UIBezierPath(roundedRect: holeRect, cornerRadius: holeCornerRadius)
        context.setBlendMode(.clear)
        hole.fill()
    }
}
