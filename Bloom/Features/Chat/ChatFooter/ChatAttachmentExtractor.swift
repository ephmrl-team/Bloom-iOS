//
//  ChatAttachmentExtractor.swift
//  Bloom
//

import BloomCore
import OSLog
import Photos
import UIKit
import UniformTypeIdentifiers

/// Turns picked photos and camera shots into upload files plus their local preview.
@MainActor
enum ChatAttachmentExtractor {
    struct Prepared {
        let fileURL: URL
        let name: String
        let mimeType: String
        let kind: String
        let size: Int64
        let width: Int?
        let height: Int?
        let durationMs: Int64?
        let thumbhash: String?
        let preview: UIImage
    }

    static func prepare(asset: PHAsset) async -> Prepared? {
        switch asset.mediaType {
        case .image:
            return await prepareImage(asset: asset)
        case .video:
            return await prepareVideo(asset: asset)
        default:
            return nil
        }
    }

    static func prepare(cameraImage: UIImage) -> Prepared? {
        guard let cgImage = cameraImage.cgImage,
              let data = cameraImage.jpegData(compressionQuality: 0.9)
        else { return nil }
        let orientation = cameraImage.imageOrientation
        let swaps = orientation == .left || orientation == .leftMirrored
            || orientation == .right || orientation == .rightMirrored
        let width = swaps ? cgImage.height : cgImage.width
        let height = swaps ? cgImage.width : cgImage.height
        let name = "photo-\(Int(Date().timeIntervalSince1970)).jpg"
        guard let url = write(data, ext: "jpg") else { return nil }
        return Prepared(
            fileURL: url,
            name: name,
            mimeType: "image/jpeg",
            kind: "image",
            size: Int64(data.count),
            width: width,
            height: height,
            durationMs: nil,
            thumbhash: ChatAttachmentThumbhash.make(cgImage: cgImage, orientation: orientation),
            preview: cameraImage
        )
    }

    private static func prepareImage(asset: PHAsset) async -> Prepared? {
        guard let data = await imageData(for: asset) else { return nil }
        let resource = photoResource(for: asset)
        let uti = resource?.uniformTypeIdentifier
        let type = uti.flatMap { UTType($0) }
        let mimeType = type?.preferredMIMEType ?? "image/jpeg"
        let ext = type?.preferredFilenameExtension ?? "jpg"
        let name = fileName(resource?.originalFilename, fallback: "photo-\(UUID().uuidString)", ext: ext)
        guard let cgImage = AvatarImageDecoder.decode(data, maxPixelSize: 1024),
              let url = write(data, ext: ext)
        else { return nil }
        return Prepared(
            fileURL: url,
            name: name,
            mimeType: mimeType,
            kind: "image",
            size: Int64(data.count),
            width: cgImage.width,
            height: cgImage.height,
            durationMs: nil,
            thumbhash: ChatAttachmentThumbhash.make(cgImage: cgImage),
            preview: UIImage(cgImage: cgImage)
        )
    }

    private static func imageData(for asset: PHAsset) async -> Data? {
        let manager = PHImageManager.default()
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.version = .current
        let gate = PhotoRequestGate<Data>(manager: manager)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                gate.setContinuation(continuation)
                let requestID = manager.requestImageDataAndOrientation(
                    for: asset,
                    options: options
                ) { data, _, _, _ in
                    gate.finish(data)
                }
                gate.setRequestID(requestID)
            }
        } onCancel: {
            gate.cancel()
        }
    }

    private static func photoResource(for asset: PHAsset) -> PHAssetResource? {
        let resources = PHAssetResource.assetResources(for: asset)
        return resources.first { $0.type == .photo || $0.type == .fullSizePhoto } ?? resources.first
    }

    static func fileName(_ original: String?, fallback: String, ext: String) -> String {
        let base = (original ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty else { return "\(fallback).\(ext)" }
        return base.contains(".") ? base : "\(base).\(ext)"
    }

    static func write(_ data: Data, ext: String) -> URL? {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChatAttachments", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("\(UUID().uuidString).\(ext)")
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            Logger.bloom.error("chat attachment write failed: \(error, privacy: .private)")
            return nil
        }
    }

    static func fileSize(at url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }
}
