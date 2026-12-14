//
//  AuthMnemonicView.swift
//  Bloom
//
//  Created by Аскольд on 14.08.2026.
//

import SwiftUI

struct AuthMnemonicView: View {
    @Environment(BloomManager.self) private var bloomManager
    @Environment(AppState.self) private var appState

    @State private var words: [String] = Array(repeating: "", count: MnemonicPhrase.wordCount)
    @FocusState private var focusedIndex: Int?

    @State private var isLoading = false
    @State private var showErrorAlert = false

    private var isComplete: Bool {
        MnemonicPhrase.isValid(words)
    }

    var body: some View {
        ScrollViewReader { _ in
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: Theme.spacing.md - 2) {
                        Text("Enter mnemonic")
                            .font(.system(size: 32, weight: .bold, design: .rounded))

                        Text("You need to enter 12 words of mnemonic phrase to log in")
                            .font(.system(.headline, design: .rounded, weight: .medium))
                            .foregroundStyle(Theme.colors.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 24)

                    AuthMnemonicInputView(words: $words, focusedIndex: $focusedIndex)
                        .disabled(isLoading)
                }
                .padding(.horizontal, 36)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) {
            AuthMnemonicFooterView(
                isEnabled: isComplete && !isLoading,
                isLoading: isLoading
            ) {
                performLogin()
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .scrollEdgeEffectHidden(true, for: .all)
        .topVariableBlur()
        .ignoresSafeArea(.container, edges: .bottom)
        .onDisappear {
            words = Array(repeating: "", count: MnemonicPhrase.wordCount)
            focusedIndex = nil
        }
        .alert("Could Not Sign In", isPresented: $showErrorAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("We couldn't sign in with this phrase. Check the words or make sure the account exists.")
        }
    }

    private func performLogin() {
        isLoading = true

        let mnemonicPhrase = MnemonicPhrase.phrase(from: words)

        Task {
            let user = await bloomManager.loginUser(recoveryKey: mnemonicPhrase)
            isLoading = false
            if user != nil {
                appState.authenticate()
            } else {
                showErrorAlert = true
            }
        }
    }
}
