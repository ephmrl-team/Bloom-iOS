//
//  KeyboardHeightStore.swift
//  Bloom
//

import Foundation
import UIKit

/// Remembers the docked keyboard height app-wide so the chat picker can open at that height
/// even before the chat input has ever raised the keyboard.
@MainActor
final class KeyboardHeightStore: NSObject {
    static let shared = KeyboardHeightStore()
    static let fallbackHeight: CGFloat = 336
    private static let defaultsKey = "bloom.keyboardHeight"
    private static let durationKey = "bloom.keyboardAnimationDuration"
    private static let curveKey = "bloom.keyboardAnimationCurve"

    private let defaults = UserDefaults.standard
    private var started = false

    private(set) var height: CGFloat
    private(set) var animationDuration: TimeInterval
    private(set) var animationCurve: UIView.AnimationCurve

    var preferredHeight: CGFloat {
        height > 0 ? height : Self.fallbackHeight
    }

    var preferredDuration: TimeInterval {
        animationDuration > 0 ? animationDuration : 0.25
    }

    var preferredCurve: UIView.AnimationCurve {
        animationCurve
    }

    override private init() {
        height = CGFloat(defaults.double(forKey: Self.defaultsKey))
        let storedDuration = defaults.double(forKey: Self.durationKey)
        animationDuration = storedDuration > 0 ? storedDuration : 0.25
        let storedCurve = defaults.object(forKey: Self.curveKey) as? Int ?? 7
        animationCurve = UIView.AnimationCurve(rawValue: storedCurve) ?? .easeInOut
        super.init()
    }

    func start() {
        guard !started else { return }
        started = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardChanged(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
    }

    @objc private func keyboardChanged(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        if let duration = info[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double, duration > 0,
           abs(duration - animationDuration) > 0.001
        {
            animationDuration = duration
            defaults.set(duration, forKey: Self.durationKey)
        }
        if let curve = info[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt,
           let parsed = UIView.AnimationCurve(rawValue: Int(curve)), parsed.rawValue != animationCurve.rawValue
        {
            animationCurve = parsed
            defaults.set(parsed.rawValue, forKey: Self.curveKey)
        }
        guard let frame = (info[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue,
              let window = activeWindow
        else { return }
        let frameInWindow = window.convert(frame, from: window.screen.coordinateSpace)
        let docked = KeyboardTracker.dockedHeight(for: frameInWindow, in: window.bounds)
        guard docked > 0, abs(docked - height) > 0.5 else { return }
        height = docked
        defaults.set(Double(docked), forKey: Self.defaultsKey)
    }

    private var activeWindow: UIWindow? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        return windows.first(where: \.isKeyWindow) ?? windows.first
    }
}
