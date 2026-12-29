//
//  ChatFooterView+Typing.swift
//  Bloom
//

import BloomCore
import Foundation
import SwiftUI

extension ChatFooterView {
    func updateTyping() {
        guard focused, hasText else {
            stopTyping()
            return
        }

        startTyping()
    }

    func startTyping() {
        guard typingTask == nil else { return }

        store.startTyping()
        typingTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled else { return }
                store.startTyping()
            }
        }
    }

    func stopTyping() {
        guard typingTask != nil else { return }

        typingTask?.cancel()
        typingTask = nil
        store.stopTyping()
    }
}
