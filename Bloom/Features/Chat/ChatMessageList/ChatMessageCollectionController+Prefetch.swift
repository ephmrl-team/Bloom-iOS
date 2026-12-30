//
//  ChatMessageCollectionController+Prefetch.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

extension ChatMessageCollectionController: UICollectionViewDataSourcePrefetching {
    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        for indexPath in indexPaths {
            guard prefetchTasks[indexPath] == nil,
                  indexPath.item < rows.count,
                  case let .message(item, _, _) = row(at: indexPath.item)
            else { continue }
            let token = UUID()
            prefetchTasks[indexPath] = (token, Task { [weak self] in
                await self?.prefetch(item: item, indexPath: indexPath, token: token)
            })
        }
    }

    private func prefetch(item: MessageItem, indexPath: IndexPath, token: UUID) async {
        let content = item.content
        if content.contains("://") || content.contains("www.") || content.contains("@") {
            await Task.detached(priority: .utility) {
                _ = ChatTextParser.spans(for: content)
            }.value
        }
        guard !Task.isCancelled else {
            clearPrefetchTask(at: indexPath, token: token)
            return
        }
        warmTextIfNeeded(for: item)
        guard let preview = item.preview?.image, let loader = loadPreviewImage,
              ChatLinkPreviewImageLoader.cached(preview.id) == nil
        else {
            clearPrefetchTask(at: indexPath, token: token)
            return
        }
        _ = await ChatLinkPreviewImageLoader.image(for: preview, loader: loader)
        clearPrefetchTask(at: indexPath, token: token)
    }

    private func warmTextIfNeeded(for item: MessageItem) {
        guard ChatBubbleLayout.voiceAttachment(in: item) == nil, !item.isOnlyEmojis, !item.isTyping else {
            return
        }
        let color = item.me ? UIColor(accent.contentColor) : UIColor(Theme.colors.text)
        let reservesTime = item.preview.map { !ChatBubbleLayout.hasPreviewContent($0) } ?? true
        ChatTextCache.prewarm(item: item, color: color, reservesTime: reservesTime)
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
