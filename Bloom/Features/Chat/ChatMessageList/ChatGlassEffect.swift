//
//  ChatGlassEffect.swift
//  Bloom
//

import UIKit

/// Shared glass effects so bubbles and pills do not allocate a new effect per configure.
enum ChatGlassEffect {
    static let regular = UIGlassEffect(style: .regular)
    static let clear = UIGlassEffect(style: .clear)

    static func effect(clearGlass: Bool) -> UIGlassEffect {
        clearGlass ? clear : regular
    }
}
