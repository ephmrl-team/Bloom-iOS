import SwiftUI

struct ChatPresenceText: View {
    let isOnline: Bool
    let isTyping: Bool
    let lastSeenAt: Date?

    var body: some View {
        Text(title)
            .font(.system(.subheadline, design: .rounded, weight: .medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    private var title: LocalizedStringKey {
        if isTyping {
            return "typing…"
        }
        if isOnline {
            return "Online"
        }
        guard let lastSeenAt else {
            return "Last seen recently"
        }
        if lastSeenAt > Date.now.addingTimeInterval(-60) {
            return "Last seen recently"
        }
        return "Last seen \(lastSeenAt.formatted(.relative(presentation: .named)))"
    }
}
