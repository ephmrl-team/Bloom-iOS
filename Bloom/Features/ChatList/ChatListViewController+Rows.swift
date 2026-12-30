//
//  ChatListViewController+Rows.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatListViewController {
    func pinnedBackgroundFrame(offset: CGFloat) -> CGRect? {
        if pinnedCount == 0 {
            guard pinTint > 0 else { return nil }
            return CGRect(x: 0, y: 0, width: tableView.bounds.width, height: topInset)
        }
        let height = topInset + CGFloat(pinnedCount) * ChatListLayout.rowHeight - offset
        guard height > 0 else { return nil }
        return CGRect(x: 0, y: 0, width: tableView.bounds.width, height: height)
    }

    func layoutPinnedBackground(offset: CGFloat) {
        guard let frame = pinnedBackgroundFrame(offset: offset) else {
            pinnedBackgroundView.isHidden = true
            return
        }
        pinnedBackgroundView.isHidden = false
        if pinnedBackgroundView.frame != frame {
            pinnedBackgroundView.frame = frame
        }
    }

    func applySnapshot(_ snapshot: ChatListSnapshot) {
        let newRows = makeRows(snapshot)
        let oldRows = rows
        let oldIDs = oldRows.map(\.chatID)
        let newIDs = newRows.map(\.chatID)
        let oldPinned = oldRows.filter(\.isPinned).map(\.chatID)
        let newPinned = newRows.filter(\.isPinned).map(\.chatID)
        let oldRects = visibleRowRects(for: oldRows)
        rows = newRows
        pinnedCount = newPinned.count
        if oldIDs != newIDs {
            if let removedIndex = deletionIndex(from: oldIDs, to: newIDs) {
                applyDeletion(at: removedIndex, snapshot: snapshot)
            } else if !oldIDs.isEmpty, oldPinned != newPinned, !snapshot.reduceMotion,
                      let move = singleMove(from: oldIDs, to: newIDs)
            {
                applyMove(from: move.0, to: move.1, oldRects: oldRects, snapshot: snapshot)
            } else {
                tableView.reloadData()
            }
        } else {
            reconfigureVisibleCells(snapshot: snapshot, changedIDs: changedIDs(from: oldRows, to: newRows))
        }
        updatePinTint(pinned: !newPinned.isEmpty, reduceMotion: snapshot.reduceMotion)
    }

    private func changedIDs(from old: [ChatListRowModel], to new: [ChatListRowModel]) -> Set<Int> {
        Set(zip(old, new).compactMap { old, new in old == new ? nil : new.chatID })
    }

    private func singleMove(from oldIDs: [Int], to newIDs: [Int]) -> (Int, Int)? {
        guard oldIDs.count == newIDs.count,
              let mismatch = oldIDs.indices.first(where: { oldIDs[$0] != newIDs[$0] })
        else {
            return nil
        }
        for id in [newIDs[mismatch], oldIDs[mismatch]] {
            guard let oldIndex = oldIDs.firstIndex(of: id),
                  let newIndex = newIDs.firstIndex(of: id)
            else {
                continue
            }
            var oldWithout = oldIDs
            var newWithout = newIDs
            oldWithout.remove(at: oldIndex)
            newWithout.remove(at: newIndex)
            if oldWithout == newWithout {
                return (oldIndex, newIndex)
            }
        }
        return nil
    }

    func reconfigureVisibleCells(snapshot: ChatListSnapshot, changedIDs: Set<Int>? = nil) {
        let appearanceChanged = lastAppliedAccent != snapshot.accent
            || lastAppliedReduceMotion != snapshot.reduceMotion
        lastAppliedAccent = snapshot.accent
        lastAppliedReduceMotion = snapshot.reduceMotion
        let filter = appearanceChanged ? nil : changedIDs
        for indexPath in tableView.indexPathsForVisibleRows ?? [] {
            guard let cell = tableView.cellForRow(at: indexPath) as? ChatListCell,
                  let model = row(at: indexPath),
                  filter?.contains(model.chatID) ?? true
            else {
                continue
            }
            cell.configure(model: model, accent: snapshot.accent, reduceMotion: snapshot.reduceMotion)
        }
    }

    func makeRows(_ snapshot: ChatListSnapshot) -> [ChatListRowModel] {
        snapshot.chats.map { makeRow(for: $0, snapshot: snapshot) }
    }

    private func makeRow(for chat: ChatResponse, snapshot: ChatListSnapshot) -> ChatListRowModel {
        let pending = snapshot.activeChatID == chat.id ? snapshot.pendingMessage : nil
        let last = lastMessagePreview(pending: pending, chat: chat)
        let draft = pending == nil ? snapshot.drafts[chat.id] : nil
        let receipt = receipt(for: chat, pending: pending, currentUserID: snapshot.currentUserID)
        return ChatListRowModel(
            chat: chat,
            chatID: chat.id,
            name: displayName(for: chat),
            lastMessage: last.text,
            isVoiceMessage: last.isVoice,
            draftText: draft?.isEmpty == false ? draft : nil,
            time: formatTime(from: chat.lastMessage?.timestamp),
            isMuted: chat.isMuted,
            isTyping: snapshot.typingChatIDs.contains(chat.id),
            isRecording: snapshot.recordingChatIDs.contains(chat.id),
            unreadCount: chat.unreadCount,
            receipt: receipt,
            isPinned: chat.isPinned,
            showsPinIcon: chat.isPinned && chat.unreadCount == 0,
            avatarImage: chat.recipient?.avatar,
            avatarThumbhash: chat.recipient?.avatarThumbhash,
            avatarID: chat.recipient?.id ?? String(chat.id),
            avatarSeed: chat.recipient?.username ?? String(chat.id)
        )
    }

    private func lastMessagePreview(
        pending: MessageItem?,
        chat: ChatResponse
    ) -> (text: String, isVoice: Bool) {
        let attachments = pending?.attachments ?? chat.lastMessage?.message.attachments ?? []
        if attachments.contains(where: { $0.kind == "voice" }) {
            return (String(localized: "Voice message"), true)
        }
        let text = pending?.content
            ?? chat.lastMessage?.content
            ?? String(localized: "No messages")
        return (text, false)
    }

    private func displayName(for chat: ChatResponse) -> String {
        chat.recipient?.displayName ?? chat.recipient?.username ?? String(localized: "Unknown")
    }

    func receipt(
        for chat: ChatResponse,
        pending: MessageItem?,
        currentUserID: String
    ) -> ChatListRowModel.Receipt? {
        if pending != nil {
            return .sending
        }
        let userID = currentUserID.isEmpty ? (chat.me?.id ?? "") : currentUserID
        guard let last = chat.lastMessage, last.authorId == userID else { return nil }
        return last.seen == nil ? .sent : .read
    }

    func formatTime(from timestamp: Int64?) -> String {
        guard let timestamp else { return "" }
        let now = Date()
        let today = Calendar.current.startOfDay(for: now)
        if today != timeCacheDay {
            timeCache.removeAll(keepingCapacity: true)
            timeCacheDay = today
        }
        if let cached = timeCache[timestamp] {
            return cached
        }
        if timeCache.count > 2000 {
            timeCache.removeAll(keepingCapacity: true)
        }
        let text = formattedTime(timestamp: timestamp, now: now)
        timeCache[timestamp] = text
        return text
    }

    private func formattedTime(timestamp: Int64, now: Date) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
        let age = now.timeIntervalSince(date)
        if age < 86400 {
            return date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        }
        if age < 604_800 {
            return date.formatted(.dateTime.weekday(.abbreviated))
        }
        if age < 31_536_000 {
            return date.formatted(.dateTime.day().month(.abbreviated))
        }
        return date.formatted(.dateTime.day().month(.abbreviated).year(.twoDigits))
    }
}
