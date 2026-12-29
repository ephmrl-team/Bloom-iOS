//
//  ChatThreadBadgeTests.swift
//  Bloom
//

@testable import Bloom
import BloomCore
import Testing
import UIKit

struct ChatThreadBadgeTests {
    @MainActor
    @Test("Tapping the reply count opens the message's thread")
    func threadBadgeOpensThread() {
        let cell = ChatMessageCell(frame: CGRect(x: 0, y: 0, width: 320, height: 80))
        let item = MessageItem(id: 7, content: "root", date: "", me: false)
        cell.item = item
        cell.hasThread = true
        var openedID: Int?
        cell.onOpenThread = { openedID = $0 }

        let taps = cell.threadView.gestureRecognizers?.compactMap { $0 as? UITapGestureRecognizer } ?? []
        #expect(taps.count == 1)

        cell.handleThreadTap()

        #expect(openedID == item.threadID)
    }
}
