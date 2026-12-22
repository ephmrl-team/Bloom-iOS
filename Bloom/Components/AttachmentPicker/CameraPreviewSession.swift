//
//  CameraPreviewSession.swift
//  Bloom
//

@preconcurrency import AVFoundation
import UIKit

/// Shared preview-only capture session for the picker's live camera tile. Configuration and
/// start/stop run on a dedicated queue so opening or closing the sheet never blocks the main thread.
final nonisolated class CameraPreviewSession: @unchecked Sendable {
    static let shared = CameraPreviewSession()
    let session = AVCaptureSession()

    private let queue = DispatchQueue(label: "pw.ephmrl.bloom.camera-preview")
    private var isConfigured = false

    func start() {
        queue.async { [self] in
            configureIfNeeded()
            if !session.isRunning {
                session.startRunning()
            }
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    private func configureIfNeeded() {
        guard !isConfigured else { return }
        session.beginConfiguration()
        session.sessionPreset = .medium
        if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video),
           let input = try? AVCaptureDeviceInput(device: device),
           session.canAddInput(input)
        {
            session.addInput(input)
        }
        session.commitConfiguration()
        isConfigured = true
    }
}
