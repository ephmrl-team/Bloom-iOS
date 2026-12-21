//
//  ProfileBackgroundView.swift
//  Bloom
//

import Blobs
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// The same avatar the header shows, stretched over the whole screen and blurred, so the backdrop
/// belongs to the person instead of being a plain tint. The blur is baked once per avatar and cached,
/// so scrolling never pays for a live full-screen blur.
struct ProfileBackgroundView: View {
    let source: AvatarSource
    let scrollState: ProfileScrollState

    @State private var blurredImage: UIImage?

    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 12
        return cache
    }()

    private nonisolated static let ciContext = CIContext()

    /// A quarter of a 3x Retina screen: crisp enough for a uniform 18 pt blur, ~55x cheaper to blur.
    private nonisolated static let sourceSize = CGSize(width: 180, height: 180)

    init(source: AvatarSource, scrollState: ProfileScrollState) {
        self.source = source
        self.scrollState = scrollState
        _blurredImage = State(
            initialValue: Self.cache.object(forKey: Self.cacheKey(source) as NSString)
        )
    }

    var body: some View {
        Theme.colors.profileBackground
            .overlay {
                if let blurredImage {
                    Image(uiImage: blurredImage)
                        .resizable()
                        .scaledToFill()
                }
            }
            .overlay {
                LinearGradient(
                    colors: [
                        Theme.colors.profileBackground.opacity(
                            scrollState.isToolbarBlurVisible ? 1 : 0.6
                        ),
                        Theme.colors.profileBackground,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .animation(
                    ProfileScrollState.toolbarBlurAnimation,
                    value: scrollState.isToolbarBlurVisible
                )
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: cacheKey) { await bake() }
    }

    private var cacheKey: String {
        Self.cacheKey(source)
    }

    private nonisolated static func cacheKey(_ source: AvatarSource) -> String {
        "\(source.id)|\(source.name)|\(source.seed)|\(source.image ?? "")|\(source.thumbhash ?? "")"
    }

    private func bake() async {
        if let cached = Self.cache.object(forKey: cacheKey as NSString) {
            blurredImage = cached
            return
        }
        guard let source = await sourceImage(), !Task.isCancelled else { return }
        let blurred = await Task.detached(priority: .userInitiated) {
            Self.blurred(source)
        }.value
        guard let blurred, !Task.isCancelled else { return }
        Self.cache.setObject(blurred, forKey: cacheKey as NSString)
        blurredImage = blurred
    }

    private func sourceImage() async -> CGImage? {
        if let image = source.image, !image.isEmpty,
           let loaded = await AvatarImageStore.shared.load(identifier: image, targetSize: 180, scale: 1),
           let cgImage = loaded.cgImage
        {
            return cgImage
        }
        if let placeholder = await AvatarImageStore.shared.placeholder(for: source.thumbhash),
           let cgImage = placeholder.cgImage
        {
            return cgImage
        }
        let blobSeed = source.blobSeed
        return await Task.detached(priority: .utility) {
            Self.blobImage(seed: blobSeed)
        }.value
    }

    private nonisolated static func blobImage(seed: String) -> CGImage? {
        BlobRenderer.makeImage(
            spec: BlobSpec(seed: seed),
            config: BlobConfig(container: .rectangle),
            size: sourceSize,
            scale: 1
        )
    }

    /// Clamped first so the edges extend instead of darkening, cropped back so the image stays finite.
    private nonisolated static func blurred(_ image: CGImage) -> UIImage? {
        let input = CIImage(cgImage: image)
        let filter = CIFilter.gaussianBlur()
        filter.inputImage = input.clampedToExtent()
        filter.radius = 18
        guard let output = filter.outputImage?.cropped(to: input.extent),
              let cgImage = ciContext.createCGImage(output, from: input.extent)
        else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
