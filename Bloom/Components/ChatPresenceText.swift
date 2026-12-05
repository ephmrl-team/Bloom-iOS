import SwiftUI

struct ChatPresenceText: View {
    let isOnline: Bool
    let isTyping: Bool
    let lastSeenAt: Date?

    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }

    /// "typing…" and "last seen" stay secondary; only an idle online peer gets the accent.
    private var isOnlineIdle: Bool {
        isOnline && !isTyping
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let title = title(at: context.date)

            ZStack(alignment: .leading) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    // The monochrome accent is the text color, so "Online" keeps full contrast
                    // above the secondary instead of blending into it.
                    .foregroundStyle(isOnlineIdle ? accent.color : .secondary)
                    .lineLimit(1)
                    .id(title)
                    .transition(swap)
            }
            .animation(.smooth(duration: 0.235), value: title)
        }
    }

    private var swap: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity
                .combined(with: .offset(y: -Theme.spacing.md))
                .combined(with: .blur(radius: 4)),
            removal: .opacity
                .combined(with: .offset(y: Theme.spacing.md))
                .combined(with: .blur(radius: 4))
        )
    }

    private func title(at date: Date) -> String {
        if isTyping {
            return String(localized: "typing…")
        }
        if isOnline {
            return String(localized: "Online")
        }
        guard let lastSeenAt else {
            return String(localized: "Last seen recently")
        }
        if lastSeenAt > date.addingTimeInterval(-60) {
            return String(localized: "Last seen recently")
        }
        return String(localized: "Last seen \(lastSeenAt.formatted(.relative(presentation: .named)))")
    }
}
