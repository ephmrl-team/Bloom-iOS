//
//  AvatarCropOverlayView.swift
//  Bloom
//

import BlurUIKit
import SwiftUI
import UIKit

/// Full-screen avatar crop overlay: the whole image stays visible, the circular crop window
/// is bright while everything outside it is dimmed, and the glass actions sit in a bottom container.
@MainActor
final class AvatarCropOverlayView: UIView, UIGestureRecognizerDelegate {
    static let cropInset: CGFloat = 28
    static let buttonHeight: CGFloat = 48
    static let buttonAreaHeight: CGFloat = buttonHeight + 2 * cropInset

    var onComplete: ((Data) -> Void)?
    var onCancel: (() -> Void)?
    var sourceFrameProvider: (() -> CGRect?)?

    let backgroundView = UIView()
    let imageView = UIImageView()
    let dimView = CropDimView()
    let topBlurView = BlurUIKit.VariableBlurView(frame: .zero)
    let buttonContainer = UIView()
    let cancelButton = UIButton(type: .system)
    let doneButton = UIButton(type: .system)
    let image: UIImage
    let sourceFrame: CGRect
    var cropFrame: CGRect = .zero
    var baseFrame: CGRect = .zero
    var isInteractive = false
    var isAnimatingOut = false
    var currentScale: CGFloat = 1
    var currentOffset: CGPoint = .zero
    var lastPanTranslation: CGPoint = .zero
    var lastPinchScale: CGFloat = 1
    private var didConfigureImage = false

    init(frame: CGRect, image: UIImage, sourceFrame: CGRect) {
        self.image = image
        self.sourceFrame = sourceFrame
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        backgroundView.frame = bounds
        dimView.frame = bounds
        topBlurView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: safeAreaInsets.top)
        updateCropFrame()
        dimView.holeRect = cropFrame
        dimView.holeCornerRadius = cropFrame.width * 0.5
        layoutButtonContainer()
        if !didConfigureImage {
            didConfigureImage = true
            configureImage()
        }
    }

    private func configure() {
        backgroundColor = .clear
        backgroundView.backgroundColor = .black
        addSubview(backgroundView)
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        addSubview(imageView)
        addSubview(dimView)
        configureTopBlur()
        buttonContainer.backgroundColor = .clear
        addSubview(buttonContainer)
        configureButtons()
        configureGestures()
    }

    private func configureTopBlur() {
        topBlurView.direction = .down
        topBlurView.maximumBlurRadius = Bloom.VariableBlurView.maximumBlurRadius
        topBlurView.dimmingClearExtension = Bloom.VariableBlurView.dimmingClearExtension
        topBlurView.dimmingAlpha = Bloom.VariableBlurView.dimmingAlpha
        topBlurView.dimmingTintColor = .black
        topBlurView.isUserInteractionEnabled = false
        addSubview(topBlurView)
    }

    private func configureButtons() {
        configureButton(
            cancelButton,
            title: String(localized: "Cancel"),
            prominent: false,
            action: #selector(cancelTapped)
        )
        configureButton(
            doneButton,
            title: String(localized: "Done"),
            prominent: true,
            action: #selector(doneTapped)
        )
    }

    private func configureButton(_ button: UIButton, title: String, prominent: Bool, action: Selector) {
        var config = prominent ? UIButton.Configuration.prominentGlass() : UIButton.Configuration.clearGlass()
        config.title = title
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = .rounded(size: 17, weight: .medium)
            return outgoing
        }
        if prominent {
            let accent = AppAccent(rawValue: UserDefaults.standard.string(forKey: AppAccent.storageKey) ?? "")
                ?? .blue
            config.baseForegroundColor = UIColor(accent.contentColor)
            config.baseBackgroundColor = UIColor(accent.color)
        } else {
            config.baseForegroundColor = .white
            config.baseBackgroundColor = UIColor(white: 0.1, alpha: 0.5)
        }
        button.configuration = config
        button.addTarget(self, action: action, for: .touchUpInside)
        buttonContainer.addSubview(button)
    }

    private func configureGestures() {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = self
        addGestureRecognizer(pan)
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.delegate = self
        addGestureRecognizer(pinch)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        guard let touched = touch.view else { return true }
        return touched !== buttonContainer && !touched.isDescendant(of: buttonContainer)
    }

    func gestureRecognizer(
        _: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer
    ) -> Bool {
        true
    }
}
