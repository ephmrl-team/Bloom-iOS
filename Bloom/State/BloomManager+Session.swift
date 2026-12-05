import Foundation

@MainActor
extension BloomManager {
    func logout() async {
        await unregisterPushToken()

        stopSyncingChats()
        backend.stopUserUpdates()
        backend.clearCredentials()
        conversations = []
        currentUser = nil
        hasChatListError = false
        nextPendingChatID = -1
        pendingChats = [:]
    }
}
