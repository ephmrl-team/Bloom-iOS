//
//  ChatAttachmentPickerControllerView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Hosts the chat picker and turns vertical pans into sheet movement without fighting the grid scroll.
struct ChatAttachmentPickerControllerView: UIViewControllerRepresentable {
    let callbacks: AttachmentPickerCallbacks
    let picker: ChatPickerModel
    let collapsedOffset: CGFloat

    func makeCoordinator() -> ChatAttachmentPickerCoordinator {
        ChatAttachmentPickerCoordinator(picker: picker, collapsedOffset: collapsedOffset)
    }

    func makeUIViewController(context: Context) -> AttachmentPickerViewController {
        let controller = AttachmentPickerViewController(
            extraActions: [],
            allowsMultipleSelection: true,
            callbacks: callbacks
        )
        controller.loadViewIfNeeded()
        context.coordinator.attach(to: controller)
        return controller
    }

    func updateUIViewController(_ controller: AttachmentPickerViewController, context: Context) {
        context.coordinator.collapsedOffset = collapsedOffset
        context.coordinator.syncScrollEnabled(for: controller)
    }
}

@MainActor
final class ChatAttachmentPickerCoordinator: NSObject, UIGestureRecognizerDelegate {
    let picker: ChatPickerModel
    var collapsedOffset: CGFloat
    private weak var controller: AttachmentPickerViewController?
    private var isDragging = false
    private var scrollDragActive = false

    init(picker: ChatPickerModel, collapsedOffset: CGFloat) {
        self.picker = picker
        self.collapsedOffset = collapsedOffset
    }

    func attach(to controller: AttachmentPickerViewController) {
        self.controller = controller
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = false
        controller.view.addGestureRecognizer(pan)
        controller.collectionView?.panGestureRecognizer.addTarget(
            self,
            action: #selector(handleScrollPan(_:))
        )
        syncScrollEnabled(for: controller)
    }

    func syncScrollEnabled(for controller: AttachmentPickerViewController) {
        guard !isDragging else { return }
        controller.collectionView?.isScrollEnabled = !isCollapsed
    }

    private var isCollapsed: Bool {
        let current = min(collapsedOffset, max(0, picker.sheetOffset ?? collapsedOffset))
        return current > collapsedOffset / 2
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let view = gesture.view else { return }
        let space = view.window ?? view
        switch gesture.state {
        case .began:
            beginPan()
        case .changed:
            updatePan(gesture, in: space)
        case .ended, .cancelled, .failed:
            finishPan(gesture, in: space)
        default:
            break
        }
    }

    /// When the sheet is expanded the grid scroll view owns the gesture; pulling down at its top
    /// collapses the sheet without making the scroll wait for a second recognizer.
    @objc private func handleScrollPan(_ gesture: UIPanGestureRecognizer) {
        guard let collection = controller?.collectionView else { return }
        let space = collection.window ?? collection
        let translation = gesture.translation(in: space).y
        switch gesture.state {
        case .began:
            scrollDragActive = false
        case .changed:
            updateScrollDrag(collection: collection, translation: translation)
        case .ended, .cancelled, .failed:
            finishScrollDrag(gesture, collection: collection, space: space, translation: translation)
        default:
            break
        }
    }

    private func updateScrollDrag(collection: UICollectionView, translation: CGFloat) {
        guard !isCollapsed else { return }
        let top = -collection.adjustedContentInset.top
        guard collection.contentOffset.y <= top + 1, translation > 0 else { return }
        if !scrollDragActive {
            scrollDragActive = true
            isDragging = true
            controller?.isSheetDragging = true
            collection.bounces = false
            _ = picker.beginDrag(collapsedOffset: collapsedOffset)
        }
        collection.contentOffset.y = top
        let start = picker.dragStartOffset ?? 0
        picker.updateDrag(
            start: start,
            translation: translation,
            collapsedOffset: collapsedOffset
        )
    }

    private func finishScrollDrag(
        _ gesture: UIPanGestureRecognizer,
        collection: UICollectionView,
        space: UIView,
        translation: CGFloat
    ) {
        guard scrollDragActive else { return }
        scrollDragActive = false
        isDragging = false
        collection.bounces = true
        let start = picker.dragStartOffset ?? 0
        let target = picker.endDrag(
            start: start,
            translation: translation,
            velocity: gesture.velocity(in: space).y,
            collapsedOffset: collapsedOffset
        )
        withAnimation(.smooth(duration: 0.3)) {
            picker.sheetOffset = target
        }
        if let controller {
            syncScrollEnabled(for: controller)
            DispatchQueue.main.async { [weak self] in
                self?.controller?.isSheetDragging = false
            }
        }
    }

    private func beginPan() {
        isDragging = true
        controller?.isSheetDragging = true
        controller?.collectionView?.isScrollEnabled = false
        controller?.collectionView?.isUserInteractionEnabled = false
        _ = picker.beginDrag(collapsedOffset: collapsedOffset)
    }

    private func updatePan(_ gesture: UIPanGestureRecognizer, in view: UIView) {
        let start = picker.dragStartOffset ?? collapsedOffset
        picker.updateDrag(
            start: start,
            translation: gesture.translation(in: view).y,
            collapsedOffset: collapsedOffset
        )
    }

    private func finishPan(_ gesture: UIPanGestureRecognizer, in view: UIView) {
        isDragging = false
        let start = picker.dragStartOffset ?? collapsedOffset
        let target = picker.endDrag(
            start: start,
            translation: gesture.translation(in: view).y,
            velocity: gesture.velocity(in: view).y,
            collapsedOffset: collapsedOffset
        )
        withAnimation(.smooth(duration: 0.3)) {
            picker.sheetOffset = target
        }
        controller?.collectionView?.isUserInteractionEnabled = true
        if let controller {
            syncScrollEnabled(for: controller)
            DispatchQueue.main.async { [weak self] in
                self?.controller?.isSheetDragging = false
            }
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer, let view = pan.view else {
            return true
        }
        guard collapsedOffset > 0, isCollapsed else { return false }
        let space = view.window ?? view
        let velocity = pan.velocity(in: space)
        let translation = pan.translation(in: space)
        guard abs(velocity.y) >= abs(velocity.x), abs(translation.y) >= abs(translation.x) else {
            return false
        }
        let direction = abs(velocity.y) > 0.01 ? velocity.y : translation.y
        return direction < 0
    }
}
