//
//  ChatMessageCollectionController+Prefetch.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCollectionController: UICollectionViewDataSourcePrefetching {
    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        for indexPath in indexPaths {
            guard indexPath.item < rows.count, case let .message(item, _, _) = row(at: indexPath.item) else {
                continue
            }
            let content = item.content
            Task.detached(priority: .utility) {
                _ = ChatTextParser.spans(for: content)
            }
            if let attachment = item.preview?.image, let loader = loadPreviewImage {
                Task {
                    _ = await ChatLinkPreviewImageLoader.image(for: attachment, loader: loader)
                }
            }
        }
    }

    func collectionView(_ collectionView: UICollectionView, cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {}
}
