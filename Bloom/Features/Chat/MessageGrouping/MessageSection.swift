import Foundation

struct MessageSection: Identifiable {
    let id: Date
    let title: String
    let groups: [MessageGroup]
}
