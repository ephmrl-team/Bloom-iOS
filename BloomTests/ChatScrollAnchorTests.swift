//
//  ChatScrollAnchorTests.swift
//  Bloom
//

@testable import Bloom
import Testing

struct ChatScrollAnchorTests {
    @Test func keepsTheReadingPositionWhileAPageGrowsInStages() {
        let anchor = ChatScrollAnchor()
        anchor.track(offset: 100)
        anchor.grown(to: 1_000)
        #expect(anchor.begin())

        #expect(anchor.grown(to: 1_100) == 200)
        #expect(anchor.grown(to: 1_240) == 340)
        // The layout settled: the next update without growth releases the anchor.
        #expect(anchor.grown(to: 1_240) == nil)
        #expect(anchor.isIdle)
    }

    @Test func ignoresGrowthWhileNoPageIsLoading() {
        let anchor = ChatScrollAnchor()
        anchor.track(offset: 40)
        anchor.grown(to: 900)
        #expect(anchor.grown(to: 1_000) == nil)
        #expect(anchor.isIdle)
    }

    @Test func cancelDropsThePendingRestore() {
        let anchor = ChatScrollAnchor()
        anchor.grown(to: 500)
        #expect(anchor.begin())
        anchor.cancel()
        #expect(anchor.grown(to: 700) == nil)
        #expect(anchor.isIdle)
    }

    @Test func refusesASecondPageWhileARestoreIsOutstanding() {
        let anchor = ChatScrollAnchor()
        #expect(anchor.begin())
        #expect(!anchor.begin())
    }
}
