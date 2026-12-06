//
//  MockData.swift
//  Bloom
//

#if DEBUG
    import Foundation

    enum MockScenario: String {
        case normal
        case empty
        case error
        case large

        static let current: MockScenario = {
            guard let raw = ProcessInfo.processInfo.arguments
                .first(where: { $0.hasPrefix("-MockScenario=") })?
                .split(separator: "=", maxSplits: 1)
                .last
            else {
                return .normal
            }
            return MockScenario(rawValue: String(raw)) ?? .normal
        }()
    }

    enum MockData {
        static let mnemonic = """
        witch collapse practice feed shame open despair creek road again ice least
        """

        static let me = makeUser(
            id: "user_me",
            username: "mira",
            displayName: "Mira Volkova"
        )

        static let people = [
            makeUser(
                id: "user_1",
                username: "nina",
                displayName: "Nina Petrova"
            ),
            makeUser(
                id: "user_2",
                username: "oleg",
                displayName: "Oleg"
            ),
            makeUser(id: "user_3", username: "group", displayName: "Design team 🎨"),
            makeUser(
                id: "user_4",
                username: "long_name",
                displayName: "Alexandra Konstantinopolskaya"
            ),
            makeUser(
                id: "user_5",
                username: "sam",
                displayName: "Sam"
            ),
        ]

        static func encodedChats() throws -> Data {
            let chats: [MockChat]
            switch MockScenario.current {
            case .empty:
                chats = []
            case .normal, .error:
                chats = (0 ..< people.count).map { makeChat(index: $0) }
            case .large:
                chats = (0 ..< 40).map { makeChat(index: $0) }
            }
            let data = try encoder().encode(chats)
            assert(
                (try? BloomRootJSON.makeDecoder().decode([ChatResponse].self, from: data))?.count == chats.count,
                "Mock chat payload no longer matches the ChatResponse contract"
            )
            return data
        }

        static func encoded(_ user: User) throws -> Data {
            try encoder().encode(user)
        }

        static func encoded(_ users: [User]) throws -> Data {
            try encoder().encode(users)
        }

        static func encoded(_ chat: MockChat) throws -> Data {
            try encoder().encode(chat)
        }

        static func chat(with user: User) -> MockChat {
            MockChat(
                id: 1000 + (people.firstIndex { $0.id == user.id } ?? 0),
                title: nil,
                type: "direct",
                createdAt: .now,
                me: me,
                recipient: user,
                lastMessage: nil
            )
        }

        static func encoded(_ messages: [DecryptedMessageWithReply]) throws -> Data {
            try encoder().encode(messages)
        }

        static func encoded(_ message: DecryptedMessageWithReply) throws -> Data {
            try encoder().encode(message)
        }

        static func messages(forChatID chatID: Int) -> [DecryptedMessageWithReply] {
            guard MockScenario.current != .empty else { return [] }

            let recipient = people[max(chatID - 1, 0) % people.count]
            let count = 40
            let now = Date()

            let messages = (0 ..< count).map { index in
                let date = now.addingTimeInterval(-TimeInterval(count - index) * 60)
                let isMine = index.isMultiple(of: 3)
                return DecryptedMessageWithReply(
                    message: DecryptedMessage(
                        id: chatID * 1000 + index + 1,
                        content: isMine
                            ? "Reply #\(index + 1)"
                            : "Message #\(index + 1) from \(recipient.displayName ?? recipient.username)",
                        authorId: isMine ? me.id : recipient.id,
                        timestamp: Int64(date.timeIntervalSince1970 * 1000),
                        createdAt: date
                    ),
                    seen: isMine && index >= count - 12 ? date.addingTimeInterval(90) : nil
                )
            }
            // Seed one thread so replies and quotes are visible in mock mode.
            return seededReplies(messages)
        }

        private static func seededReplies(_ messages: [DecryptedMessageWithReply]) -> [DecryptedMessageWithReply] {
            guard messages.count >= 8 else { return messages }
            var result = messages
            let parentIndex = messages.count - 8
            let parent = result[parentIndex].message
            let firstReplyIndex = messages.count - 3
            let secondReplyIndex = messages.count - 2
            let lastReplyIndex = messages.count - 1

            // Two replies to the root and one reply to a reply, all in the same flat thread.
            for index in [firstReplyIndex, secondReplyIndex] {
                result[index].replyTo = parent
                result[index].message.threadRootId = parent.id
            }
            result[lastReplyIndex].replyTo = result[secondReplyIndex].message
            result[lastReplyIndex].message.threadRootId = parent.id

            let thread = MessageThreadInfo(
                rootId: parent.id,
                replyCount: 3,
                lastReplyId: result[lastReplyIndex].id
            )
            result[parentIndex].message.thread = thread
            for index in [firstReplyIndex, secondReplyIndex, lastReplyIndex] {
                result[index].message.thread = thread
            }
            return result
        }

        private static func encoder() -> JSONEncoder {
            BloomRootJSON.makeEncoder()
        }

        private static func makeUser(
            id: String,
            username: String,
            displayName: String
        ) -> User {
            User(
                id: id,
                username: username,
                displayName: displayName,
                description: nil,
                mlKem768PublicKey: "7b1f4c9a2e8d6305f1a7c4b9e2d58a0c6f3b7d1e4a9c2f8b5d0e7a3c6b9f2d4e",
                x448PublicKey: "d4f8a2c6e0b3d7f1a5c9e2b6d0f4a8c1e5b9d3f7a0c4e8b2d6f1a5c9e3b7d0f4",
                ed448PublicKey: "1a5e9d3c7b2f6a0e4d8c1b5f9a3e7d2c6b0f4a8e1d5c9b3f7a2e6d0c4b8f1a5e",
                date: Date(timeIntervalSince1970: 1_700_000_000)
            )
        }

        private static func makeChat(index: Int) -> MockChat {
            let recipient = people[index % people.count]
            let date = Date().addingTimeInterval(-TimeInterval(index + 1) * 60)
            let lastMessage = DecryptedMessageWithReply(
                message: DecryptedMessage(
                    id: index + 1,
                    content: "Mock message #\(index + 1)",
                    authorId: recipient.id,
                    timestamp: Int64(date.timeIntervalSince1970 * 1000),
                    createdAt: date
                )
            )
            return MockChat(
                id: index + 1,
                title: nil,
                type: "direct",
                createdAt: date,
                me: me,
                recipient: recipient,
                lastMessage: lastMessage
            )
        }
    }

    struct MockChat: Encodable {
        let id: Int
        let title: String?
        let type: String
        let createdAt: Date
        let me: User
        let recipient: User
        let lastMessage: DecryptedMessageWithReply?

        enum CodingKeys: String, CodingKey {
            case id
            case title
            case type
            case createdAt = "created_at"
            case me
            case recipient
            case lastMessage = "last_message"
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encodeIfPresent(title, forKey: .title)
            try container.encode(type, forKey: .type)
            try container.encode(createdAt, forKey: .createdAt)
            try container.encode(MockData.encoded(me), forKey: .me)
            try container.encode(MockData.encoded(recipient), forKey: .recipient)
            try container.encodeIfPresent(lastMessage, forKey: .lastMessage)
        }
    }
#endif
