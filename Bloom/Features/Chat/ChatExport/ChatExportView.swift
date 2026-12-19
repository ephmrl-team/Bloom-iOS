//
//  ChatExportView.swift
//  Bloom
//

import BloomCore
import OSLog
import SwiftUI

struct ChatExportView: View {
    let chatID: Int

    private enum Phase {
        case preparing
        case ready(URL)
        case empty
        case failed
    }

    private enum Layout {
        static let buttonHeight: CGFloat = 52
    }

    @Environment(BloomManager.self) private var bloomManager
    @Environment(Router.self) private var router
    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    @State private var phase: Phase = .preparing
    @State private var format: ChatExportFormat = .json
    @State private var messageCount: Int?
    @State private var fileSize: Int?
    @State private var generatedFile: URL?
    @State private var prepareGeneration = 0

    private var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }

    private var title: String {
        let chat = bloomManager.conversations.first { $0.id == chatID }
        return chat?.title ?? chat?.recipient?.displayName ?? String(localized: "Chat")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    content
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .scrollEdgeEffectHidden(true, for: .all)
                action
                    .padding(.horizontal, Theme.spacing.xxxl)
                    .padding(.top, Theme.spacing.md)
                    .padding(.bottom, Theme.spacing.xxxl)
            }
            .fontDesign(.rounded)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar { toolbar }
            .topVariableBlur(color: Theme.colors.secondaryBackground)
            .task(id: format) { await prepare() }
            .onDisappear {
                prepareGeneration += 1
                discardGeneratedFile()
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .presentationDetents([.large])
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.xxxl) {
            ChatExportIllustration()
            ChatExportStatsView(
                format: $format,
                messageCount: messageCount,
                fileSize: fileSize,
                status: status
            )
        }
        .padding(Theme.spacing.xxxl)
    }

    private var status: LocalizedStringKey? {
        switch phase {
        case .preparing, .ready: nil
        case .empty: "This chat has no messages yet."
        case .failed: "Couldn't prepare the file"
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            ToolbarTitle(title: "Export chat history")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                router.dismissModal()
            } label: {
                Image("x.mark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 28, height: 28)
                    .foregroundStyle(Theme.colors.text)
            }
            .tint(Theme.colors.text)
            .accessibilityLabel("Close")
            .accessibilityIdentifier("chatExportCloseButton")
        }
    }

    @ViewBuilder
    private var action: some View {
        switch phase {
        case .preparing:
            ProgressView()
                .frame(maxWidth: .infinity)
                .frame(height: Layout.buttonHeight)
        case let .ready(file):
            ShareLink(item: file) {
                exportLabel("Export chat")
            }
            .buttonStyle(.plain)
        case .empty:
            exportLabel("Export chat")
                .opacity(0.4)
                .allowsHitTesting(false)
        case .failed:
            Button {
                Task { await prepare() }
            } label: {
                exportLabel("Try again")
            }
            .buttonStyle(.plain)
        }
    }

    private func exportLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.system(size: 18, weight: .semibold, design: .rounded))
            .foregroundStyle(accent.contentColor)
            .frame(maxWidth: .infinity)
            .frame(height: Layout.buttonHeight)
            .contentShape(Capsule())
            .glassEffect(
                (clearGlass ? Glass.clear : Glass.regular)
                    .interactive()
                    .tint(Theme.colors.primary),
                in: Capsule()
            )
    }
}

private extension ChatExportView {
    func prepare() async {
        prepareGeneration += 1
        let generation = prepareGeneration
        discardGeneratedFile()
        let store = exportStore()
        let selected = format
        phase = .preparing
        messageCount = nil
        fileSize = nil
        guard let messages = await store.exportMessages() else {
            guard !Task.isCancelled, generation == prepareGeneration else { return }
            phase = .failed
            return
        }
        guard !Task.isCancelled, generation == prepareGeneration else { return }
        await render(messages.filter { !$0.isTyping }, format: selected, generation: generation)
    }

    func exportStore() -> MessagesStore {
        if let active = bloomManager.activeMessagesStore, active.chatID == chatID {
            return active
        }
        if let last = bloomManager.lastMessagesStore, last.chatID == chatID {
            return last
        }
        return bloomManager.makeMessagesStore(chatID: chatID)
    }

    func render(_ messages: [MessageItem], format: ChatExportFormat, generation: Int) async {
        guard !messages.isEmpty else {
            guard !Task.isCancelled, generation == prepareGeneration else { return }
            phase = .empty
            return
        }
        let title = title
        do {
            let task = Task.detached(priority: .userInitiated) {
                try Self.exportFile(title: title, format: format, messages: messages)
            }
            let result = try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                task.cancel()
            }
            guard !Task.isCancelled, generation == prepareGeneration else {
                ChatExport.removeFile(at: result.0)
                return
            }
            applyExportResult(result, count: messages.count)
        } catch {
            guard !Task.isCancelled, generation == prepareGeneration else { return }
            Logger.bloom.error("chat export failed: \(error.localizedDescription)")
            phase = .failed
        }
    }

    nonisolated static func exportFile(
        title: String,
        format: ChatExportFormat,
        messages: [MessageItem]
    ) throws -> (URL, Int) {
        let file = try ChatExport.file(title: title, format: format, messages: messages)
        let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        return (file, size)
    }

    func applyExportResult(_ result: (URL, Int), count: Int) {
        messageCount = count
        fileSize = result.1
        generatedFile = result.0
        phase = .ready(result.0)
    }

    func discardGeneratedFile() {
        if let generatedFile {
            ChatExport.removeFile(at: generatedFile)
        }
        generatedFile = nil
    }
}

#if DEBUG
    #Preview {
        ChatExportView(chatID: 1)
            .environment(Router())
            .environment(BloomManager(backend: MockAPI()))
    }
#endif
