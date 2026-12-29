//
//  QRCodeCameraSession.swift
//  Bloom
//

@preconcurrency import AVFoundation
import QuartzCore

/// Shared back-camera session for the QR page: 60 fps preview and QR metadata output.
final nonisolated class QRCodeCameraSession: @unchecked Sendable {
    static let shared = QRCodeCameraSession()
    let session = AVCaptureSession()

    private let queue = DispatchQueue(label: "pw.ephmrl.bloom.qr-camera")
    private let metadataQueue = DispatchQueue(
        label: "pw.ephmrl.bloom.qr-metadata",
        qos: .userInitiated
    )
    private let metadataDelegate = QRCodeMetadataDelegate()
    private var isConfigured = false
    private var stopGeneration = 0

    func setHandler(_ handler: (@MainActor @Sendable (QRCodeScanUpdate) -> Void)?) {
        metadataDelegate.setHandler(handler)
    }

    func start() {
        queue.async { [self] in
            stopGeneration += 1
            configureIfNeeded()
            if !session.isRunning {
                session.startRunning()
            }
        }
    }

    func stop() {
        queue.async { [self] in
            stopGeneration += 1
            let generation = stopGeneration
            // Give a quick reopen a chance to cancel the stop before it blocks the session.
            queue.asyncAfter(deadline: .now() + 0.2) { [self] in
                guard stopGeneration == generation, session.isRunning else { return }
                session.stopRunning()
            }
        }
    }

    private func configureIfNeeded() {
        guard !isConfigured else { return }
        isConfigured = true
        session.beginConfiguration()
        session.sessionPreset = session.canSetSessionPreset(.hd1280x720) ? .hd1280x720 : .high
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video)
        if let device,
           let input = try? AVCaptureDeviceInput(device: device),
           session.canAddInput(input)
        {
            session.addInput(input)
        }
        let metadataOutput = addMetadataOutput()
        session.commitConfiguration()
        configure(metadataOutput)
        if let device {
            configureFrameRate(device)
        }
    }

    private func addMetadataOutput() -> AVCaptureMetadataOutput {
        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output)
            output.setMetadataObjectsDelegate(metadataDelegate, queue: metadataQueue)
        }
        return output
    }

    private func configure(_ output: AVCaptureMetadataOutput) {
        if output.availableMetadataObjectTypes.contains(.qr) {
            output.metadataObjectTypes = [.qr]
        }
        if let connection = output.connection(with: .video),
           connection.isVideoRotationAngleSupported(90)
        {
            connection.videoRotationAngle = 90
        }
    }

    private func configureFrameRate(_ device: AVCaptureDevice) {
        guard let format = best60FPSFormat(for: device),
              (try? device.lockForConfiguration()) != nil
        else { return }
        device.activeFormat = format
        let duration = CMTime(value: 1, timescale: 60)
        device.activeVideoMinFrameDuration = duration
        device.activeVideoMaxFrameDuration = duration
        device.unlockForConfiguration()
    }

    private func best60FPSFormat(for device: AVCaptureDevice) -> AVCaptureDevice.Format? {
        device.formats
            .filter { format in
                format.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 60 }
            }
            .min { lhs, rhs in
                formatScore(lhs) < formatScore(rhs)
            }
    }

    private func formatScore(_ format: AVCaptureDevice.Format) -> Int {
        let dimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        return abs(Int(dimensions.width) - 1280) + abs(Int(dimensions.height) - 720)
    }
}

/// A scanned QR payload and its normalized bounds in the metadata output coordinate space.
struct QRCodeScanUpdate: @unchecked Sendable {
    let value: String
    let rect: CGRect
}

/// Forwards QR detections to the main actor at up to 30 fps so the scanner frame can follow.
final nonisolated class QRCodeMetadataDelegate: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var handler: (@MainActor @Sendable (QRCodeScanUpdate) -> Void)?
    private var lastValue: String?
    private var lastEmit: CFTimeInterval = 0
    private let minInterval = CFTimeInterval(Theme.qrCode.scanFrameInterval)

    func setHandler(_ handler: (@MainActor @Sendable (QRCodeScanUpdate) -> Void)?) {
        lock.lock()
        self.handler = handler
        lock.unlock()
    }

    nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              object.type == .qr,
              let value = object.stringValue
        else { return }
        let update = QRCodeScanUpdate(value: value, rect: object.bounds)
        let now = CACurrentMediaTime()
        lock.lock()
        let valueChanged = value != lastValue
        let due = now - lastEmit >= minInterval
        var handler: (@MainActor @Sendable (QRCodeScanUpdate) -> Void)?
        if valueChanged || due {
            lastValue = value
            lastEmit = now
            handler = self.handler
        }
        lock.unlock()
        guard let handler else { return }
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                handler(update)
            }
        }
    }
}
