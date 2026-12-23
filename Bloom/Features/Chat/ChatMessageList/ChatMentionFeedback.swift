//
//  ChatMentionFeedback.swift
//  Bloom
//

import UIKit

/// Error feedback for an unavailable mention: a horizontal spring shake and a double medium haptic.
enum ChatMentionFeedback {
    static func shake(_ view: UIView) {
        view.layer.removeAnimation(forKey: "mentionShake")
        let animation = CASpringAnimation(keyPath: "transform.translation.x")
        animation.fromValue = 8
        animation.toValue = 0
        animation.mass = 1
        animation.stiffness = 600
        animation.damping = 10
        animation.initialVelocity = 0
        animation.duration = animation.settlingDuration
        view.layer.add(animation, forKey: "mentionShake")
    }

    static func playHaptic() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred(intensity: 1)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(90))
            generator.impactOccurred(intensity: 0.85)
        }
    }
}
