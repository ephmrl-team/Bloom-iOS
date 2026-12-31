//
//  AttachmentPickerViewController+Collection.swift
//  Bloom
//

import Photos
import UIKit

extension AttachmentPickerViewController: UICollectionViewDataSource, UICollectionViewDelegate,
    UICollectionViewDataSourcePrefetching
{
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        prefixCount + library.assetCount
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        if indexPath.item == 0 {
            return collectionView.dequeueReusableCell(
                withReuseIdentifier: AttachmentCameraCell.reuseIdentifier,
                for: indexPath
            )
        }
        if indexPath.item <= extraActions.count {
            return actionCell(collectionView, indexPath: indexPath)
        }
        return photoCell(collectionView, indexPath: indexPath)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: false)
        guard !isSheetDragging else { return }
        if indexPath.item == 0 {
            handleCameraTap()
        } else if indexPath.item <= extraActions.count {
            callbacks.onAction(extraActions[indexPath.item - 1])
        } else if allowsMultipleSelection {
            toggleSelection(at: indexPath.item - prefixCount)
        } else {
            selectPhoto(at: indexPath.item - prefixCount)
        }
    }

    private func toggleSelection(at assetIndex: Int) {
        guard let asset = library.asset(at: assetIndex) else { return }
        if let index = selectedAssets.firstIndex(where: { $0.localIdentifier == asset.localIdentifier }) {
            selectedAssets.remove(at: index)
        } else {
            selectedAssets.append(asset)
        }
        let isSelected = selectedAssets.contains { $0.localIdentifier == asset.localIdentifier }
        let indexPath = IndexPath(item: assetIndex + prefixCount, section: 0)
        (collectionView.cellForItem(at: indexPath) as? AttachmentPhotoCell)?.setSelected(isSelected)
        callbacks.onSelectionChanged?(selectedAssets)
    }

    private func actionCell(
        _ collectionView: UICollectionView,
        indexPath: IndexPath
    ) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: AttachmentActionCell.reuseIdentifier,
            for: indexPath
        ) as? AttachmentActionCell else {
            return UICollectionViewCell()
        }
        cell.configure(action: extraActions[indexPath.item - 1])
        return cell
    }

    private func photoCell(
        _ collectionView: UICollectionView,
        indexPath: IndexPath
    ) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: AttachmentPhotoCell.reuseIdentifier,
            for: indexPath
        ) as? AttachmentPhotoCell else {
            return UICollectionViewCell()
        }
        let assetIndex = indexPath.item - prefixCount
        if let asset = library.asset(at: assetIndex) {
            let selected = selectedAssets.contains { $0.localIdentifier == asset.localIdentifier }
            cell.configure(
                asset: asset,
                library: library,
                targetSize: thumbnailPixelSize,
                allowsMultipleSelection: allowsMultipleSelection,
                isSelected: selected
            )
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
        let indexes = indexPaths.map(\.item).filter { $0 >= prefixCount }.map { $0 - prefixCount }
        guard let first = indexes.min(), let last = indexes.max() else { return }
        prefetch(around: first ... last)
    }

    func collectionView(_: UICollectionView, cancelPrefetchingForItemsAt _: [IndexPath]) {}

    func collectionView(
        _: UICollectionView,
        didEndDisplaying cell: UICollectionViewCell,
        forItemAt _: IndexPath
    ) {
        (cell as? AttachmentPhotoCell)?.cancelPendingRequest()
    }

    private func selectPhoto(at assetIndex: Int) {
        guard !isSelectingPhoto, let asset = library.asset(at: assetIndex) else { return }
        isSelectingPhoto = true
        selectionSpinner.startAnimating()
        photoRequestTask?.cancel()
        photoRequestTask = Task { [weak self] in
            guard let self else { return }
            let image = await loadSelectionImage(for: asset)
            guard !Task.isCancelled else { return }
            isSelectingPhoto = false
            selectionSpinner.stopAnimating()
            guard let image else {
                showPhotoError()
                return
            }
            let indexPath = IndexPath(item: assetIndex + prefixCount, section: 0)
            presentAvatarCrop(image: image, indexPath: indexPath)
        }
    }

    private func loadSelectionImage(for asset: PHAsset) async -> UIImage? {
        switch asset.mediaType {
        case .image:
            guard let data = await library.imageData(for: asset) else { return nil }
            return UIImage(data: data)
        case .video:
            return await library.videoPreview(for: asset)?.frame
        default:
            return nil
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
