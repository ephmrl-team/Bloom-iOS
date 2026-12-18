import BloomRoot
import Foundation
import OSLog

final class BloomRootUserObserver: NSObject, ClientUserListenerProtocol, @unchecked Sendable {
    private let onUpdate: @MainActor (User) -> Void

    init(onUpdate: @escaping @MainActor (User) -> Void) {
        self.onUpdate = onUpdate
    }

    func onUserUpdated(_ userJSON: Data?) {
        guard let data = userJSON else { return }

        let update = onUpdate
        Task {
            do {
                let user = try await BloomRootJSON.decode(User.self, from: data)
                await MainActor.run { update(user) }
            } catch {
                Logger.bloom.error("user update decode failed: \(error, privacy: .public)")
            }
        }
    }
}
