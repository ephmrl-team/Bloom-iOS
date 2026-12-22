//
//  CameraPreviewView.swift
//  Bloom
//

@preconcurrency import AVFoundation
import SwiftUI
import UIKit

/// UIKit camera tile: shows the live front-camera preview when authorized, otherwise the camera icon.
@MainActor
final class CameraPreviewView: UIView {
    private let previewView = CameraPreviewLayerView()
    private let fallbackStack = UIStackView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private var status = AVCaptureDevice.authorizationStatus(for: .video)
    private var isActive = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Theme.colors.secondaryBackground)
        previewView.translatesAutoresizingMaskIntoConstraints = false
        previewView.isHidden = true
        addSubview(previewView)
        configureFallback()
        NSLayoutConstraint.activate([
            previewView.leadingAnchor.constraint(equalTo: leadingAnchor),
            previewView.trailingAnchor.constraint(equalTo: trailingAnchor),
            previewView.topAnchor.constraint(equalTo: topAnchor),
            previewView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            deactivate()
        } else {
            activate()
        }
    }

    private func configureFallback() {
        let configuration = UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold)
        iconView.image = UIImage(systemName: "camera.fill", withConfiguration: configuration)
        iconView.contentMode = .scaleAspectFit
        iconView.tintColor = UIColor(Theme.colors.text)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 44),
            iconView.heightAnchor.constraint(equalToConstant: 44),
        ])
        titleLabel.text = String(localized: "Camera")
        titleLabel.font = .rounded(size: 13, weight: .medium)
        titleLabel.textColor = UIColor(Theme.colors.text)
        titleLabel.textAlignment = .center
        fallbackStack.axis = .vertical
        fallbackStack.alignment = .center
        fallbackStack.spacing = Theme.spacing.xs
        fallbackStack.translatesAutoresizingMaskIntoConstraints = false
        fallbackStack.addArrangedSubview(iconView)
        fallbackStack.addArrangedSubview(titleLabel)
        addSubview(fallbackStack)
        NSLayoutConstraint.activate([
            fallbackStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            fallbackStack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    private func activate() {
        guard !isActive else { return }
        isActive = true
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            showFallback()
            return
        }
        switch status {
        case .authorized:
            showPreview()
        case .notDetermined:
            Task { [weak self] in
                let granted = await Self.requestAccess()
                guard let self, self.window != nil else { return }
                self.status = granted ? .authorized : .denied
                if granted {
                    self.showPreview()
                } else {
                    self.showFallback()
                }
            }
        default:
            showFallback()
        }
    }

    private static func requestAccess() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .video) { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    private func deactivate() {
        guard isActive else { return }
        isActive = false
        CameraPreviewSession.shared.stop()
    }

    private func showPreview() {
        guard let previewLayer = previewView.previewLayer else {
            showFallback()
            return
        }
        fallbackStack.isHidden = true
        previewView.isHidden = false
        previewLayer.session = CameraPreviewSession.shared.session
        previewLayer.videoGravity = .resizeAspectFill
        CameraPreviewSession.shared.start()
    }

    private func showFallback() {
        previewView.isHidden = true
        fallbackStack.isHidden = false
    }

    func detachPreview() {
        previewView.previewLayer?.session = nil
    }

    func attachPreviewIfAuthorized() {
        guard status == .authorized, UIImagePickerController.isSourceTypeAvailable(.camera) else { return }
        showPreview()
    }
}

final class CameraPreviewLayerView: UIView {
    override static var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer? {
        layer as? AVCaptureVideoPreviewLayer
    }
}
