//
//  ChatTypingMorphState.swift
//  Bloom
//

/// Coalesces feed updates while the peer's typing bubble morphs into its message.
struct ChatTypingMorphState {
    enum Phase {
        case idle
        case waiting
        case animating
    }

    private(set) var phase: Phase = .idle
    private var pendingUpdate: PendingMorphUpdate?

    var isActive: Bool {
        phase != .idle
    }

    var isWaiting: Bool {
        phase == .waiting
    }

    var isAnimating: Bool {
        phase == .animating
    }

    mutating func coalesce(_ state: ChatMessageCollectionController.ApplyState) {
        pendingUpdate = PendingMorphUpdate(state: state)
    }

    mutating func wait() {
        phase = .waiting
    }

    mutating func startAnimating() {
        phase = .animating
    }

    mutating func finishAnimating() {
        phase = .idle
    }

    mutating func cancel() {
        phase = .idle
    }

    mutating func takePendingUpdate() -> PendingMorphUpdate? {
        defer { pendingUpdate = nil }
        return pendingUpdate
    }
}
