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
            self?.refreshVoiceMiniPlayer()
        }
        voicePlayer.onFinish = { [weak self] finishedID in
            guard let self, let next = self.nextVoiceAttachment(after: finishedID) else { return }
            self.toggleVoice(attachment: next)
        }
        voiceMiniPlayer.onPlayPause = { [weak self] in
            self?.toggleActiveVoice()
        }
        voiceMiniPlayer.onSpeed = { [weak self] in
            self?.voicePlayer.cycleSpeed()
            self?.refreshVoiceMiniPlayer()
        }
        voiceMiniPlayer.onClose = { [weak self] in
            self?.voicePlayer.stop()
        }
    }

    func toggleVoice(attachment: MediaAttachment) {
        let loader = loadVoiceURL
        voicePlayer.toggle(attachment: attachment) { attachment in
            await loader?(attachment)
        }
    }

    func updateVoiceChrome(top: Bool, accent: Bool, glass: Bool) {
        if top {
            updateStickyDay(animated: false)
        }
        if accent || glass {
            refreshVoiceMiniPlayer()
        }
    }

    func refreshVoiceMiniPlayer() {
        guard !previewMode else { return }
        if let id = voicePlayer.currentID, let attachment = voiceAttachment(withID: id) {
            voiceMiniPlayer.configure(attachment: attachment, accent: accent, clearGlass: clearGlass)
            voiceMiniPlayer.setState(
                progress: voicePlayer.progress,
                isPlaying: voicePlayer.isPlaying,
                isLoading: voicePlayer.isLoading,
                rate: voicePlayer.playbackRate
            )
            setVoiceMiniPlayerVisible(true)
        } else {
            setVoiceMiniPlayerVisible(false)
        }
    }

    func voiceAttachment(withID id: String?) -> MediaAttachment? {
        guard let id else { return nil }
        for row in rows {
            if let attachment = voiceAttachment(inRow: row), attachment.id == id {
                return attachment
            }
        }
        return nil
    }

    func nextVoiceAttachment(after id: String) -> MediaAttachment? {
        let list = Array(rows)
        guard let current = list.firstIndex(where: { voiceAttachment(inRow: $0)?.id == id }),
              current > 0
        else { return nil }
        for index in stride(from: current - 1, through: 0, by: -1) {
            if let attachment = voiceAttachment(inRow: list[index]) {
                return attachment
            }
        }
        return nil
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

    private func voiceAttachment(inRow row: MessageRow) -> MediaAttachment? {
        guard case let .message(item, _, _) = row else { return nil }
        return ChatBubbleLayout.voiceAttachment(in: item)
    }

    private func toggleActiveVoice() {
        guard let id = voicePlayer.currentID,
              let attachment = voiceAttachment(withID: id)
        else { return }
        toggleVoice(attachment: attachment)
    }

    private func setVoiceMiniPlayerVisible(_ visible: Bool) {
        guard visible != isVoiceMiniPlayerVisible else { return }
        isVoiceMiniPlayerVisible = visible
        voiceMiniPlayer.setVisible(visible, animated: true)
        onVoicePlayerVisibilityChanged?(visible)
        updateStickyDay(animated: true)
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
