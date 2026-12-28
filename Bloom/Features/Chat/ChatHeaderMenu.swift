//
//  ChatHeaderMenu.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// The chat header options menu: mute, export, delete, block and report.
struct ChatHeaderMenu: View {
    let chat: ChatResponse?
    let chatID: Int

    @Environment(BloomManager.self) private var bloomManager
    @Environment(Router.self) private var router
    @State private var activeAlert: ChatHeaderAlert?
    @State private var isBlocked = false

    private var peerID: String? {
        chat?.recipient?.id
    }

    private var isMuted: Bool {
        chat?.isMuted == true
    }

    private var canMute: Bool {
        chat != nil && chatID >= 0
    }

    private var canExport: Bool {
        chat != nil && chatID >= 0
    }

    private var canModerate: Bool {
        peerID != nil
    }

    private var muteTitle: LocalizedStringKey {
        isMuted ? "Unmute" : "Mute"
    }

    private var blockTitle: LocalizedStringKey {
        isBlocked ? "Unblock" : "Block"
    }

    private var name: String {
        chat?.recipient?.displayName ?? chat?.recipient?.username ?? chat?.title ?? String(localized: "Chat")
    }

    var body: some View {
        Menu {
            menuItems
        } label: {
            Image("dots.row")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 28)
        }
        .tint(Theme.colors.text)
        .accessibilityLabel("Chat options")
        .accessibilityIdentifier("chatOptionsButton")
        .task(id: peerID) {
            await loadBlocked()
        }
        .chatHeaderAlerts(
            activeAlert: $activeAlert,
            name: name,
            onAction: handle
        )
    }

    @ViewBuilder
    private var menuItems: some View {
        Section {
            Button(action: toggleMute) {
                Label(muteTitle, image: isMuted ? "bell.slashed" : "bell")
            }
            .disabled(!canMute)

            Button {
                activeAlert = .exportFormat
            } label: {
                Label("Export chat", image: "chat.bubble.badge.arrow")
            }
            .disabled(!canExport)
        }

        Section {
            Button(role: isBlocked ? nil : .destructive) {
                if isBlocked {
                    setBlocked(false)
                } else {
                    activeAlert = .block
                }
            } label: {
                Label(blockTitle, image: "x.circle")
            }
            .disabled(!canModerate)

            Button(role: .destructive) {
                activeAlert = .report
            } label: {
                Label("Report", image: "shield")
            }
            .disabled(!canModerate)
        }

        Section {
            Button(role: .destructive) {
                activeAlert = .delete
            } label: {
                Label("Delete chat", image: "trash")
            }
            .disabled(chat == nil)
        }
    }

    private func handle(_ action: ChatHeaderAction) {
        switch action {
        case let .delete(forEveryone):
            delete(forEveryone: forEveryone)
        case .block:
            setBlocked(true)
        case let .report(reason):
            report(reason)
        case let .export(format):
            export(format)
        }
    }

    private func loadBlocked() async {
        guard let peerID else {
            isBlocked = false
            return
        }
        isBlocked = await bloomManager.isUserBlocked(id: peerID)
    }

    private func toggleMute() {
        guard let chat, canMute else { return }
        Task {
            await bloomManager.setChatMuted(chatID: chat.id, isMuted: !chat.isMuted)
        }
    }

    private func delete(forEveryone: Bool) {
        let targetID = chat?.id ?? chatID
        Task {
            if await bloomManager.deleteChat(targetID, forEveryone: forEveryone) {
                router.pop()
            } else {
                activeAlert = .failure
            }
        }
    }

    private func setBlocked(_ blocked: Bool) {
        guard let peerID else { return }
        Task {
            let changed = blocked
                ? await bloomManager.blockUser(id: peerID)
                : await bloomManager.unblockUser(id: peerID)
            if changed {
                isBlocked = blocked
            } else {
                activeAlert = .failure
            }
        }
    }

    private func report(_ reason: ReportReason) {
        guard let peerID else { return }
        Task {
            let reported = await bloomManager.reportUser(id: peerID, reason: reason.rawValue)
            activeAlert = reported ? .reportSent : .failure
        }
    }

    private func export(_ format: ChatExportFormat) {
        let targetID = chat?.id ?? chatID
        Task {
            let outcome = await ChatExportRunner.export(
                chatID: targetID,
                format: format,
                manager: bloomManager
            )
            switch outcome {
            case .shared: break
            case .empty: activeAlert = .exportEmpty
            case .failed: activeAlert = .exportFailed
            }
        }
    }
}
