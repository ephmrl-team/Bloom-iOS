//
//  ChatFeedStateTests.swift
//  Bloom
//

@testable import Bloom
import BloomCore
import Foundation
import Testing

struct ChatFeedStateTests {
    @Test func typingMorphMovesThroughPhases() {
        var morph = ChatTypingMorphState()
        #expect(!morph.isActive)

        morph.wait()
        #expect(morph.isWaiting && morph.isActive)

        morph.startAnimating()
        #expect(morph.isAnimating)

        morph.finishAnimating()
        #expect(!morph.isActive)
    }

    @Test func typingMorphFlushesPendingUpdateOnce() {
        var morph = ChatTypingMorphState()
        morph.wait()
        morph.startAnimating()
        let change = ChatFeedUpdate.RowChange(
            revision: 1,
            updates: nil,
            removed: [],
            structureChanged: false,
            typingMorph: true
        )
        let update = ChatMessageCollectionController.ApplyState(
            rows: [],
            appearing: [],
            seenID: 0,
            force: false,
            rowChange: change
        )
        morph.coalesce(update)
        let firstFlush = morph.takePendingUpdate()
        #expect(firstFlush != nil)
        let secondFlush = morph.takePendingUpdate()
        #expect(secondFlush == nil)
    }

    @Test func typingRemovalKeepsTheLatestPendingRow() {
        let change = ChatFeedUpdate.RowChange(
            revision: 1,
            updates: nil,
            removed: [],
            structureChanged: false,
            typingMorph: false
        )
        let pending = ChatTypingRemoval.Pending(
            rows: [MessageRow]().reversed(),
            index: 2,
            removedID: .day(Date(timeIntervalSince1970: 0)),
            change: change
        )
        var removal = ChatTypingRemoval.idle
        #expect(!removal.isRemoving)

        removal = .fading(pending)
        #expect(removal.isRemoving)
        #expect(removal.pending?.index == 2)

        removal.cancel()
        #expect(!removal.isRemoving)
        #expect(removal.pending == nil)
    }

    @Test func stickyDayClearsItsDayWithoutLosingVisibility() {
        let day = MessageRow.RowID.day(Date(timeIntervalSince1970: 0))
        var sticky = ChatStickyDayState()
        sticky.title = "Today"
        sticky.dayID = day
        sticky.isVisible = true
        sticky.occludedDayID = day

        sticky.clearDay()
        #expect(sticky.title == nil)
        #expect(sticky.dayID == nil)
        #expect(sticky.isVisible)
        #expect(sticky.occludedDayID == day)
    }
}
