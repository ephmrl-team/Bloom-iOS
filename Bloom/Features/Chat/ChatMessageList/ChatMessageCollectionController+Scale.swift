//
//  ChatMessageCollectionController+Scale.swift
//  Bloom
//

import UIKit

extension ChatMessageCollectionController {
    /// The feed's bottom in window space, ignoring its own layer transform so the insets follow
    /// its layout frame rather than any presentation transform.
    var viewportBottom: CGFloat {
        guard let superview = view.superview else { return view.bounds.maxY }
        let size = view.bounds.size
        let rect = CGRect(
            x: view.center.x - size.width / 2,
            y: view.center.y - size.height / 2,
            width: size.width,
            height: size.height
        )
        return superview.convert(rect, to: nil).maxY
    }
}
