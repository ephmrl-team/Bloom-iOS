//
//  ChatListReceiptView.swift
//  Bloom
//

import UIKit

/// Draws the chat row's sent/read ticks and the sending spinner.
final class ChatListReceiptView: UIView {
    private enum Metrics {
        static let checkSize: CGFloat = 15
        static let checkY: CGFloat = 3.5
        static let backX: CGFloat = 1
        static let frontX: CGFloat = 5
        static let sentX: CGFloat = 2.5
    }

    private let frontTick = ChatListTickView()
    private let backTick = ChatListTickView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var lastReceipt: ChatListRowModel.Receipt?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        addSubview(backTick)
        addSubview(frontTick)
        backTick.isHidden = true
        frontTick.isHidden = true
        spinner.hidesWhenStopped = true
        spinner.isHidden = true
        addSubview(spinner)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        spinner.bounds = CGRect(x: 0, y: 0, width: 20, height: 20)
        spinner.center = CGPoint(x: bounds.maxX - 10, y: bounds.midY)
        spinner.transform = CGAffineTransform(scaleX: 0.55, y: 0.55)
        backTick.frame = CGRect(
            x: Metrics.backX,
            y: Metrics.checkY,
            width: Metrics.checkSize,
            height: Metrics.checkSize
        )
        let frontX = lastReceipt == .read ? Metrics.frontX : Metrics.sentX
        frontTick.frame = CGRect(
            x: frontX,
            y: Metrics.checkY,
            width: Metrics.checkSize,
            height: Metrics.checkSize
        )
    }

    func configure(receipt: ChatListRowModel.Receipt?, accent: UIColor, reduceMotion: Bool) {
        let animated = lastReceipt != nil && lastReceipt != receipt && !reduceMotion && window != nil
        lastReceipt = receipt
        resetTicks()
        guard let receipt else { return }
        if receipt == .sending {
            showSpinner(accent)
        } else {
            showTicks(receipt, accent: accent, animate: animated && !reduceMotion)
        }
        setNeedsLayout()
    }

    func reset() {
        lastReceipt = nil
        resetTicks()
    }

    private func resetTicks() {
        spinner.stopAnimating()
        spinner.isHidden = true
        backTick.isHidden = true
        frontTick.isHidden = true
    }

    private func showSpinner(_ accent: UIColor) {
        spinner.color = accent
        spinner.isHidden = false
        spinner.startAnimating()
    }

    private func showTicks(_ receipt: ChatListRowModel.Receipt, accent: UIColor, animate: Bool) {
        let isRead = receipt == .read
        if isRead {
            backTick.isHidden = false
            backTick.configure(accent: accent, drawn: true, cutout: false, animate: animate)
        }
        frontTick.isHidden = false
        frontTick.configure(accent: accent, drawn: true, cutout: isRead, animate: animate)
    }
}
