//
//  ChatExportView.swift
//  Bloom
//

import OSLog
import SwiftUI

struct ChatExportView: View {
    private enum Phase {
        case preparing
        case ready(URL)
        case empty
        case failed
    }

    @Environment(BloomManager.self) private var bloomManager
    @Environment(Router.self) private var router
    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    @State private var phase: Phase = .preparing
    @State private var sheetTop: CGFloat = 0
    @State private var contentBottom: CGFloat = 0

    private var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }

    private var store: MessagesStore? {
        bloomManager.activeMessagesStore
    }

    private var title: String {
        guard let store else { return String(localized: "Chat") }
        return store.chat?.title ?? store.chat?.recipient?.displayName ?? String(localized: "Chat")
    }

    private var messageCount: Int {
        store?.data.filter { !$0.isTyping }.count ?? 0
    }

    private var estimatedBytes: Int {
        store.map { ChatExport.estimatedBytes($0.data) } ?? 0
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                header
                action
                    .padding(.horizontal, Theme.spacing.xxl)
                    .padding(.top, Theme.spacing.xl)
                    // The system keeps ~14 pt of its own below the measured detent, so this
                    // leaves the button the same 24 pt gap it has on the sides.
                    .padding(.bottom, 10)
            }
            .fontDesign(.rounded)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { bottom in
                contentBottom = bottom
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    ToolbarTitle(title: "Export chat")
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
            .task { await prepare() }
        }
        .background {
            GeometryReader { _ in
                Color.clear
                    .onGeometryChange(for: CGFloat.self) { sheet in
                        sheet.frame(in: .global).minY
                    } action: { top in
                        sheetTop = top
                    }
            }
        }
        .presentationDetents([.height(max(contentBottom - sheetTop, 1))])
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.xs) {
            Text(title)
                .font(.headline)
                .lineLimit(1)
            (Text("Messages: \(messageCount)")
                + Text(" · ")
                + Text(verbatim: ChatExport.sizeText(estimatedBytes)))
                .font(.subheadline)
                .foregroundStyle(Theme.colors.secondaryText)
        }
        .padding(.horizontal, Theme.spacing.xxl)
        .padding(.top, Theme.spacing.md)
    }

    @ViewBuilder private var action: some View {
        switch phase {
        case .preparing:
            ProgressView().frame(maxWidth: .infinity)
        case let .ready(file):
            ShareLink(item: file) {
                Text("Export")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(accent.contentColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .contentShape(Capsule())
                    .glassEffect(
                        (clearGlass ? Glass.clear : Glass.regular)
                            .interactive()
                            .tint(Theme.colors.primary),
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
        case .empty:
            Text("This chat has no messages yet.")
                .font(.subheadline)
                .foregroundStyle(Theme.colors.secondaryText)
        case .failed:
            VStack(alignment: .leading, spacing: Theme.spacing.md) {
                Text("Couldn't prepare the file")
                    .font(.subheadline)
                    .foregroundStyle(Theme.colors.secondaryText)
                Button("Try again") {
                    phase = .preparing
                    Task { await prepare() }
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func prepare() async {
        guard let store else {
            phase = .failed
            return
        }
        var loaded = store.data.count
        while store.hasMore {
            await store.loadOlder()
            guard store.data.count != loaded else { break }
            loaded = store.data.count
        }
        let messages = store.data.filter { !$0.isTyping }
        guard !messages.isEmpty else {
            phase = .empty
            return
        }
        let title = title
        do {
            let file = try await Task.detached(priority: .userInitiated) {
                try ChatExport.file(title: title, messages: Array(messages))
            }.value
            phase = .ready(file)
        } catch {
            Logger.bloom.error("chat export failed: \(error.localizedDescription)")
            phase = .failed
        }
    }
}
