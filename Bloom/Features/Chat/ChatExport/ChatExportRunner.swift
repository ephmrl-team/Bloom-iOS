//
//  ChatExportRunner.swift
//  Bloom
//

import BloomCore
import OSLog
import UIKit

/// Builds a chat export file and hands it to the system share sheet.
@MainActor
enum ChatExportRunner {
    enum Outcome {
        case shared
        case empty
        case failed
    }

    static func export(
        chatID: Int,
        format: ChatExportFormat,
        manager: BloomManager
    ) async -> Outcome {
        let store = exportStore(chatID: chatID, manager: manager)
        guard let messages = await store.exportMessages() else { return .failed }
        let filtered = messages.filter { !$0.isTyping }
        guard !filtered.isEmpty else { return .empty }
        let title = chatTitle(chatID: chatID, manager: manager)
        do {
            let file = try await Task.detached(priority: .userInitiated) {
                try ChatExport.file(title: title, format: format, messages: filtered)
            }.value
            // Wait for the format alert to finish dismissing before presenting the share sheet.
            try? await Task.sleep(for: .milliseconds(300))
            guard present(file: file) else {
                ChatExport.removeFile(at: file)
                return .failed
            }
            return .shared
        } catch {
            Logger.bloom.error("chat export failed: \(error.localizedDescription)")
            return .failed
        }
    }

    private static func exportStore(chatID: Int, manager: BloomManager) -> MessagesStore {
        if let active = manager.activeMessagesStore, active.chatID == chatID {
            return active
        }
        if let last = manager.lastMessagesStore, last.chatID == chatID {
            return last
        }
        return manager.makeMessagesStore(chatID: chatID)
    }

    private static func chatTitle(chatID: Int, manager: BloomManager) -> String {
        let chat = manager.conversations.first { $0.id == chatID }
        return chat?.title ?? chat?.recipient?.displayName ?? String(localized: "Chat")
    }

    private static func present(file: URL) -> Bool {
        guard let controller = topViewController() else { return false }
        let activity = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        activity.completionWithItemsHandler = { _, _, _, _ in
            Task { @MainActor in
                ChatExport.removeFile(at: file)
            }
        }
        if let popover = activity.popoverPresentationController {
            popover.sourceView = controller.view
            popover.sourceRect = CGRect(
                x: controller.view.bounds.midX,
                y: controller.view.bounds.midY,
                width: 1,
                height: 1
            )
        }
        controller.present(activity, animated: true)
        return true
    }

    private static func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
        var controller = window?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller
    }
}
