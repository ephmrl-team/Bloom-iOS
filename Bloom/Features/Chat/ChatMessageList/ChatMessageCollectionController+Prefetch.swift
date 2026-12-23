//
//  ChatMessageCollectionController+Prefetch.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCollectionController: UICollectionViewDataSourcePrefetching {
    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        for indexPath in indexPaths {
            guard prefetchTasks[indexPath] == nil,
                  indexPath.item < rows.count,
                  case let .message(item, _, _) = row(at: indexPath.item)
            else { continue }
            let content = item.content
            let preview = item.preview?.image
            let loader = loadPreviewImage
            let token = UUID()
            prefetchTasks[indexPath] = (token, Task { [weak self] in
                if content.contains("://") || content.contains("www.") || content.contains("@") {
                    await Task.detached(priority: .utility) {
                        _ = ChatTextParser.spans(for: content)
                    }.value
                }
                guard !Task.isCancelled, let preview, let loader,
                      ChatLinkPreviewImageLoader.cached(preview.id) == nil
                else {
                    self?.clearPrefetchTask(at: indexPath, token: token)
                    return
                }
                _ = await ChatLinkPreviewImageLoader.image(for: preview, loader: loader)
                self?.clearPrefetchTask(at: indexPath, token: token)
            })
        }
    }

    func collectionView(_ collectionView: UICollectionView, cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {
        for indexPath in indexPaths {
            prefetchTasks.removeValue(forKey: indexPath)?.task.cancel()
        }
    }

    private func clearPrefetchTask(at indexPath: IndexPath, token: UUID) {
        guard prefetchTasks[indexPath]?.id == token else { return }
        prefetchTasks.removeValue(forKey: indexPath)
    }
}
