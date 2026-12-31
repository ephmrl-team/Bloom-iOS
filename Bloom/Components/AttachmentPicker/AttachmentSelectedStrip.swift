//
//  AttachmentSelectedStrip.swift
//  Bloom
//

import Photos
import SwiftUI
import UIKit

/// Clear-glass capsule showing thumbnails of the currently selected picker assets.
struct AttachmentSelectedStrip: View {
    private static let maxVisible = 4
    private static let thumbnailSize: CGFloat = Theme.composer.actionSize
    private static let height: CGFloat = 48

    let assets: [PHAsset]

    @State private var library = AttachmentPhotoLibrary()
    @State private var images: [String: UIImage] = [:]

    private var visible: [PHAsset] {
        Array(assets.prefix(Self.maxVisible))
    }

    private var extraCount: Int {
        max(0, assets.count - Self.maxVisible)
    }

    private var ids: String {
        visible.map(\.localIdentifier).joined(separator: "|")
    }

    var body: some View {
        HStack(spacing: Theme.spacing.xs) {
            ForEach(visible, id: \.localIdentifier) { asset in
                thumbnail(for: asset)
            }
            if extraCount > 0 {
                Text("+\(extraCount)")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.colors.white)
                    .frame(width: Self.thumbnailSize, height: Self.thumbnailSize)
            }
        }
        .padding(.horizontal, Theme.spacing.micro)
        .frame(height: Self.height)
        .task(id: ids) { loadThumbnails() }
    }

    @ViewBuilder
    private func thumbnail(for asset: PHAsset) -> some View {
        if let image = images[asset.localIdentifier] {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: Self.thumbnailSize, height: Self.thumbnailSize)
                .clipShape(Circle())
        } else {
            Circle()
                .fill(Theme.colors.foregroundTransparent)
                .frame(width: Self.thumbnailSize, height: Self.thumbnailSize)
        }
    }

    private func loadThumbnails() {
        for asset in visible where images[asset.localIdentifier] == nil {
            if let cached = library.cachedImage(for: asset) {
                images[asset.localIdentifier] = cached
                continue
            }
            let identifier = asset.localIdentifier
            _ = library.requestThumbnail(
                for: asset,
                targetSize: CGSize(width: 96, height: 96)
            ) { update in
                images[identifier] = update.image
            }
        }
    }
}
