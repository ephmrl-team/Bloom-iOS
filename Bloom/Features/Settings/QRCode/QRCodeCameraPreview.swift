//
//  QRCodeCameraPreview.swift
//  Bloom
//

@preconcurrency import AVFoundation
import QuartzCore
import SwiftUI
import UIKit

/// Live back-camera backdrop for the QR screen; runs only while the screen is active and
/// reports scanned QR payloads with their screen rectangles.
struct QRCodeCameraPreview: UIViewRepresentable {
    let isActive: Bool
    let onCode: (String, CGRect) -> Void

    func makeUIView(context: Context) -> QRCodeCameraPreviewView {
        let view = QRCodeCameraPreviewView()
        view.onCode = onCode
        return view
    }

    func updateUIView(_ uiView: QRCodeCameraPreviewView, context: Context) {
        uiView.onCode = onCode
        uiView.setActive(isActive)
    }
}

final class QRCodeCameraPreviewView: UIView {
    var onCode: ((String, CGRect) -> Void)?
    private var wantsActive = false
    private var isAttached = false
    private var isRequestingAccess = false

    override static var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    private var previewLayer: AVCaptureVideoPreviewLayer? {
        layer as? AVCaptureVideoPreviewLayer
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        previewLayer?.videoGravity = .resizeAspectFill
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        syncActivation()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        configurePreviewRotation()
    }

    func setActive(_ active: Bool) {
        wantsActive = active
        syncActivation()
    }

    private func syncActivation() {
        guard wantsActive, window != nil else {
            detach()
            return
        }
        guard !isAttached, !isRequestingAccess, UIImagePickerController.isSourceTypeAvailable(.camera) else {
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            attach()
        case .notDetermined:
            isRequestingAccess = true
            Task { [weak self] in
                let granted = await Self.requestAccess()
                guard let self else { return }
                self.isRequestingAccess = false
                guard granted, self.wantsActive, self.window != nil else { return }
                self.attach()
            }
        default:
            break
        }
    }

    private func attach() {
        guard !isAttached else { return }
        isAttached = true
        previewLayer?.session = QRCodeCameraSession.shared.session
        configurePreviewRotation()
        QRCodeCameraSession.shared.setHandler { [weak self] (update: QRCodeScanUpdate) in
            guard let self else { return }
            let rect = self.previewLayer?.layerRectConverted(fromMetadataOutputRect: update.rect) ?? .zero
            self.onCode?(update.value, rect)
        }
        QRCodeCameraSession.shared.start()
    }

    private func detach() {
        guard isAttached else { return }
        isAttached = false
        QRCodeCameraSession.shared.setHandler(nil)
        QRCodeCameraSession.shared.stop()
    }

    private func configurePreviewRotation() {
        guard let connection = previewLayer?.connection,
              connection.isVideoRotationAngleSupported(90)
        else { return }
        connection.videoRotationAngle = 90
    }

    private static func requestAccess() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .video) { granted in
                continuation.resume(returning: granted)
            }
        }
    }
}
