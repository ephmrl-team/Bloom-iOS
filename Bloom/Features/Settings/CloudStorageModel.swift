//
//  CloudStorageModel.swift
//  Bloom
//

import BloomCore
import Foundation
import Observation

/// State for the cloud file list, its edit mode and multi-selection deletion.
@MainActor
@Observable
final class CloudStorageModel {
    var files: [MediaFile] = []
    var hasMore = false
    var nextCursor: Int64?
    var isLoading = true
    var isLoadingMore = false
    var loadFailed = false
    var isEditing = false
    var selectedIDs: Set<Int64> = []
    var isDeleting = false

    var hasSelection: Bool {
        !selectedIDs.isEmpty
    }

    func reload(using bloomManager: BloomManager) async {
        isLoading = true
        loadFailed = false
        if let list = await bloomManager.mediaFiles(limit: 50, beforeID: 0) {
            files = list.items
            hasMore = list.hasMore
            nextCursor = list.nextCursor
        } else {
            files = []
            hasMore = false
            nextCursor = nil
            loadFailed = true
        }
        isLoading = false
    }

    func loadMore(using bloomManager: BloomManager) async {
        guard !isLoadingMore, hasMore else { return }
        isLoadingMore = true
        let cursor = nextCursor ?? files.last?.id ?? 0
        if let list = await bloomManager.mediaFiles(limit: 50, beforeID: cursor) {
            files.append(contentsOf: list.items)
            hasMore = list.hasMore
            nextCursor = list.nextCursor
        }
        isLoadingMore = false
    }

    func beginEditing() {
        selectedIDs.removeAll()
        isEditing = true
    }

    func endEditing() {
        selectedIDs.removeAll()
        isEditing = false
    }

    func toggleSelection(_ file: MediaFile) {
        if selectedIDs.contains(file.id) {
            selectedIDs.remove(file.id)
        } else {
            selectedIDs.insert(file.id)
        }
    }

    func deleteSelected(using bloomManager: BloomManager) async -> Bool {
        let targets = files.filter { selectedIDs.contains($0.id) }
        guard !targets.isEmpty else { return true }
        isDeleting = true
        defer { isDeleting = false }
        var allSucceeded = true
        for file in targets {
            if await bloomManager.deleteMediaFile(uploadID: file.id) {
                files.removeAll { $0.id == file.id }
                selectedIDs.remove(file.id)
            } else {
                allSucceeded = false
            }
        }
        if files.isEmpty {
            isEditing = false
        }
        return allSucceeded
    }
}
