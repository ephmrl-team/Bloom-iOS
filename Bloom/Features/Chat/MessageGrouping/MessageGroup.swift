import Foundation

struct MessageGroup: Identifiable {
    let id: UUID
    let messages: [MessageItem]

    var isMine: Bool {
        messages.first?.me ?? false
    }
}
