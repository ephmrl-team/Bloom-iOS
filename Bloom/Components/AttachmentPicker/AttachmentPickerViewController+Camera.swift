//
//  AttachmentPickerViewController+Camera.swift
//  Bloom
//

@preconcurrency import AVFoundation
import UIKit

extension AttachmentPickerViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func handleCameraTap() {
        guard activeOverlay == nil, !isPresentingCamera,
              UIImagePickerController.isSourceTypeAvailable(.camera)
        else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            presentNativeCamera()
        case .notDetermined:
            Task { [weak self] in
                let granted = await Self.requestCameraAccess()
                if granted {
                    self?.presentNativeCamera()
                }
            }
        default:
            break
        }
    }

    private static func requestCameraAccess() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .video) { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    private func presentNativeCamera() {
        guard activeOverlay == nil, !isPresentingCamera else { return }
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        if UIImagePickerController.isCameraDeviceAvailable(.front) {
            picker.cameraDevice = .front
        }
        picker.allowsEditing = false
        picker.delegate = self
        isPresentingCamera = true
        detachCameraCell()
        present(picker, animated: true)
    }

    func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
        let image = info[.originalImage] as? UIImage
        picker.dismiss(animated: true) { [weak self] in
            guard let self else { return }
            self.isPresentingCamera = false
            self.attachCameraCell()
            if let image {
                self.callbacks.onCameraImage(image)
            }
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true) { [weak self] in
            self?.isPresentingCamera = false
            self?.attachCameraCell()
        }
    }

    func detachCameraCell() {
        let indexPath = IndexPath(item: 0, section: 0)
        (collectionView.cellForItem(at: indexPath) as? AttachmentCameraCell)?.detachPreview()
        CameraPreviewSession.shared.stop()
    }

    func attachCameraCell() {
        let indexPath = IndexPath(item: 0, section: 0)
        if let cell = collectionView.cellForItem(at: indexPath) as? AttachmentCameraCell {
            cell.attachPreview()
        } else {
            CameraPreviewSession.shared.stop()
        }
    }
}
