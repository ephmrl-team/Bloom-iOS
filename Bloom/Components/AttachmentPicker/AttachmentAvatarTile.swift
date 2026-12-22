//
//  AttachmentAvatarTile.swift
//  Bloom
//

import Blobs
import SwiftUI

/// Animated default avatar drawn behind a picker action tile, with a slightly smaller blob.
struct AttachmentAvatarTile: View {
    let seed: String?

    var body: some View {
        if let seed {
            GeometryReader { proxy in
                let side = min(proxy.size.width, proxy.size.height)
                BlobAvatar(
                    seed: seed,
                    size: side,
                    container: .rectangle,
                    animated: true,
                    config: BlobConfig(shapeScale: 0.55)
                )
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
        } else {
            Color.clear
        }
    }
}
