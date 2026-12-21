//
//  ProfileScrollSnapBehavior.swift
//  Bloom
//

import SwiftUI

/// Snaps a scroll that ends inside the gooey merge to the nearer end: rest at the top or the
/// avatar fully inside the cutout. Scrolling past the merge keeps the system's natural target.
struct ProfileScrollSnapBehavior: ScrollTargetBehavior {
    /// Scroll distance from rest to the cutout; zero until the header has measured the avatar.
    let mergeDistance: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let distance = mergeDistance
        guard distance > 0 else { return }
        let offset = target.rect.minY
        guard offset > 0, offset < distance else { return }
        target.rect.origin.y = offset < distance / 2 ? 0 : distance
    }
}
