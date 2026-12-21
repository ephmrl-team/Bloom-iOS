//
//  ChatListViewController+Prefetch.swift
//  Bloom
//

import UIKit

extension ChatListViewController: UITableViewDataSourcePrefetching {
    func tableView(_ tableView: UITableView, prefetchRowsAt indexPaths: [IndexPath]) {
        let scale = max(2, traitCollection.displayScale)
        for indexPath in indexPaths {
            guard let model = row(at: indexPath) else { continue }
            ChatListAvatarView.prefetch(
                image: model.avatarImage,
                thumbhash: model.avatarThumbhash,
                id: model.avatarID,
                seed: model.avatarSeed
            )
            guard let image = model.avatarImage, !image.isEmpty,
                  prefetchTasks[model.chatID] == nil
            else {
                continue
            }
            let chatID = model.chatID
            prefetchTasks[chatID] = Task { [weak self] in
                _ = await AvatarImageStore.shared.load(
                    identifier: image,
                    targetSize: AvatarSize.lg.dimension,
                    scale: scale
                )
                self?.prefetchTasks[chatID] = nil
            }
        }
    }

    func tableView(_ tableView: UITableView, cancelPrefetchingForRowsAt indexPaths: [IndexPath]) {
        for indexPath in indexPaths {
            guard let model = row(at: indexPath) else { continue }
            prefetchTasks[model.chatID]?.cancel()
            prefetchTasks[model.chatID] = nil
        }
    }
}
