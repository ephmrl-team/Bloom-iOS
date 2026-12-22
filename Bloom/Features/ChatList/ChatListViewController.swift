//
//  ChatListViewController.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// The chat list: a plain table view with fixed metrics, driven directly by BloomManager snapshots.
final class ChatListViewController: UIViewController {
    let bloomManager: BloomManager
    let router: Router
    let tableView = UITableView(frame: .zero, style: .plain)
    private let blurOverlay = ChatListBlurOverlayView()
    private let headerBlock = UIView()
    let pinnedBackgroundView = ChatListPinnedBackgroundView()
    var rows: [ChatListRowModel] = []
    var snapshot: ChatListSnapshot?
    private var lastSnapshot: ChatListSnapshot?
    var topInset: CGFloat = 0
    private var bottomInset: CGFloat = 0
    var pinTint: CGFloat = 0
    var hasAppliedPinTint = false
    var pinDisplayLink: CADisplayLink?
    var pinFrom: CGFloat = 0
    var pinTo: CGFloat = 0
    var pinStart: CFTimeInterval = 0
    var timeCache: [Int64: String] = [:]
    var lastAppliedAccent: AppAccent?
    var lastAppliedReduceMotion = false
    var timeCacheDay = Date.distantPast
    var prefetchTasks: [Int: Task<Void, Never>] = [:]
    var pinnedCount = 0
    var isAnimatingMove = false
    var pendingContextMenuAction: (() -> Void)?
    var isContextMenuPresented = false
    var isContextMenuDismissing = false
    private var lastOverlayFill: CGFloat = .nan
    private var lastOverlayTint: CGFloat = .nan
    private var lastOverlayTopInset: CGFloat = .nan

    init(bloomManager: BloomManager, router: Router) {
        self.bloomManager = bloomManager
        self.router = router
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(Theme.colors.background)
        pinnedBackgroundView.isHidden = true
        view.addSubview(pinnedBackgroundView)
        configureTableView()
        configureHeader()
        refreshOverlayColors()
        blurOverlay.frame = view.bounds
        blurOverlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(blurOverlay)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (controller: Self, _: UITraitCollection) in
            controller.refreshForTraitChange()
        }
        if let snapshot {
            applySnapshot(snapshot)
        }
        updateOverlay()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        tableView.frame = view.bounds
        blurOverlay.frame = view.bounds
        layoutHeader()
        updateOverlay()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopPinTween()
    }

    func update(snapshot: ChatListSnapshot, topInset: CGFloat, bottomInset: CGFloat) {
        let snapshotChanged = snapshot != lastSnapshot
        let insetsChanged = topInset != self.topInset || bottomInset != self.bottomInset
        guard snapshotChanged || insetsChanged else { return }
        self.topInset = topInset
        self.bottomInset = bottomInset
        applyInsets()
        if snapshotChanged {
            lastSnapshot = snapshot
            self.snapshot = snapshot
            applySnapshot(snapshot)
        }
        updateOverlay()
    }

    private func configureTableView() {
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.rowHeight = ChatListLayout.rowHeight
        tableView.contentInsetAdjustmentBehavior = .never
        tableView.automaticallyAdjustsScrollIndicatorInsets = false
        tableView.alwaysBounceVertical = true
        tableView.keyboardDismissMode = .onDrag
        tableView.topEdgeEffect.isHidden = true
        tableView.bottomEdgeEffect.isHidden = true
        tableView.leftEdgeEffect.isHidden = true
        tableView.rightEdgeEffect.isHidden = true
        tableView.register(ChatListCell.self, forCellReuseIdentifier: ChatListCell.reuseID)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.prefetchDataSource = self
        view.addSubview(tableView)
    }

    private func configureHeader() {
        headerBlock.backgroundColor = .clear
        tableView.tableHeaderView = headerBlock
    }

    private func applyInsets() {
        tableView.contentInset.bottom = bottomInset
        tableView.verticalScrollIndicatorInsets = UIEdgeInsets(
            top: topInset,
            left: 0,
            bottom: bottomInset,
            right: 0
        )
        layoutHeader()
    }

    private func layoutHeader() {
        let width = tableView.bounds.width
        guard width > 0 else { return }
        let size = CGSize(width: width, height: topInset)
        guard headerBlock.frame.size != size else { return }
        headerBlock.frame = CGRect(origin: .zero, size: size)
        tableView.tableHeaderView = headerBlock
    }

    func updateOverlay() {
        let offset = tableView.contentOffset.y
        let fill = pinnedCount > 0 ? max(0, -offset) : 0
        var headerProgress: CGFloat = 0
        if pinnedCount > 0, topInset > 0 {
            let headerBottom = topInset - offset
            let lastPinnedBottom = topInset + CGFloat(pinnedCount) * ChatListLayout.rowHeight - offset
            headerProgress = min(max(max(headerBottom, lastPinnedBottom) / topInset, 0), 1)
        }
        let tintProgress = headerProgress * pinTint
        if pinnedCount > 0 || !pinnedBackgroundView.isHidden || pinTint > 0 {
            layoutPinnedBackground(offset: offset)
        }
        guard fill != lastOverlayFill || tintProgress != lastOverlayTint
            || topInset != lastOverlayTopInset
        else {
            return
        }
        lastOverlayFill = fill
        lastOverlayTint = tintProgress
        lastOverlayTopInset = topInset
        blurOverlay.update(topInset: topInset, fill: fill, tintProgress: tintProgress)
    }

    private func refreshOverlayColors() {
        blurOverlay.setColors(
            background: UIColor(Theme.colors.background).resolvedColor(with: traitCollection),
            secondary: UIColor(Theme.colors.secondaryBackground).resolvedColor(with: traitCollection)
        )
        lastOverlayTint = .nan
    }

    private func refreshForTraitChange() {
        refreshOverlayColors()
        tableView.reloadData()
        if let snapshot {
            reconfigureVisibleCells(snapshot: snapshot)
        }
        updateOverlay()
    }
}
