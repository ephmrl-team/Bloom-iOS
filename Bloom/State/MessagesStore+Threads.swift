//
//  MessagesStore+Threads.swift
//  Bloom
//

import DequeModule
import Foundation

extension MessagesStore {
    /// The server stores threads flat, but older rows may not carry `thread_root_id`.
    /// Walk their `reply_to` chain to the loaded root so replying joins the real thread.
    /// Returns the render ids of the rows whose root changed.
    @discardableResult
    func resolveThreadRootsInPlace() -> Set<UUID> {
        guard data.contains(where: { $0.id > 0 && $0.replyToID != nil }) else { return [] }
        var byID: [Int: MessageItem] = [:]
        for item in data where item.id > 0 {
            byID[item.id] = item
        }
        var roots: [Int: Int] = [:]
        var changed: Set<UUID> = []
        for index in data.indices {
            let item = data[index]
            guard item.id > 0, let parentID = item.replyToID, parentID != item.id else { continue }
            // A server root is authoritative unless it points at a loaded reply.
            if let rootID = item.threadRootID, byID[rootID]?.threadRootID == nil {
                continue
            }
            var path = Set<Int>()
            guard let root = threadRoot(of: item.id, byID: byID, roots: &roots, path: &path),
                  root != item.id
            else { continue }
            let updated = item.withThreadRootID(root)
            data[index] = updated
            byID[item.id] = updated
            changed.insert(item.renderID)
        }
        return changed
    }

    /// Resolves one appended row without scanning the whole history.
    func resolveThreadRoot(for item: MessageItem) -> MessageItem {
        guard item.id > 0, let parentID = item.replyToID, parentID != item.id else { return item }
        if let rootID = item.threadRootID, message(withID: rootID)?.threadRootID == nil {
            return item
        }
        var current = item
        var path = Set<Int>()
        while path.insert(current.id).inserted {
            guard let nextID = current.replyToID, nextID != current.id else {
                let root = current.threadRootID ?? current.id
                return root == item.id ? item : item.withThreadRootID(root)
            }
            let parent = nextID == item.id ? item : message(withID: nextID)
            guard let parent else {
                let root = current.threadRootID ?? nextID
                return root == item.id ? item : item.withThreadRootID(root)
            }
            current = parent
        }
        let root = current.threadRootID ?? current.id
        return root == item.id ? item : item.withThreadRootID(root)
    }

    /// Follows `reply_to` up to the first loaded root; memoized and cycle-guarded.
    func threadRoot(
        of id: Int,
        byID: [Int: MessageItem],
        roots: inout [Int: Int],
        path: inout Set<Int>
    ) -> Int? {
        if let cached = roots[id] {
            return cached
        }
        guard let item = byID[id] else { return nil }
        guard let parentID = item.replyToID, parentID != id, path.insert(id).inserted else {
            let root = item.threadRootID ?? id
            roots[id] = root
            return root
        }
        if byID[parentID] != nil {
            guard let root = threadRoot(of: parentID, byID: byID, roots: &roots, path: &path) else {
                return nil
            }
            roots[id] = root
            return root
        }
        let root = item.threadRootID ?? parentID
        roots[id] = root
        return root
    }
}
