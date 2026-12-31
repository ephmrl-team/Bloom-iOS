//
//  KeyboardTracker+ContextMenuHold.swift
//  Bloom
//

import UIKit

extension KeyboardTracker {
    enum ContextMenuHold: Equatable {
        case idle
        case suspended(viewportBottom: CGFloat, restoresKeyboard: Bool)
        case restoring(viewportBottom: CGFloat)

        var lockedViewportBottom: CGFloat? {
            switch self {
            case .idle:
                return nil
            case let .suspended(viewportBottom, _):
                return viewportBottom
            case let .restoring(viewportBottom):
                return viewportBottom
            }
        }

        mutating func suspend(viewportBottom: CGFloat, restoresKeyboard: Bool) {
            self = .suspended(viewportBottom: viewportBottom, restoresKeyboard: restoresKeyboard)
        }

        /// Returns whether the composer should take the keyboard back.
        mutating func resume() -> Bool {
            guard case let .suspended(viewportBottom, restoresKeyboard) = self else { return false }
            guard restoresKeyboard else {
                self = .idle
                return false
            }
            self = .restoring(viewportBottom: viewportBottom)
            return true
        }

        mutating func reset() {
            self = .idle
        }

        mutating func keyboardDidRestore() {
            if case .restoring = self {
                self = .idle
            }
        }
    }
}
