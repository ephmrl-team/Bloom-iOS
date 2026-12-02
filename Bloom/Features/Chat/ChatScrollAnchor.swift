//
//  ChatScrollAnchor.swift
//  Bloom
//

import CoreGraphics
import Foundation

/// Bookkeeping for the message list: where the content sat when an older page started loading, so
/// the height it added can be subtracted without moving what the user is reading. A reference type:
/// the scroll reports geometry every frame and none of it may invalidate the view.
final class ChatScrollAnchor {
    /// The lazy stack reports the height of a prepended page in stages, so the restore stays pending
    /// and is recomputed from the captured position until an update arrives without growth.
    private struct Pending {
        let offset: CGFloat
        let height: CGFloat
        var applied = false
    }

    private var offset: CGFloat = 0
    private var height: CGFloat = 0
    private var pending: Pending?
    private var startedAt = Date.distantPast

    var isIdle: Bool {
        pending == nil
    }

    var nearTop: Bool {
        offset < 240
    }

    func track(offset: CGFloat) {
        self.offset = offset
    }

    /// Feeds the new content height; returns the offset that keeps the old content in place.
    func grown(to height: CGFloat) -> CGFloat? {
        let grew = height > self.height
        self.height = height
        guard var pending else { return nil }
        guard grew else {
            // Nothing was added since the last restore: the layout has settled.
            if pending.applied {
                self.pending = nil
            }
            return nil
        }
        pending.applied = true
        self.pending = pending
        return pending.offset + (height - pending.height)
    }

    /// Captures the current position; `false` when a restore is still outstanding.
    func begin() -> Bool {
        // A settle update that never arrived must not block pagination forever.
        if pending != nil, Date().timeIntervalSince(startedAt) > 0.6 {
            pending = nil
        }
        guard pending == nil else { return false }
        pending = Pending(offset: offset, height: height)
        startedAt = Date()
        return true
    }

    func cancel() {
        pending = nil
    }
}
