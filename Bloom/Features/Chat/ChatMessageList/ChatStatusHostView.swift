//
//  ChatStatusHostView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Hosts the SwiftUI receipt pill above the bubble and passes touches through everywhere except it.
final class ChatStatusHostView: UIView {
    let model: ChatStatusPillModel
    private let hosting: UIHostingController<ChatStatusPillView>

    init(model: ChatStatusPillModel) {
        self.model = model
        hosting = UIHostingController(rootView: ChatStatusPillView(model: model))
        super.init(frame: .zero)
        backgroundColor = .clear
        clipsToBounds = false
        hosting.view.backgroundColor = .clear
        hosting.view.frame = bounds
        hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(hosting.view)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        hosting.view.frame = bounds
    }

    /// `corner` is the bubble's bottom-right point the pill's own bottom-right corner hugs.
    func pin(to corner: CGPoint) {
        frame = CGRect(
            x: corner.x - ChatStatusPillView.rightInset,
            y: corner.y - ChatStatusPillView.bottomInset,
            width: ChatStatusPillView.hostWidth,
            height: ChatStatusPillView.hostHeight
        )
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard model.isInteractive else { return nil }
        let width = model.isExpanded ? model.expandedWidth : ChatBubbleLayout.statusPillSize
        let pill = CGRect(
            x: ChatStatusPillView.rightInset - width,
            y: ChatStatusPillView.bottomInset - ChatBubbleLayout.statusPillSize,
            width: width,
            height: ChatBubbleLayout.statusPillSize
        )
        let horizontalInset = max(0, (ChatStatusPillView.hitSize - width) / 2)
        let verticalInset = (ChatStatusPillView.hitSize - ChatBubbleLayout.statusPillSize) / 2
        guard pill.insetBy(dx: -horizontalInset, dy: -verticalInset).contains(point) else { return nil }
        return super.hitTest(point, with: event)
    }
}
