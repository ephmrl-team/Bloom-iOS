//
//  ChatMessageCollectionController+Update.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCollectionController {
    func update(_ update: ChatFeedUpdate) {
        hasMore = update.hasMore
        isLoadingOlder = update.isLoadingOlder
        let topInsetChanged = topInset != update.topInset
        topInset = update.topInset
        composerHeight = update.composerHeight
        applyInsets(animated: false)
        updateLifted(update.lifted)
        returnSources = update.returnSources
        applyHiddenMessages(update.hiddenMessages)
        let accentChanged = applyAccent(update)
        let clearGlassChanged = applyClearGlass(update)
        let unsentChanged = applyUnsent(update)
        let recordingChanged = updateRecording(update.peerIsRecording)
        updateUploadProgress(update.uploadProgress)
        apply(ApplyState(
            rows: update.rows,
            appearing: update.appearing,
            seenID: update.seenID,
            force: accentChanged || clearGlassChanged || unsentChanged,
            refreshCells: recordingChanged,
            rowChange: update.rowChange
        ))
        updateVoiceChrome(top: topInsetChanged, accent: accentChanged, glass: clearGlassChanged)
    }

    private func applyAccent(_ update: ChatFeedUpdate) -> Bool {
        let changed = update.accent != accent
        accent = update.accent
        return changed
    }

    private func applyClearGlass(_ update: ChatFeedUpdate) -> Bool {
        let changed = update.clearGlass != clearGlass
        clearGlass = update.clearGlass
        return changed
    }

    private func applyUnsent(_ update: ChatFeedUpdate) -> Bool {
        let changed = update.unsentIDs != unsentIDs
        unsentIDs = update.unsentIDs
        return changed
    }
}
