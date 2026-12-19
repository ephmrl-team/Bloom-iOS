//
//  ChatDayOcclusionTests.swift
//  Bloom
//

@testable import Bloom
import BloomCore
import Foundation
import Testing

struct ChatDayOcclusionTests {
    @Test func hidesInlineDayOnlyWhileTheStickyDayIsVisible() {
        let day = MessageRow.RowID.day(Date(timeIntervalSince1970: 0))

        #expect(
            ChatMessageCollectionController.inlineOccludedDayID(
                stickyDayID: day,
                isStickyVisible: true
            ) == day
        )
        #expect(
            ChatMessageCollectionController.inlineOccludedDayID(
                stickyDayID: day,
                isStickyVisible: false
            ) == nil
        )
        #expect(
            ChatMessageCollectionController.inlineOccludedDayID(
                stickyDayID: nil,
                isStickyVisible: true
            ) == nil
        )
    }
}
