//
//  AttachmentPhotoLibrary.swift
//  Bloom
//

import Photos
import UIKit

/// Photo-library access for the UIKit attachment picker: lazy `PHFetchResult` paging, thumbnail
/// caching, PhotoKit prefetching and full-size data requests. Everything runs on the main actor;
/// PhotoKit does the decoding and network work on its own queues.
@MainActor
final class AttachmentPhotoLibrary {
    private let manager = PHCachingImageManager()
    private let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 400
        cache.totalCostLimit = 128 * 1024 * 1024
        return cache
    }()

    private let thumbnailOptions: PHImageRequestOptions = {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        options.version = .current
        return options
    }()

    private let dataOptions: PHImageRequestOptions = {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.version = .current
        return options
    }()

    private var fetchResult: PHFetchResult<PHAsset>?
    private var highQuality = Set<String>()
    private var highQualityOrder: [String] = []
    private let highQualityLimit = 800
    private var prefetchedRange: Range<Int>?
    private var prefetchedSize: CGSize = .zero

    var assetCount: Int {
        fetchResult?.count ?? 0
    }

    func prepare() async -> PHAuthorizationStatus {
        var status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if status == .notDetermined {
            status = await withCheckedContinuation { continuation in
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                    continuation.resume(returning: status)
                }
            }
        }
        guard status == .authorized || status == .limited else { return status }
        stopPrefetching()
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchResult = PHAsset.fetchAssets(with: .image, options: options)
        return status
    }

    func asset(at index: Int) -> PHAsset? {
        guard let result = fetchResult, index >= 0, index < result.count else { return nil }
        return result.object(at: index)
    }

    func cachedImage(for asset: PHAsset) -> UIImage? {
        cache.object(forKey: asset.localIdentifier as NSString)
    }

    func isHighQualityCached(for asset: PHAsset) -> Bool {
        highQuality.contains(asset.localIdentifier) && cachedImage(for: asset) != nil
    }

    func cache(_ image: UIImage, for asset: PHAsset, isHighQuality: Bool) {
        cache(image, key: asset.localIdentifier, isHighQuality: isHighQuality)
    }

    func requestThumbnail(
        for asset: PHAsset,
        targetSize: CGSize,
        completion: @escaping @MainActor (AttachmentThumbnail) -> Void
    ) -> PHImageRequestID {
        let key = asset.localIdentifier
        return manager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: thumbnailOptions
        ) { [weak self] image, info in
            guard let image else { return }
            let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
            let update = AttachmentThumbnail(image: image, isDegraded: degraded)
            MainActor.assumeIsolated {
                guard let self else { return }
                self.cache(update.image, key: key, isHighQuality: !update.isDegraded)
                completion(update)
            }
        }
    }

    func cancel(_ requestID: PHImageRequestID) {
        manager.cancelImageRequest(requestID)
    }

    func prefetch(range: Range<Int>, targetSize: CGSize) {
        guard let result = fetchResult, result.firstObject != nil, targetSize.width > 0 else { return }
        let upper = min(result.count, range.upperBound)
        let clamped = max(0, range.lowerBound) ..< upper
        guard clamped.lowerBound < clamped.upperBound else { return }
        if clamped == prefetchedRange, targetSize == prefetchedSize {
            return
        }
        if targetSize != prefetchedSize {
            stopPrefetching()
            prefetchedSize = targetSize
        }
        let old = prefetchedRange ?? (0 ..< 0)
        prefetchedRange = clamped
        let leaving = old.filter { !clamped.contains($0) }
        let entering = clamped.filter { !old.contains($0) }
        updateCaching(result: result, leaving: leaving, entering: entering, targetSize: targetSize)
    }

    private func updateCaching(
        result: PHFetchResult<PHAsset>,
        leaving: [Int],
        entering: [Int],
        targetSize: CGSize
    ) {
        if !leaving.isEmpty {
            let assets = leaving.map { result.object(at: $0) }
            manager.stopCachingImages(
                for: assets,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: thumbnailOptions
            )
        }
        if !entering.isEmpty {
            let assets = entering.map { result.object(at: $0) }
            manager.startCachingImages(
                for: assets,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: thumbnailOptions
            )
        }
    }

    func stopPrefetching() {
        guard let result = fetchResult, let range = prefetchedRange else { return }
        let upper = min(result.count, range.upperBound)
        if range.lowerBound < upper {
            let assets = (range.lowerBound ..< upper).map { result.object(at: $0) }
            manager.stopCachingImages(
                for: assets,
                targetSize: prefetchedSize,
                contentMode: .aspectFill,
                options: thumbnailOptions
            )
        }
        prefetchedRange = nil
        prefetchedSize = .zero
    }

    func imageData(for asset: PHAsset) async -> Data? {
        let manager = PHImageManager.default()
        let gate = PhotoRequestGate<Data>(manager: manager)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                gate.setContinuation(continuation)
                let requestID = manager
                    .requestImageDataAndOrientation(for: asset, options: dataOptions) { data, _, _, _ in
                        gate.finish(data)
                    }
                gate.setRequestID(requestID)
            }
        } onCancel: {
            gate.cancel()
        }
    }

    private func cache(_ image: UIImage, key: String, isHighQuality: Bool) {
        if !isHighQuality, highQuality.contains(key) {
            return
        }
        if isHighQuality, highQuality.insert(key).inserted {
            highQualityOrder.append(key)
            if highQualityOrder.count > highQualityLimit {
                highQuality.remove(highQualityOrder.removeFirst())
            }
        }
        let cgImage = image.cgImage
        let imageCost = (cgImage?.bytesPerRow ?? 0) * (cgImage?.height ?? 0)
        let fallbackCost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        cache.setObject(image, forKey: key as NSString, cost: max(imageCost, fallbackCost))
    }
}
