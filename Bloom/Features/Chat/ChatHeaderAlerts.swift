//
//  ChatHeaderAlerts.swift
//  Bloom
//

import BloomCore
import SwiftUI

enum ChatHeaderAlert: String, Identifiable {
    case delete, block, report, reportSent, exportFormat, exportEmpty, exportFailed, failure

    var id: String {
        rawValue
    }

    var title: LocalizedStringKey {
        switch self {
        case .delete: "Delete chat?"
        case .block: "Block user?"
        case .report: "Report user"
        case .reportSent: "Report sent"
        case .exportFormat: "Export chat history"
        case .exportEmpty: "This chat has no messages yet."
        case .exportFailed: "Couldn't prepare the file"
        case .failure: "Action failed. Try again."
        }
    }
}

enum ChatHeaderAction {
    case delete(Bool)
    case block
    case report(ReportReason)
    case export(ChatExportFormat)
}

struct ChatHeaderAlerts: ViewModifier {
    @Binding var activeAlert: ChatHeaderAlert?
    let name: String
    let onAction: (ChatHeaderAction) -> Void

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
            .alert(activeAlert?.title ?? "", isPresented: alertBinding) {
                alertActions
            } message: {
                alertMessage
            }
    }

    @ViewBuilder
    private var alertActions: some View {
        switch activeAlert {
        case .delete:
            Button("Delete for everyone", role: .destructive) { onAction(.delete(true)) }
            Button("Delete for me", role: .destructive) { onAction(.delete(false)) }
            Button("Cancel", role: .cancel) {}
        case .block:
            Button("Block", role: .destructive) { onAction(.block) }
            Button("Cancel", role: .cancel) {}
        case .report:
            ForEach(ReportReason.allCases, id: \.self) { reason in
                Button(reason.title) { onAction(.report(reason)) }
            }
            Button("Cancel", role: .cancel) {}
        case .exportFormat:
            Button("JSON") { onAction(.export(.json)) }
            Button("Text") { onAction(.export(.text)) }
            Button("Cancel", role: .cancel) {}
        case .reportSent, .exportEmpty, .exportFailed, .failure:
            Button("OK", role: .cancel) {}
        case nil:
            EmptyView()
        }
    }

    @ViewBuilder
    private var alertMessage: some View {
        switch activeAlert {
        case .block:
            Text("You will no longer see messages from this person.")
        case .report:
            Text("The report goes to the Bloom team. \(name) is not told about it.")
        case .exportFormat:
            Text("Export format:")
        case .failure:
            Text("Check your connection and try again.")
        case .delete, .reportSent, .exportEmpty, .exportFailed, nil:
            EmptyView()
        }
    }
}

extension View {
    func chatHeaderAlerts(
        activeAlert: Binding<ChatHeaderAlert?>,
        name: String,
        onAction: @escaping (ChatHeaderAction) -> Void
    ) -> some View {
        modifier(
            ChatHeaderAlerts(
                activeAlert: activeAlert,
                name: name,
                onAction: onAction
            )
        )
    }
}
