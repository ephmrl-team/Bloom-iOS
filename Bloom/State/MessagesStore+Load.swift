//
//  MessagesStore+Load.swift
//  Bloom
//

import DequeModule
import Foundation
import OSLog

@MainActor
extension MessagesStore {
    func load() async {
        guard chatID >= 0, let backend else { return }

        isLoading = true
        loadFailed = false
        hasMore = false
        defer { isLoading = false }

        await loadCached(backend)
        await loadLatest(backend)
        await loadNewer(backend)
        restoreSeenState()
        markIncomingAsSeen()
        // Warm the page above the first screen: the first older page needs a network round trip,
        // and reaching the top should not wait for it.
        if hasMore {
            Task { await loadOlder() }
        }
    }

    /// Context-menu preview: latest page only, never the stale storage copy and never mark seen.
    func loadPreview() async {
        guard chatID >= 0, let backend else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let messages = try await backend.messages(chatID: chatID, beforeID: 0, sourceType: "auto")
            replaceData(with: messages)
        } catch {
            loadFailed = true
            Logger.bloom.error("preview messages load failed: \(error, privacy: .public)")
        }
    }

    private func loadCached(_ backend: any BloomAPI) async {
        do {
            let messages = try await backend.messages(chatID: chatID, beforeID: 0, sourceType: "storage")
            guard !messages.isEmpty else { return }
            replaceData(with: messages)
        } catch {
            Logger.bloom.error("cached messages load failed: \(error, privacy: .public)")
        }
    }

    private func loadLatest(_ backend: any BloomAPI) async {
        do {
            let messages = try await backend.messages(chatID: chatID, beforeID: 0, sourceType: "auto")
            replaceData(with: messages)
            hasMore = messages.count >= 20
        } catch {
            if data.isEmpty {
                loadFailed = true
            }
            Logger.bloom.error("messages load failed: \(error, privacy: .public)")
        }
    }

    private func loadNewer(_ backend: any BloomAPI) async {
        let newestID = data.map(\.id).filter { $0 > 0 }.max() ?? 0
        guard newestID > 0 else { return }

        do {
            let messages = try await backend.syncMessages(chatID: chatID, afterID: newestID)
            mergeData(with: messages)
        } catch {
            Logger.bloom.error("messages sync failed: \(error, privacy: .public)")
        }
    }

    /// Restores read receipts after a relaunch: history carries `seen_at`, the live event does not replay.
    private func restoreSeenState() {
        let seen = data.lazy.filter { $0.seenAt != nil }.map(\.id).max() ?? 0
        lastSeenId = max(lastSeenId, seen)
    }

    private func replaceData(with messages: [DecryptedMessageWithReply]) {
        var renderIDs: [Int: UUID] = [:]
        for item in data where item.id > 0 {
            renderIDs[item.id] = item.renderID
        }

        let pending = data.filter { $0.id < 0 }
        let confirmed = messages
            .sorted { $0.id < $1.id }
            .map { message in
                MessageItem(
                    message,
                    currentUserID: currentUserID,
                    renderID: renderIDs[message.id] ?? UUID()
                )
            }
        replaceAll(confirmed + pending)
    }

    private func mergeData(with messages: [DecryptedMessageWithReply]) {
        guard !messages.isEmpty else { return }

        var items = Array(data)
        for message in messages.sorted(by: { $0.id < $1.id }) {
            if let index = items.firstIndex(where: { $0.id == message.id }) {
                items[index] = MessageItem(
                    message,
                    currentUserID: currentUserID,
                    renderID: items[index].renderID
                )
            } else {
                items.append(MessageItem(message, currentUserID: currentUserID))
            }
        }

        let pending = items.filter { $0.id < 0 }
        let confirmed = items.filter { $0.id >= 0 }.sorted { $0.id < $1.id }
        replaceAll(confirmed + pending)
    }

    func sync() async {
        guard let backend, chatID > 0, !isLoading, !isLoadingOlder, !isSyncing else { return }

        let newestID = data.map(\.id).filter { $0 > 0 }.max() ?? 0
        guard newestID > 0 else { return }

        isSyncing = true
        defer { isSyncing = false }

        do {
            let messages = try await backend.syncMessages(chatID: chatID, afterID: newestID)
            guard !messages.isEmpty else { return }

            let existing = Set(data.map(\.id))
            mergeData(with: messages)
            markIncomingAsSeen()

            if let lastNew = messages.filter({ !existing.contains($0.id) }).max(by: { $0.id < $1.id }) {
                onMessageSent?(chatID, lastNew)
            }
        } catch {
            Logger.bloom.error("messages sync failed: \(error, privacy: .public)")
        }
    }

    func loadOlder() async {
        guard let backend, chatID >= 0, !isLoading, !isLoadingOlder, hasMore,
              let oldestID = data.first?.id, oldestID > 0
        else {
            return
        }

        isLoadingOlder = true
        defer { isLoadingOlder = false }

        do {
            let messages = try await backend.messages(chatID: chatID, beforeID: oldestID, sourceType: "auto")
            let existing = Set(data.map(\.id))
            let older = messages
                .filter { !existing.contains($0.id) }
                .sorted { $0.id < $1.id }
            if messages.count < 20 || older.isEmpty {
                hasMore = false
            }
            guard !older.isEmpty else { return }
            // The server can return more than a page; insert the newest 20 and leave the rest in
            // the local store, so a page never dumps dozens of rows into the list at once.
            let page = older.suffix(20)
            prependItems(page.map { MessageItem($0, currentUserID: currentUserID) })
            markIncomingAsSeen()
        } catch {
            Logger.bloom.error("older messages load failed: \(error, privacy: .public)")
        }
    }
}
