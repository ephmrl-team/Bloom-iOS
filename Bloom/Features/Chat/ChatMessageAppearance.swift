import SwiftUI

struct ChatMessageAppearance: View {
    let item: MessageItem
    let isSeen: Bool
    let isGroupStart: Bool
    let isGroupEnd: Bool
    let onAnimated: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ChatContextMenuModel.self) private var contextMenu: ChatContextMenuModel?
    @State private var appeared: Bool

    init(
        item: MessageItem,
        isSeen: Bool,
        animate: Bool,
        isGroupStart: Bool = true,
        isGroupEnd: Bool = true,
        onAnimated: @escaping () -> Void
    ) {
        self.item = item
        self.isSeen = isSeen
        self.isGroupStart = isGroupStart
        self.isGroupEnd = isGroupEnd
        self.onAnimated = onAnimated
        // Only newly sent messages animate; loaded history is already visible.
        _appeared = State(initialValue: !animate)
    }

    var body: some View {
        ChatRowView(
            item: item,
            isSeen: isSeen,
            isLifted: contextMenu?.liftedRenderID == item.renderID,
            isGroupStart: isGroupStart,
            isGroupEnd: isGroupEnd
        )
        .equatable()
        .padding(.horizontal, Theme.spacing.lg)
        .opacity(appeared || reduceMotion ? 1 : 0)
        .blur(radius: appeared || reduceMotion ? 0 : 10)
        .offset(y: appeared || reduceMotion ? 0 : 135)
        // The bubble is usually inserted under the composer, so an `onAppear` reveal plays while it
        // is still hidden and is over by the time the scroll brings it up. Reveal it when it shows.
        .onScrollVisibilityChange(threshold: 0.5) { visible in
            if visible {
                reveal()
            }
        }
        .task {
            guard !appeared else { return }
            // A bubble taller than the viewport never reaches the threshold: reveal it anyway.
            try? await Task.sleep(for: .milliseconds(450))
            reveal()
        }
    }

    private func reveal() {
        guard !appeared else { return }
        onAnimated()
        withAnimation(.smooth(duration: 0.3)) {
            appeared = true
        }
    }
}
