//
//  ChatStatusPillModel.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Drives the SwiftUI receipt pill that a UIKit message cell hosts.
@Observable
final class ChatStatusPillModel {
    enum Phase: Equatable {
        case sending
        case sent
        case read
    }

    private static let size = ChatBubbleLayout.statusPillSize
    private static let checkInset: CGFloat = 2
    /// Width left of the text: right padding, both ticks and the gap before the label.
    private static let textOrigin: CGFloat = 21
    private static let appearDuration: TimeInterval = 0.375
    private static let hideDuration: TimeInterval = 0.36

    private(set) var phase: Phase = .sending
    private(set) var text = ""
    private(set) var accent: AppAccent = .blue
    private(set) var isExpanded = false
    private(set) var expandedWidth = ChatBubbleLayout.statusPillSize
    private(set) var isVisible = false
    private(set) var flightProgress: CGFloat = 0
    private(set) var opacity: Double = 0
    private(set) var blur: CGFloat = 0
    private(set) var rise: CGFloat = 0
    private(set) var firstDrawn = false
    private(set) var secondDrawn = false
    private(set) var isInteractive = false

    @ObservationIgnored private var flightTask: Task<Void, Never>?
    @ObservationIgnored private var isSettled = false
    @ObservationIgnored var onTap: (() -> Void)?

    func configure(phase: Phase, text: String, accent: AppAccent) {
        let changed = self.phase != phase
        self.accent = accent
        self.phase = phase
        self.text = text
        let font: UIFont = ChatBubbleLayout.statusFont
        let labelWidth = ceil((text as NSString).size(withAttributes: [.font: font]).width)
        expandedWidth = max(Self.size, labelWidth + Self.textOrigin + Self.checkInset)
        if changed {
            updateDraw(animated: isVisible && isSettled)
        }
        updateInteractive()
    }

    /// `hidden` leaves the pill transparent until the message reveal drives it in with the bubble.
    func show(hidden: Bool = false) {
        guard !isVisible else { return }
        isVisible = true
        flightTask?.cancel()
        rise = 0
        flightProgress = hidden ? 0 : 1
        opacity = hidden ? 0 : 1
        blur = 0
        isSettled = !hidden
        updateDraw(animated: false)
        updateInteractive()
    }

    /// Flies the pill in from under the composer, in step with the bubble's 135 pt rise.
    func playAppearance(rise: CGFloat) {
        guard isVisible else { return }
        flightTask?.cancel()
        self.rise = rise
        flightProgress = 0
        opacity = 1
        blur = 10
        isSettled = false
        firstDrawn = false
        secondDrawn = false
        updateInteractive()
        flightTask = Task { @MainActor [weak self] in
            await self?.runFlight()
        }
    }

    private func runFlight() async {
        // One frame with the pill under the composer, so the flight has a start value.
        await Task.yield()
        guard !Task.isCancelled, isVisible else { return }
        withAnimation(.smooth(duration: Self.appearDuration)) {
            flightProgress = 1
            blur = 0
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 1)) {
            firstDrawn = phase != .sending
            secondDrawn = phase == .read
        }
        try? await Task.sleep(for: .seconds(Self.appearDuration))
        guard !Task.isCancelled, isVisible else { return }
        rise = 0
        isSettled = true
        updateInteractive()
    }

    /// Flies the pill up into the bubble corner and fades it out.
    func hide(animated: Bool) {
        guard isVisible else { return }
        isVisible = false
        isSettled = false
        flightTask?.cancel()
        updateInteractive()
        guard animated else {
            rise = 0
            flightProgress = 0
            opacity = 0
            blur = 0
            return
        }
        rise = 0
        withAnimation(.smooth(duration: Self.hideDuration)) {
            flightProgress = 0
            opacity = 0
            blur = 10
        }
    }

    func setExpanded(_ expanded: Bool, animated: Bool) {
        guard expanded != isExpanded else { return }
        if animated {
            withAnimation(.spring(response: 0.32, dampingFraction: 1)) {
                isExpanded = expanded
            }
        } else {
            isExpanded = expanded
        }
    }

    func tap() {
        guard isInteractive, phase == .read else { return }
        onTap?()
    }

    /// Returns the pill to its offscreen state before the cell is reused.
    func reset() {
        flightTask?.cancel()
        flightTask = nil
        isVisible = false
        isSettled = false
        phase = .sending
        text = ""
        accent = .blue
        isExpanded = false
        expandedWidth = Self.size
        flightProgress = 0
        opacity = 0
        blur = 0
        rise = 0
        firstDrawn = false
        secondDrawn = false
        isInteractive = false
        onTap = nil
    }

    private func updateDraw(animated: Bool) {
        let first = phase != .sending
        let second = phase == .read
        guard animated else {
            firstDrawn = first
            secondDrawn = second
            return
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 1)) {
            firstDrawn = first
            secondDrawn = second
        }
    }

    private func updateInteractive() {
        isInteractive = isVisible && isSettled && phase == .read
    }
}
