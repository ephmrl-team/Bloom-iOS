//
//  PhotoPreviewOverlayView+Blob.swift
//  Bloom
//

import UIKit

extension PhotoPreviewOverlayView {
    func configureBlob() {
        blobContainer.clipsToBounds = true
        blobContainer.frame = CGRect(origin: .zero, size: targetFrame.size)
        addSubview(blobContainer)
    }

    func prepareBlobPresent() {
        blobContainer.frame = CGRect(origin: .zero, size: targetFrame.size)
        blobHost?.beginPreview(in: blobContainer)
        applyBlobFrame(sourceFrame, cornerRadius: sourceCornerRadius)
    }

    func applyBlobFrame(_ frame: CGRect, cornerRadius: CGFloat) {
        let targetSize = targetFrame.size
        let scale = min(frame.width / targetSize.width, frame.height / targetSize.height)
        shadowContainer.bounds = CGRect(origin: .zero, size: targetSize)
        shadowContainer.center = CGPoint(x: frame.midX, y: frame.midY)
        shadowContainer.transform = CGAffineTransform(scaleX: scale, y: scale)
        blobContainer.frame = frame
        blobContainer.layer.cornerRadius = cornerRadius
        blobHost?.layoutPreview(
            renderSize: targetSize,
            scale: scale,
            center: CGPoint(x: frame.width / 2, y: frame.height / 2)
        )
        updateShadowPath(cornerRadius: cornerRadius / max(scale, 0.001))
    }
}
