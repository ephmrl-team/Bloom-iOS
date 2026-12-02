import Foundation

enum MessageGrouping {
    private static let maxGap: TimeInterval = 5 * 60

    static func sections(
        from messages: [MessageItem],
        calendar: Calendar = .current
    ) -> [MessageSection] {
        var sections: [MessageSection] = []
        var dayStart: Date?
        var groups: [MessageGroup] = []
        var current: [MessageItem] = []

        func flushGroup() {
            guard let first = current.first else { return }
            groups.append(MessageGroup(id: first.renderID, messages: current))
            current = []
        }

        func flushSection() {
            flushGroup()
            guard let dayStart else { return }
            sections.append(
                MessageSection(
                    id: dayStart,
                    title: title(for: dayStart, calendar: calendar),
                    groups: groups
                )
            )
            groups = []
        }

        for message in messages {
            let day = calendar.startOfDay(for: message.sentAt)
            if dayStart != day {
                flushSection()
                dayStart = day
            }

            if let previous = current.last {
                let sameAuthor = previous.me == message.me
                let gap = message.sentAt.timeIntervalSince(previous.sentAt)
                if !sameAuthor || gap > maxGap {
                    flushGroup()
                }
            }

            current.append(message)
        }

        flushSection()
        return sections
    }

    private static func title(for date: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(date) {
            return String(localized: "Today")
        }
        if calendar.isDateInYesterday(date) {
            return String(localized: "Yesterday")
        }
        return date.formatted(.dateTime.day().month(.wide))
    }
}
