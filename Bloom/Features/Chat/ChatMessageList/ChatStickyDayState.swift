//
//  ChatStickyDayState.swift
//  Bloom
//

import BloomCore

/// The pinned day pill and the inline day cell it hides while visible.
struct ChatStickyDayState {
    var hideTask: Task<Void, Never>?
    var isVisible = false
    var title: String?
    var dayID: MessageRow.RowID?
    var occludedDayID: MessageRow.RowID?
    var cachedTop: Int?
    var cachedDay: (id: MessageRow.RowID, title: String)?

    mutating func invalidateCache() {
        cachedTop = nil
        cachedDay = nil
    }

    mutating func cancelHide() {
        hideTask?.cancel()
        hideTask = nil
    }

    mutating func clearDay() {
        title = nil
        dayID = nil
    }
}
