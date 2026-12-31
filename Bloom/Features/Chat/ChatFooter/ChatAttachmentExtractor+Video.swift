//
//  ChatAttachmentExtractor+Video.swift
//  Bloom
//

@preconcurrency import AVFoundation
import BloomCore
import OSLog
import Photos
import UIKit
import UniformTypeIdentifiers

extension ChatAttachmentExtractor {
    static func prepareVideo(asset: PHAsset) async -> Prepared? {
        guard let resource = videoResource(for: asset) else { return nil }
        let target = destination(for: resource)
        guard await write(resource, to: target.url),
              let videoAsset = await requestAVAsset(for: asset),
              let frame = await firstFrame(of: videoAsset)
        else {
            try? FileManager.default.removeItem(at: target.url)
            return nil
        }
        let size = await videoSize(asset: asset, videoAsset: videoAsset)
        return Prepared(
            fileURL: target.url,
            name: target.name,
            mimeType: target.mimeType,
            kind: "video",
            size: fileSize(at: target.url),
            width: size.width,
            height: size.height,
            durationMs: Int64((asset.duration * 1000).rounded()),
            thumbhash: frame.cgImage.flatMap { ChatAttachmentThumbhash.make(cgImage: $0) },
            preview: frame
        )
    }

    private struct Target {
        let url: URL
        let name: String
        let mimeType: String
    }

    private static func destination(for resource: PHAssetResource) -> Target {
        let type = UTType(resource.uniformTypeIdentifier)
        let mimeType = type?.preferredMIMEType ?? "video/quicktime"
        let ext = type?.preferredFilenameExtension ?? "mov"
        let name = fileName(resource.originalFilename, fallback: "video-\(UUID().uuidString)", ext: ext)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChatAttachments", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("\(UUID().uuidString).\(ext)")
        return Target(url: url, name: name, mimeType: mimeType)
    }

    private static func videoResource(for asset: PHAsset) -> PHAssetResource? {
        let resources = PHAssetResource.assetResources(for: asset)
        return resources.first { $0.type == .video || $0.type == .fullSizeVideo } ?? resources.first
    }

    private static func write(_ resource: PHAssetResource, to url: URL) async -> Bool {
        let options = PHAssetResourceRequestOptions()
        options.isNetworkAccessAllowed = true
        return await withCheckedContinuation { continuation in
            PHAssetResourceManager.default().writeData(
                for: resource,
                toFile: url,
                options: options
            ) { error in
                if let error {
                    Logger.bloom.error("chat video export failed: \(error, privacy: .private)")
                }
                continuation.resume(returning: error == nil)
            }
        }
    }

    private static func requestAVAsset(for asset: PHAsset) async -> AVAsset? {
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

    private static func firstFrame(of asset: AVAsset) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = CGSize(width: 1024, height: 1024)
        return await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: .zero) { [generator] cgImage, _, _ in
                _ = generator
                continuation.resume(returning: cgImage.map { UIImage(cgImage: $0) })
            }
        }
    }

    private static func videoSize(asset: PHAsset, videoAsset: AVAsset) async -> (width: Int, height: Int) {
        if let track = try? await videoAsset.loadTracks(withMediaType: .video).first,
           let natural = try? await track.load(.naturalSize),
           let transform = try? await track.load(.preferredTransform)
        {
            let rect = CGRect(origin: .zero, size: natural).applying(transform)
            let width = Int(abs(rect.width).rounded())
            let height = Int(abs(rect.height).rounded())
            if width > 0, height > 0 {
                return (width, height)
            }
        }
        return (asset.pixelWidth, asset.pixelHeight)
    }
}
