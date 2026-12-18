@preconcurrency import BloomRoot
import Foundation
import OSLog

final class BloomRootMessagesSeenObserver: NSObject, ClientMessagesSeenListenerProtocol, @unchecked Sendable {
    private let onSeen: @MainActor (MessageSeenEvent) -> Void

    init(onSeen: @escaping @MainActor (MessageSeenEvent) -> Void) {
        self.onSeen = onSeen
    }

    func onMessagesSeen(_ messagesSeenJSON: Data?) {
        guard let messagesSeenJSON else { return }

        let seen = onSeen
        Task {
            do {
                let event = try await BloomRootJSON.decode(
                    MessageSeenEvent.self,
                    from: messagesSeenJSON
                )
                await MainActor.run { seen(event) }
            } catch {
                Logger.bloom.error("messages seen listener decode failed: \(error, privacy: .public)")
            }
        }
    }
}
