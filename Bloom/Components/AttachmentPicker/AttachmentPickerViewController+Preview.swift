//
//  AttachmentPickerViewController+Preview.swift
//  Bloom
//

import Photos
import UIKit

extension AttachmentPickerViewController {
    @objc func handlePhotoLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, activeOverlay == nil, !isPresentingCamera else { return }
        let point = recognizer.location(in: collectionView)
        guard let indexPath = collectionView.indexPathForItem(at: point),
              indexPath.item >= prefixCount,
              let asset = library.asset(at: indexPath.item - prefixCount)
        else { return }
        previewTask?.cancel()
        previewTask = Task { [weak self] in
            guard let self else { return }
            let media = await loadPreviewMedia(for: asset)
            guard !Task.isCancelled, let media else { return }
            presentPreview(media: media, indexPath: indexPath)
        }
    }

    private func loadPreviewMedia(for asset: PHAsset) async -> PhotoPreviewOverlayView.Media? {
        switch asset.mediaType {
        case .video:
            guard let preview = await library.videoPreview(for: asset) else { return nil }
            return .video(asset: preview.asset, frame: preview.frame)
        default:
            guard let data = await library.imageData(for: asset),
                  let image = UIImage(data: data)
            else { return nil }
            return .photo(image)
        }
    }

    private func presentPreview(media: PhotoPreviewOverlayView.Media, indexPath: IndexPath) {
        guard activeOverlay == nil, let window = view.window else { return }
        hideSourceCell(at: indexPath)
        let source = sourceFrame(for: indexPath, in: window)
        let overlay = PhotoPreviewOverlayView(
            frame: window.bounds,
            media: media,
            sourceFrame: source
        ) { [weak self] in
            self?.cellFrameInWindow(for: indexPath)
        }
        overlay.onDismiss = { [weak self, weak overlay] in
            if self?.activeOverlay === overlay {
                self?.activeOverlay = nil
            }
            self?.restoreHiddenSourceCell()
        }
        let haptic = UIImpactFeedbackGenerator(style: .heavy)
        haptic.prepare()
        haptic.impactOccurred(intensity: 1)
        window.addSubview(overlay)
        activeOverlay = overlay
        overlay.present()
    }

    func presentAvatarCrop(image: UIImage, indexPath: IndexPath) {
        guard activeOverlay == nil, let window = view.window else {
            callbacks.onPhotoData(image.jpegData(compressionQuality: 0.95) ?? Data())
            return
        }
        hideSourceCell(at: indexPath)
        let source = sourceFrame(for: indexPath, in: window)
        let overlay = AvatarCropOverlayView(frame: window.bounds, image: image, sourceFrame: source)
        configureCropCallbacks(overlay, indexPath: indexPath)
        window.addSubview(overlay)
        activeOverlay = overlay
        overlay.present()
    }

    private func configureCropCallbacks(_ overlay: AvatarCropOverlayView, indexPath: IndexPath) {
        overlay.sourceFrameProvider = { [weak self] in
            self?.cellFrameInWindow(for: indexPath)
        }
        overlay.onCancel = { [weak self, weak overlay] in
            if self?.activeOverlay === overlay {
                self?.activeOverlay = nil
            }
            self?.restoreHiddenSourceCell()
        }
        overlay.onComplete = { [weak self, weak overlay] data in
            if self?.activeOverlay === overlay {
                self?.activeOverlay = nil
            }
            self?.restoreHiddenSourceCell()
            self?.callbacks.onPhotoData(data)
        }
    }

    private func hideSourceCell(at indexPath: IndexPath) {
        restoreHiddenSourceCell()
        hiddenSourceIndexPath = indexPath
        collectionView.cellForItem(at: indexPath)?.isHidden = true
    }

    func restoreHiddenSourceCell() {
        if let indexPath = hiddenSourceIndexPath {
            collectionView.cellForItem(at: indexPath)?.isHidden = false
        }
        hiddenSourceIndexPath = nil
    }

    private func sourceFrame(for indexPath: IndexPath, in window: UIWindow) -> CGRect {
        cellFrameInWindow(for: indexPath) ?? CGRect(
            x: window.bounds.midX,
            y: window.bounds.midY,
            width: 1,
            height: 1
        )
    }

    func cellFrameInWindow(for indexPath: IndexPath) -> CGRect? {
        guard let window = view.window, let cell = collectionView.cellForItem(at: indexPath) else {
            return nil
        }
        let frame = cell.convert(cell.bounds, to: window)
        return window.bounds.intersects(frame) ? frame : nil
    }
}
