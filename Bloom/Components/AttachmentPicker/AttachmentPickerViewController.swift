//
//  AttachmentPickerViewController.swift
//  Bloom
//

import Photos
import SwiftUI
import UIKit

/// Pure UIKit picker content: a three-column edge-to-edge `UICollectionView` with a live camera
/// cell first, optional action cells next and lazily fetched photo thumbnails after them.
@MainActor
final class AttachmentPickerViewController: UIViewController {
    /// Space kept under the grid so the last row clears the floating bottom bar.
    static let bottomContentInset: CGFloat = 120

    let extraActions: [AttachmentPickerAction]
    let callbacks: AttachmentPickerCallbacks
    let library = AttachmentPhotoLibrary()
    let layout = UICollectionViewFlowLayout()
    let stateSpinner = UIActivityIndicatorView(style: .medium)
    let selectionSpinner = UIActivityIndicatorView(style: .medium)
    let permissionView = AttachmentPermissionView()

    var collectionView: UICollectionView!
    var isSelectingPhoto = false
    var photoRequestTask: Task<Void, Never>?
    var previewTask: Task<Void, Never>?
    var activeOverlay: UIView?
    var isPresentingCamera = false
    var hiddenSourceIndexPath: IndexPath?
    var layoutSide: CGFloat = 0

    var prefixCount: Int {
        1 + extraActions.count
    }

    var thumbnailPixelSize: CGSize {
        let scale = max(traitCollection.displayScale, 1)
        let side = max(layoutSide, 1) * scale
        return CGSize(width: side, height: side)
    }

    init(extraActions: [AttachmentPickerAction], callbacks: AttachmentPickerCallbacks) {
        self.extraActions = extraActions
        self.callbacks = callbacks
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(Theme.colors.secondaryBackground)
        setupCollectionView()
        setupSpinners()
        setupPermissionView()
        Task { await loadLibrary() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateLayout()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard !isPresentingCamera else { return }
        photoRequestTask?.cancel()
        previewTask?.cancel()
        activeOverlay?.removeFromSuperview()
        activeOverlay = nil
        restoreHiddenSourceCell()
        CameraPreviewSession.shared.stop()
        library.stopPrefetching()
    }

    private func setupCollectionView() {
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 0
        layout.sectionInset = .zero
        layout.sectionInsetReference = .fromContentInset
        layout.scrollDirection = .vertical
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        configureCollectionView()
        registerCells()
        collectionView.dataSource = self
        collectionView.delegate = self
        configureCollectionGestures()
        collectionView.prefetchDataSource = self
        collectionView.isHidden = true
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func configureCollectionGestures() {
        let longPress = UILongPressGestureRecognizer(
            target: self,
            action: #selector(handlePhotoLongPress(_:))
        )
        longPress.minimumPressDuration = 0.3
        collectionView.addGestureRecognizer(longPress)
    }

    private func configureCollectionView() {
        collectionView.backgroundColor = UIColor(Theme.colors.secondaryBackground)
        collectionView.alwaysBounceVertical = true
        collectionView.showsVerticalScrollIndicator = false
        collectionView.isPrefetchingEnabled = true
        collectionView.delaysContentTouches = false
        collectionView.topEdgeEffect.isHidden = true
        collectionView.bottomEdgeEffect.isHidden = true
        collectionView.leftEdgeEffect.isHidden = true
        collectionView.rightEdgeEffect.isHidden = true
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.automaticallyAdjustsScrollIndicatorInsets = false
        collectionView.contentInset = UIEdgeInsets(
            top: 0,
            left: 0,
            bottom: Self.bottomContentInset,
            right: 0
        )
        collectionView.scrollIndicatorInsets = .zero
    }

    private func registerCells() {
        collectionView.register(
            AttachmentCameraCell.self,
            forCellWithReuseIdentifier: AttachmentCameraCell.reuseIdentifier
        )
        collectionView.register(
            AttachmentActionCell.self,
            forCellWithReuseIdentifier: AttachmentActionCell.reuseIdentifier
        )
        collectionView.register(
            AttachmentPhotoCell.self,
            forCellWithReuseIdentifier: AttachmentPhotoCell.reuseIdentifier
        )
    }

    private func setupSpinners() {
        for spinner in [stateSpinner, selectionSpinner] {
            spinner.hidesWhenStopped = true
            spinner.color = UIColor(Theme.colors.secondaryText)
            spinner.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(spinner)
            NSLayoutConstraint.activate([
                spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            ])
        }
        stateSpinner.startAnimating()
    }

    private func setupPermissionView() {
        permissionView.translatesAutoresizingMaskIntoConstraints = false
        permissionView.isHidden = true
        view.addSubview(permissionView)
        NSLayoutConstraint.activate([
            permissionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            permissionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            permissionView.topAnchor.constraint(equalTo: view.topAnchor),
            permissionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func updateLayout() {
        let width = collectionView.bounds.width
        guard width > 0 else { return }
        let side = width / 3
        if abs(side - layoutSide) > 0.5 {
            layoutSide = side
            layout.itemSize = CGSize(width: side, height: side)
            layout.invalidateLayout()
        }
        updatePrefetch()
    }

    func updatePrefetch() {
        guard !collectionView.isHidden, library.assetCount > 0 else { return }
        let visible = collectionView.indexPathsForVisibleItems.map(\.item).filter { $0 >= prefixCount }
        guard let first = visible.min(), let last = visible.max() else {
            prefetch(around: 0 ... 0)
            return
        }
        prefetch(around: (first - prefixCount) ... (last - prefixCount))
    }

    func prefetch(around assetRange: ClosedRange<Int>) {
        guard library.assetCount > 0 else { return }
        let lower = max(0, assetRange.lowerBound - 12)
        let upper = min(library.assetCount, max(assetRange.upperBound, assetRange.lowerBound + 24) + 24)
        library.prefetch(range: lower ..< upper, targetSize: thumbnailPixelSize)
    }

    private func loadLibrary() async {
        let status = await library.prepare()
        guard !Task.isCancelled else { return }
        stateSpinner.stopAnimating()
        switch status {
        case .authorized, .limited:
            permissionView.isHidden = true
            collectionView.isHidden = false
            collectionView.reloadData()
            updateLayout()
            updatePrefetch()
        default:
            collectionView.isHidden = true
            permissionView.isHidden = false
        }
    }

    func showPhotoError() {
        let alert = UIAlertController(
            title: String(localized: "Could not load the photo."),
            message: nil,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "OK"), style: .cancel))
        present(alert, animated: true)
    }
}
