//
//  AuthSuccessView.swift
//  Bloom
//

import BloomCore
import SwiftUI

struct AuthSuccessView: View {
    let isNewAccount: Bool
    @Environment(AppState.self) private var appState
    @Environment(BloomManager.self) private var bloomManager
    @State private var isKeySaveAlertPresented = false

    private var title: LocalizedStringKey {
        isNewAccount ? "Welcome to Bloom!" : "Welcome back!"
    }

    var body: some View {
        VStack(spacing: Theme.spacing.xl) {
            Spacer()

            Text(title)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)

            Spacer()

            Button("Continue to chats") {
                appState.authenticate()
            }
            .font(.system(.headline, design: .rounded, weight: .semibold))
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("continueToChatsButton")
            .frame(maxWidth: .infinity)
        }
        .padding(Theme.spacing.xxl)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            guard bloomManager.recoveryKeySaveFailed else { return }
            bloomManager.acknowledgeRecoveryKeySaveFailure()
            isKeySaveAlertPresented = true
        }
        .alert("Could Not Save Recovery Key", isPresented: $isKeySaveAlertPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your recovery key wasn't saved to iCloud Keychain. Use your recovery phrase to sign in next time.")
        }
    }
}

#if DEBUG
    #Preview {
        AuthSuccessView(isNewAccount: true)
            .environment(AppState())
            .environment(BloomManager(backend: MockAPI()))
    }
#endif
