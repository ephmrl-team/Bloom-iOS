//
//  ProfileAccountActionsView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Log out and delete account live on the profile screen, each in its own section behind a confirmation.
struct ProfileAccountActionsView: View {
    @Environment(AppState.self) private var appState
    @Environment(BloomManager.self) private var bloomManager

    @State private var isLogoutDialogPresented = false
    @State private var isDeleteDialogPresented = false
    @State private var isDeleteErrorPresented = false

    var body: some View {
        VStack(spacing: Theme.spacing.xxl) {
            SettingsCard {
                row("Log Out") { isLogoutDialogPresented = true }
                    .alert("Log out?", isPresented: $isLogoutDialogPresented) {
                        Button("Log Out", role: .destructive) { logout() }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Save your recovery phrase before you log out. Without it you cannot sign in again.")
                    }
            }

            SettingsCard {
                row("Delete Account") { isDeleteDialogPresented = true }
                    .alert("Delete account?", isPresented: $isDeleteDialogPresented) {
                        Button("Delete Account", role: .destructive) { deleteAccount() }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Your account, chats and keys are deleted for good. This cannot be undone.")
                    }
            }
        }
        .alert("Couldn't delete account", isPresented: $isDeleteErrorPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check your connection and try again.")
        }
    }

    private func row(_ title: LocalizedStringKey, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            SettingsRowView(title: title, titleColor: Theme.colors.accentRed) {
                SettingsChevron()
            }
            .settingsCardRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func logout() {
        Task {
            await bloomManager.logout()
            appState.logout()
        }
    }

    private func deleteAccount() {
        Task {
            if await bloomManager.deleteAccount() {
                appState.logout()
            } else {
                isDeleteErrorPresented = true
            }
        }
    }
}
