//
//  KeyboardTrackerHost.swift
//  Bloom
//

import SwiftUI
import UIKit

struct KeyboardTrackerHost: UIViewRepresentable {
    let tracker: KeyboardTracker

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.onWindow = { [weak tracker] window in tracker?.attach(in: window) }
        view.onPopHideKeyboard = { [weak tracker] in tracker?.resetFocus() }
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {}

    final class ProbeView: UIView {
        var onWindow: ((UIWindow) -> Void)?
        var onPopHideKeyboard: (() -> Void)?
        private let popDelegate = PopGestureDelegate()
        private weak var popGesture: UIGestureRecognizer?
        private var originalPopDelegate: UIGestureRecognizerDelegate?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let window {
                onWindow?(window)
                attachPopGesture()
            } else {
                detachPopGesture()
            }
        }

        /// Dismiss the keyboard as soon as the interactive back swipe starts, before the pop completes.
        private func attachPopGesture() {
            var responder: UIResponder? = self
            while let current = responder {
                if let navigation = current as? UINavigationController {
                    guard let gesture = navigation.interactivePopGestureRecognizer else {
                        detachPopGesture()
                        return
                    }
                    if popGesture !== gesture {
                        detachPopGesture()
                        originalPopDelegate = gesture.delegate
                        popGesture = gesture
                    }
                    // The system delegate limits the swipe to the screen edge.
                    popDelegate.navigation = navigation
                    popDelegate.onWillPop = { [weak self] in self?.onPopHideKeyboard?() }
                    if gesture.delegate !== popDelegate {
                        gesture.delegate = popDelegate
                    }
                    return
                }
                responder = current.next
            }
            detachPopGesture()
        }

        private func detachPopGesture() {
            if let gesture = popGesture, gesture.delegate === popDelegate {
                gesture.delegate = originalPopDelegate
            }
            popDelegate.navigation = nil
            popDelegate.onWillPop = nil
            originalPopDelegate = nil
            popGesture = nil
        }
    }
}

/// Makes the system interactive pop gesture work from anywhere, not only the screen edge.
final class PopGestureDelegate: NSObject, UIGestureRecognizerDelegate {
    weak var navigation: UINavigationController?
    var onWillPop: (() -> Void)?

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard let navigation, navigation.viewControllers.count > 1 else { return false }
        guard let pan = gesture as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: pan.view)
        guard velocity.x > 0, abs(velocity.x) > abs(velocity.y) else { return false }
        // Resign before the navigation controller saves the first responder for the interactive
        // transition; otherwise a cancelled pop restores the keyboard and the composer bounces.
        onWillPop?()
        return true
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // Horizontal drags inside a text input move the caret, they must not pop the screen.
        var view = touch.view
        while let current = view {
            if current is UITextView || current is UITextField {
                return false
            }
            view = current.superview
        }
        return true
    }
}
