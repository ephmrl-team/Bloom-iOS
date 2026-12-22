//
//  AttachmentPhotoLibrary+Video.swift
//  Bloom
//

@preconcurrency import AVFoundation
import Photos
import UIKit

extension AttachmentPhotoLibrary {
    func videoPreview(for asset: PHAsset) async -> (asset: AVAsset, frame: UIImage)? {
        guard let videoAsset = await requestAVAsset(for: asset),
              let frame = await firstFrame(of: videoAsset)
        else { return nil }
        return (videoAsset, frame)
    }

    private func requestAVAsset(for asset: PHAsset) async -> AVAsset? {
        let manager = PHImageManager.default()
        let options = PHVideoRequestOptions()
        options.deliveryMode = .automatic
        options.isNetworkAccessAllowed = true
        options.version = .current
        let gate = PhotoRequestGate<AVAsset>(manager: manager)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                gate.setContinuation(continuation)
                let requestID = manager.requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                    gate.finish(avAsset)
                }
                gate.setRequestID(requestID)
            }
        } onCancel: {
            gate.cancel()
        }
    }

    private func firstFrame(of asset: AVAsset) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = CGSize(width: 2048, height: 2048)
        return await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: .zero) { [generator] cgImage, _, _ in
                _ = generator
                continuation.resume(returning: cgImage.map { UIImage(cgImage: $0) })
            }
        }
    }
}
