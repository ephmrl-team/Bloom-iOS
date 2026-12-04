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
    static let hideDuration: TimeInterval = 0.36
    /// A light defocus on the flight; the ticks must stay legible until the pill fades.
    private static let flightBlur: CGFloat = 4

    private(set) var phase: Phase = .sending
    private(set) var text = ""
    private(set) var accent: AppAccent = .blue
    private(set) var isExpanded = false
    private(set) var expandedWidth = ChatBubbleLayout.statusPillSize
    private(set) var isVisible = false
    private(set) var isHiding = false
    private(set) var flightProgress: CGFloat = 0
    private(set) var scaleProgress: CGFloat = 0
    private(set) var opacity: Double = 0
    private(set) var blur: CGFloat = 0
    private(set) var rise: CGFloat = 0
    private(set) var firstDrawn = false
    private(set) var secondDrawn = false
    private(set) var tickShift: CGFloat = 0
    private(set) var isInteractive = false

    @ObservationIgnored private var flightTask: Task<Void, Never>?
    @ObservationIgnored private var isSettled = false
    @ObservationIgnored var onTap: (() -> Void)?
    /// Called with `true` when the pill should come above the bubble, `false` for below.
    @ObservationIgnored var onLayerChange: ((Bool) -> Void)?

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
        isHiding = false
        flightTask?.cancel()
        rise = 0
        flightProgress = hidden ? 0 : 1
        scaleProgress = hidden ? 0 : 1
        opacity = hidden ? 0 : 1
        blur = 0
        isSettled = !hidden
        updateDraw(animated: false)
        updateInteractive()
    }

    /// Flies the pill in from under the message, changes layer at the midpoint, then lands.
    func playAppearance(rise: CGFloat) {
        guard isVisible else { return }
        flightTask?.cancel()
        isHiding = false
        onLayerChange?(false)
        self.rise = rise
        flightProgress = 0
        scaleProgress = 0
        opacity = 0
        blur = Self.flightBlur
        isSettled = false
        firstDrawn = false
        secondDrawn = false
        updateInteractive()
        // The offset is smooth so its apex is exactly at half the duration: the pill is outside
        // the bubble when the layer flips. The scale and fade keep the springy feel.
        withAnimation(.smooth(duration: Self.appearDuration)) {
            flightProgress = 1
        }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            scaleProgress = 1
            opacity = 1
            blur = 0
            firstDrawn = phase != .sending
            secondDrawn = phase == .read
        }
        flightTask = Task { @MainActor [weak self] in await self?.runAppearance() }
    }

    private func runAppearance() async {
        try? await Task.sleep(for: .seconds(Self.appearDuration / 2))
        guard !Task.isCancelled, isVisible else { return }
        onLayerChange?(true)
        try? await Task.sleep(for: .seconds(Self.appearDuration / 2))
        guard !Task.isCancelled, isVisible else { return }
        rise = 0
        isSettled = true
        updateInteractive()
    }

    /// Retraces the appearance orbit: above the bubble, layer flips below at the midpoint,
    /// then it slides down under the message and fades.
    func hide(animated: Bool) {
        guard isVisible else { return }
        isVisible = false
        isHiding = true
        isSettled = false
        flightTask?.cancel()
        updateInteractive()
        guard animated else {
            rise = 0
            flightProgress = 0
            scaleProgress = 0
            opacity = 0
            blur = 0
            return
        }
        // `rise` is kept so the exit retraces the appearance orbit.
        withAnimation(.smooth(duration: Self.hideDuration)) {
            flightProgress = 0
        }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
            scaleProgress = 0
            opacity = 0
            blur = Self.flightBlur
        }
        flightTask = Task { @MainActor [weak self] in await self?.runHide() }
    }

    private func runHide() async {
        try? await Task.sleep(for: .seconds(Self.hideDuration / 2))
        guard !Task.isCancelled else { return }
        onLayerChange?(false)
    }

    func setExpanded(_ expanded: Bool, animated: Bool) {
        guard expanded != isExpanded else { return }
        let shift = tickShiftValue(expanded: expanded)
        if animated {
            withAnimation(.spring(response: 0.32, dampingFraction: 1)) {
                isExpanded = expanded
                tickShift = shift
            }
        } else {
            isExpanded = expanded
            tickShift = shift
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
        isHiding = false
        isSettled = false
        phase = .sending
        text = ""
        accent = .blue
        isExpanded = false
        expandedWidth = Self.size
        flightProgress = 0
        scaleProgress = 0
        opacity = 0
        blur = 0
        rise = 0
        firstDrawn = false
        secondDrawn = false
        tickShift = 0
        isInteractive = false
        onTap = nil
        onLayerChange = nil
    }

    private func updateDraw(animated: Bool) {
        let first = phase != .sending
        let second = phase == .read
        let shift = tickShiftValue(expanded: isExpanded)
        guard animated else {
            firstDrawn = first
            secondDrawn = second
            tickShift = shift
            return
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 1)) {
            firstDrawn = first
            secondDrawn = second
            tickShift = shift
        }
    }

    /// The single tick sits a little left; the pair sits centered so the two overlap cleanly.
    private func tickShiftValue(expanded: Bool) -> CGFloat {
        phase == .sent && !expanded ? -2.5 : 0
    }

    private func updateInteractive() {
        isInteractive = isVisible && isSettled && phase == .read
    }
}
