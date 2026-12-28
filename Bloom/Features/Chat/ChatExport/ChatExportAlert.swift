//
//  ChatExportAlert.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Presents the chat export format alert and the system share sheet.
struct ChatExportAlert: ViewModifier {
    @Binding var isPresented: Bool
    let chatID: Int

    @Environment(BloomManager.self) private var bloomManager
    @State private var activeAlert: ActiveAlert?

    private enum ActiveAlert: Identifiable {
        case format
        case empty
        case failed

        var id: String {
            switch self {
            case .format: "format"
            case .empty: "empty"
            case .failed: "failed"
            }
        }

        var title: LocalizedStringKey {
            switch self {
            case .format: "Export chat history"
            case .empty: "This chat has no messages yet."
            case .failed: "Couldn't prepare the file"
            }
        }
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { activeAlert != nil },
            set: { presented in
                if !presented {
                    activeAlert = nil
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, presented in
                guard presented else { return }
                isPresented = false
                activeAlert = .format
            }
            .alert(activeAlert?.title ?? "", isPresented: alertBinding) {
                alertActions
            } message: {
                if activeAlert == .format {
                    Text("Export format:")
                }
            }
    }

    @ViewBuilder
    private var alertActions: some View {
        switch activeAlert {
        case .format:
            Button("JSON") { export(.json) }
            Button("Text") { export(.text) }
            Button("Cancel", role: .cancel) {}
        case .empty, .failed:
            Button("OK", role: .cancel) {}
        case nil:
            EmptyView()
        }
    }

    private func export(_ format: ChatExportFormat) {
        let chatID = chatID
        let manager = bloomManager
        Task {
            let outcome = await ChatExportRunner.export(
                chatID: chatID,
                format: format,
                manager: manager
            )
            switch outcome {
            case .shared:
                break
            case .empty:
                activeAlert = .empty
            case .failed:
                activeAlert = .failed
            }
        }
    }
}

extension View {
    func chatExportAlert(isPresented: Binding<Bool>, chatID: Int) -> some View {
        modifier(ChatExportAlert(isPresented: isPresented, chatID: chatID))
    }
}
