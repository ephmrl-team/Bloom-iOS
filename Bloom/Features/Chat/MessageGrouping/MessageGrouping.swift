//
//  MessageGrouping.swift
//  Bloom
//

import Foundation

enum MessageGrouping {
    private static let maxGap: TimeInterval = 5 * 60

    static func rows(from messages: some Sequence<MessageItem>, calendar: Calendar = .current) -> [MessageRow] {
        var rows: [MessageRow] = []
        var dayStart: Date?
        var group: [MessageItem] = []

        for message in messages {
            let day = calendar.startOfDay(for: message.sentAt)
            if dayStart != day {
                appendGroup(group, to: &rows)
                group = []
                dayStart = day
                rows.append(.day(date: day, title: title(for: day, calendar: calendar)))
            }

            if let previous = group.last, !belongsTogether(previous, message) {
                appendGroup(group, to: &rows)
                group = []
            }

            group.append(message)
        }

        appendGroup(group, to: &rows)
        return rows
    }

    private static func belongsTogether(_ previous: MessageItem, _ message: MessageItem) -> Bool {
        previous.me == message.me && message.sentAt.timeIntervalSince(previous.sentAt) <= maxGap
    }

    private static func appendGroup(_ group: [MessageItem], to rows: inout [MessageRow]) {
        for (index, item) in group.enumerated() {
            rows.append(.message(
                item: item,
                isGroupStart: index == 0,
                isGroupEnd: index == group.count - 1
            ))
        }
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
