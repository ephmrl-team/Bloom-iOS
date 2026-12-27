//
//  BlobAvatarHost.swift
//  Bloom
//

import Blobs
import SwiftUI
import UIKit

/// Keeps one animated blob alive while it moves between the profile avatar and the preview overlay.
@MainActor
final class BlobAvatarHost {
    private let host: UIHostingController<BlobAvatar>
    private weak var sourceContainer: UIView?
    private var seed: String
    private var isPreviewing = false

    init(seed: String) {
        self.seed = seed
        host = UIHostingController(
            rootView: BlobAvatar(seed: seed, container: .rectangle, animated: true)
        )
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        host.safeAreaRegions = []
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }

    func update(seed: String) {
        guard seed != self.seed else { return }
        self.seed = seed
        host.rootView = BlobAvatar(seed: seed, container: .rectangle, animated: true)
    }

    func attach(to container: UIView) {
        sourceContainer = container
        guard !isPreviewing else { return }
        place(in: container)
    }

    func beginPreview(in container: UIView) {
        isPreviewing = true
        host.view.removeFromSuperview()
        host.view.autoresizingMask = []
        host.view.transform = .identity
        host.view.frame = container.bounds
        container.addSubview(host.view)
    }

    func layoutPreview(renderSize: CGSize, scale: CGFloat, center: CGPoint) {
        host.view.bounds = CGRect(origin: .zero, size: renderSize)
        host.view.center = center
        host.view.transform = CGAffineTransform(scaleX: scale, y: scale)
    }

    func endPreview() {
        isPreviewing = false
        if let sourceContainer {
            place(in: sourceContainer)
        } else {
            host.view.removeFromSuperview()
        }
    }

    private func place(in container: UIView) {
        guard host.view.superview !== container else { return }
        host.view.transform = .identity
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.view.frame = container.bounds
        container.addSubview(host.view)
    }

    struct HostedView: UIViewRepresentable {
        let host: BlobAvatarHost

        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            view.backgroundColor = .clear
            view.isUserInteractionEnabled = false
            host.attach(to: view)
            return view
        }

        func updateUIView(_ uiView: UIView, context: Context) {
            host.attach(to: uiView)
        }
    }
}
