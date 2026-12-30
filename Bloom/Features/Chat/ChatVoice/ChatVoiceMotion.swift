//
//  ChatVoiceMotion.swift
//  Bloom
//

import UIKit

/// Shared timing for the voice mini player, its blur and the sticky date shift.
enum ChatVoiceMotion {
    static let duration: TimeInterval = 0.235

    static func animate(
        _ animations: @escaping () -> Void,
        completion: ((Bool) -> Void)? = nil
    ) {
        if UIAccessibility.isReduceMotionEnabled {
            UIView.performWithoutAnimation(animations)
            completion?(true)
            return
        }
        UIView.animate(
            withDuration: duration,
            delay: 0,
            usingSpringWithDamping: 1,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState, .allowUserInteraction],
            animations: animations,
            completion: completion
        )
    }
}
