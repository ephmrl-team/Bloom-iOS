//
//  ChatPreviewViewController.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// UIKit context-menu preview that reuses the real chat feed controller in a non-scrolling mode.
final class ChatPreviewViewController: UIViewController {
    private let chatID: Int
    private let store: MessagesStore
    private weak var bloomManager: BloomManager?
    private let accent: AppAccent
    private let clearGlass: Bool
    private let fallbackTyping: Bool
    private let fallbackRecording: Bool
    private var chat: ChatResponse
    private let listController = ChatMessageCollectionController()
    private let headerView = ChatPreviewHeaderView()
    private let statusLabel = UILabel()
    private var isRefreshScheduled = false
    private var presenceTimer: Timer?

    init(
        chat: ChatResponse,
        store: MessagesStore,
        width: CGFloat,
        accent: AppAccent,
        clearGlass: Bool,
        bloomManager: BloomManager?,
        isTyping: Bool,
        isRecording: Bool = false
    ) {
        self.chat = chat
        chatID = chat.id
        self.store = store
        self.accent = accent
        self.clearGlass = clearGlass
        self.bloomManager = bloomManager
        fallbackTyping = isTyping
        fallbackRecording = isRecording
        super.init(nibName: nil, bundle: nil)
        preferredContentSize = CGSize(width: width, height: 480)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(Theme.colors.background)
        configureList()
        configureStatusLabel()
        view.addSubview(listController.view)
        listController.didMove(toParent: self)
        view.addSubview(statusLabel)
        view.addSubview(headerView)
        observe()
        refresh()
        loadPreviewIfNeeded()
        schedulePresenceTimer()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        listController.view.frame = view.bounds
        headerView.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 76)
        statusLabel.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        presenceTimer?.invalidate()
        presenceTimer = nil
    }

    private func configureList() {
        listController.previewMode = true
        addChild(listController)
        listController.view.isUserInteractionEnabled = false
        listController.collectionView.isScrollEnabled = false
        listController.collectionView.alwaysBounceVertical = false
    }

    private func configureStatusLabel() {
        statusLabel.font = UIFont.rounded(size: 15, weight: .regular)
        statusLabel.textColor = UIColor(Theme.colors.secondaryText)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.isUserInteractionEnabled = false
    }

    private func loadPreviewIfNeeded() {
        guard store.data.isEmpty, !store.isLoading else { return }
        Task { [weak self] in
            await self?.store.loadPreview()
        }
    }

    private func observe() {
        withObservationTracking {
            _ = store.rowsRevision
            _ = store.rows
            _ = store.lastSeenId
            _ = store.isLoading
            _ = store.loadFailed
            _ = store.unsentMessageIDs
            _ = store.peerIsTyping
            _ = store.peerIsRecording
            _ = bloomManager?.typingChatIDs
            _ = bloomManager?.recordingChatIDs
            _ = bloomManager?.mediaUploadProgress
            _ = bloomManager?.conversations
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.scheduleRefresh()
            }
        }
    }

    private func scheduleRefresh() {
        guard !isRefreshScheduled else { return }
        isRefreshScheduled = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            isRefreshScheduled = false
            refresh()
            observe()
        }
    }

    private func refresh() {
        if let latest = bloomManager?.conversations.first(where: { $0.id == chatID }) {
            chat = latest
        }
        let typing = bloomManager?.typingChatIDs.contains(chatID) ?? (fallbackTyping || store.peerIsTyping)
        let recording = bloomManager?.recordingChatIDs.contains(chatID)
            ?? (fallbackRecording || store.peerIsRecording)
        headerView.configure(chat: chat, accent: accent, isTyping: typing, isRecording: recording)
        updateStatus()
        updateList()
    }

    private func updateList() {
        listController.update(ChatFeedUpdate(
            rows: store.rows,
            appearing: [],
            seenID: store.lastSeenId,
            hasMore: false,
            isLoadingOlder: false,
            lifted: nil,
            unsentIDs: store.unsentMessageIDs,
            uploadProgress: bloomManager?.mediaUploadProgress ?? [:],
            peerIsRecording: store.peerIsRecording,
            accent: accent,
            clearGlass: clearGlass,
            topInset: 0,
            composerHeight: 0,
            rowChange: ChatFeedUpdate.RowChange(
                revision: store.rowsRevision,
                updates: store.rowUpdates,
                removed: store.removedRowIDs,
                structureChanged: store.rowsStructureChanged,
                typingMorph: store.rowsTypingMorph
            )
        ))
    }

    private func updateStatus() {
        if store.loadFailed {
            statusLabel.text = String(localized: "Couldn't load messages")
            statusLabel.isHidden = false
        } else if store.data.isEmpty, !store.isLoading {
            statusLabel.text = String(localized: "No messages yet")
            statusLabel.isHidden = false
        } else {
            statusLabel.isHidden = true
        }
    }

    private func schedulePresenceTimer() {
        presenceTimer?.invalidate()
        presenceTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.headerView.updatePresence()
            }
        }
    }
}
