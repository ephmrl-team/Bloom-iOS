//
//  ChatDayCell.swift
//  Bloom
//

import UIKit

/// A day separator. The collection is inverted, so the cell is flipped too.
final class ChatDayCell: UICollectionViewCell {
    static let reuseID = "ChatDayCell"

    private let pill = ChatDayPillView()
    private var isOccluded = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.transform = CGAffineTransform(scaleX: 1, y: -1)
        contentView.addSubview(pill)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        pill.reset()
        isOccluded = false
    }

    func configure(title: String, width: CGFloat, height: CGFloat, occluded: Bool) {
        let pillWidth = pill.configure(title: title)
        pill.frame = CGRect(
            x: (width - pillWidth) / 2,
            y: (height - ChatDayPillView.height) / 2,
            width: pillWidth,
            height: ChatDayPillView.height
        )
        if occluded != isOccluded {
            isOccluded = occluded
            pill.setOccluded(occluded, animated: false)
        }
    }

    func setOccluded(_ occluded: Bool, animated: Bool) {
        guard occluded != isOccluded else { return }
        isOccluded = occluded
        pill.setOccluded(occluded, animated: animated)
    }
}
