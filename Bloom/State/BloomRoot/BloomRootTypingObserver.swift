@preconcurrency import BloomRoot
import Foundation
import OSLog

final class BloomRootTypingObserver: NSObject, ClientTypingListenerProtocol, @unchecked Sendable {
    private let onUpdate: @MainActor (TypingUpdateEvent) -> Void

    init(onUpdate: @escaping @MainActor (TypingUpdateEvent) -> Void) {
        self.onUpdate = onUpdate
    }

    func onTypingUpdated(_ typingJSON: Data?) {
        guard let typingJSON else { return }

        let update = onUpdate
        Task {
            do {
                let event = try await BloomRootJSON.decode(TypingUpdateEvent.self, from: typingJSON)
                await MainActor.run { update(event) }
            } catch {
                Logger.bloom.error("typing listener decode failed: \(error, privacy: .public)")
            }
        }
    }
}
