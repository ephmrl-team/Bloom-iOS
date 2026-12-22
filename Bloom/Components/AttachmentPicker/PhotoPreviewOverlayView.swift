//
//  PhotoPreviewOverlayView.swift
//  Bloom
//

@preconcurrency import AVFoundation
import Blobs
import SwiftUI
import UIKit

/// Full-screen photo, silent looping video or animated blob preview reached by a spring teleport.
@MainActor
final class PhotoPreviewOverlayView: UIView {
    enum Media {
        case photo(UIImage)
        case video(asset: AVAsset, frame: UIImage)
        case blob(seed: String)
    }

    let backgroundView = UIView()
    let shadowContainer = UIView()
    let videoView = PreviewVideoLayerView()
    let blobContainer = UIView()
    let sourceFrame: CGRect
    let sourceFrameProvider: () -> CGRect?
    let sourceCornerRadius: CGFloat
    let targetFrame: CGRect
    let isVideo: Bool
    let isBlob: Bool
    var player: AVQueuePlayer?
    var looper: AVPlayerLooper?
    var isInteractive = false
    var isDismissing = false
    var panStartCenter: CGPoint = .zero
    var panStartSize: CGSize = .zero
    var onDismiss: (() -> Void)?
    private let imageView = UIImageView()
    private var blobHosting: UIHostingController<BlobAvatar>?

    var contentView: UIView {
        if isVideo {
            return videoView
        }
        if isBlob {
            return blobContainer
        }
        return imageView
    }

    init(
        frame: CGRect,
        media: Media,
        sourceFrame: CGRect,
        sourceFrameProvider: @escaping () -> CGRect?,
        sourceCornerRadius: CGFloat = 0
    ) {
        self.sourceFrame = sourceFrame
        self.sourceFrameProvider = sourceFrameProvider
        self.sourceCornerRadius = sourceCornerRadius
        switch media {
        case let .photo(image):
            isVideo = false
            isBlob = false
            targetFrame = Self.aspectFit(size: image.size, in: frame.insetBy(dx: 28, dy: 28))
        case let .video(_, frameImage):
            isVideo = true
            isBlob = false
            targetFrame = Self.aspectFit(size: frameImage.size, in: frame.insetBy(dx: 28, dy: 28))
        case .blob:
            isVideo = false
            isBlob = true
            targetFrame = Self.aspectFit(
                size: CGSize(width: 1, height: 1),
                in: frame.insetBy(dx: 28, dy: 28)
            )
        }
        super.init(frame: frame)
        configure(media: media)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        backgroundView.frame = bounds
    }

    func present() {
        layoutIfNeeded()
        shadowContainer.frame = sourceFrame
        setContentFrame(CGRect(origin: .zero, size: sourceFrame.size))
        contentView.layer.cornerRadius = sourceCornerRadius
        updateShadowPath(cornerRadius: sourceCornerRadius)
        player?.play()
        UIView.animate(
            withDuration: 0.38,
            delay: 0,
            usingSpringWithDamping: 0.86,
            initialSpringVelocity: 0.2,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.backgroundView.alpha = 1
            self.shadowContainer.frame = self.targetFrame
            self.setContentFrame(CGRect(origin: .zero, size: self.targetFrame.size))
            self.contentView.layer.cornerRadius = 32
            self.shadowContainer.layer.shadowOpacity = 0.22
            self.updateShadowPath(cornerRadius: 32)
        } completion: { _ in
            self.isInteractive = true
        }
    }

    private func configure(media: Media) {
        backgroundColor = .clear
        backgroundView.backgroundColor = UIColor.black.withAlphaComponent(0.82)
        backgroundView.alpha = 0
        addSubview(backgroundView)
        shadowContainer.backgroundColor = .clear
        shadowContainer.layer.shadowColor = UIColor.black.cgColor
        shadowContainer.layer.shadowRadius = 22
        shadowContainer.layer.shadowOffset = CGSize(width: 0, height: 12)
        shadowContainer.layer.shadowOpacity = 0
        addSubview(shadowContainer)
        configureMedia(media)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
        isAccessibilityElement = true
        accessibilityLabel = String(localized: isVideo ? "Video" : "Photo")
        accessibilityTraits = .button
    }

    private func configureMedia(_ media: Media) {
        let view: UIView
        switch media {
        case let .photo(image):
            imageView.image = image
            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view = imageView
        case let .video(asset, _):
            view = configureVideo(asset: asset)
        case let .blob(seed):
            view = configureBlob(seed: seed)
        }
        shadowContainer.addSubview(view)
    }

    private func configureVideo(asset: AVAsset) -> UIView {
        let queuePlayer = AVQueuePlayer()
        queuePlayer.isMuted = true
        queuePlayer.actionAtItemEnd = .none
        let item = AVPlayerItem(asset: asset)
        looper = AVPlayerLooper(player: queuePlayer, templateItem: item)
        player = queuePlayer
        videoView.playerLayer?.player = queuePlayer
        videoView.playerLayer?.videoGravity = .resizeAspectFill
        videoView.clipsToBounds = true
        videoView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        return videoView
    }

    private func configureBlob(seed: String) -> UIView {
        let host = UIHostingController(
            rootView: BlobAvatar(seed: seed, container: .rectangle, animated: true)
        )
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        host.safeAreaRegions = []
        blobContainer.clipsToBounds = true
        blobContainer.addSubview(host.view)
        blobHosting = host
        return blobContainer
    }

    func setContentFrame(_ frame: CGRect) {
        contentView.frame = frame
        blobHosting?.view.frame = CGRect(origin: .zero, size: frame.size)
    }

    func updateShadowPath(cornerRadius: CGFloat) {
        shadowContainer.layer.shadowPath = UIBezierPath(
            roundedRect: shadowContainer.bounds,
            cornerRadius: cornerRadius
        ).cgPath
    }

    private static func aspectFit(size: CGSize, in rect: CGRect) -> CGRect {
        guard size.width > 0, size.height > 0 else { return rect }
        let scale = min(rect.width / size.width, rect.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(
            x: rect.midX - fitted.width * 0.5,
            y: rect.midY - fitted.height * 0.5,
            width: fitted.width,
            height: fitted.height
        )
    }
}
