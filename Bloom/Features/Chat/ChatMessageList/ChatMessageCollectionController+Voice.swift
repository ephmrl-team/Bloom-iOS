//
//  ChatMessageCollectionController+Voice.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCollectionController {
    func configureVoice() {
        voicePlayer.onUpdate = { [weak self] id, progress, isPlaying, isLoading in
            self?.applyVoiceState(id: id, progress: progress, isPlaying: isPlaying, isLoading: isLoading)
        }
    }

    func toggleVoice(attachment: MediaAttachment) {
        let loader = loadVoiceURL
        voicePlayer.toggle(attachment: attachment) { attachment in
            await loader?(attachment)
        }
    }

    func applyVoiceState(to cell: ChatMessageCell, item: MessageItem) {
        guard let attachment = ChatBubbleLayout.voiceAttachment(in: item) else { return }
        let active = voicePlayer.currentID == attachment.id
        cell.updateVoice(
            progress: active ? voicePlayer.progress : 0,
            isPlaying: active && voicePlayer.isPlaying,
            isLoading: active && voicePlayer.isLoading
        )
    }

    private func applyVoiceState(id: String?, progress: Double, isPlaying: Bool, isLoading: Bool) {
        for case let cell as ChatMessageCell in collectionView.visibleCells {
            guard let item = cell.item,
                  let attachment = ChatBubbleLayout.voiceAttachment(in: item)
            else { continue }
            let active = attachment.id == id
            cell.updateVoice(
                progress: active ? progress : 0,
                isPlaying: active && isPlaying,
                isLoading: active && isLoading
            )
        }
    }
}
