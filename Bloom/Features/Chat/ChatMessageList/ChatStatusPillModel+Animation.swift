//
//  ChatStatusPillModel+Animation.swift
//  Bloom
//

import SwiftUI
import UIKit

extension ChatStatusPillModel {
    func configure(
        phase: Phase,
        text: String,
        accent: AppAccent,
        readTime: String? = nil
    ) {
        let changed = self.phase != phase
        self.accent = accent
        self.phase = phase
        self.text = text
        if phase == .failed {
            applyExpandedText(String(localized: "Not sent"))
        } else {
            updateExpandedText(readTime)
        }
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

    /// Flies the pill in from under the message, then scales and fades it into the corner.
    func playAppearance(rise: CGFloat) {
        guard isVisible else { return }
        flightTask?.cancel()
        isHiding = false
        onLayerChange?(false)
        prepareAppearance(rise: rise)
        startOrbit()
        flightTask = Task { @MainActor [weak self] in await self?.runAppearance() }
    }

    private func prepareAppearance(rise: CGFloat) {
        self.rise = rise
        flightProgress = 0
        scaleProgress = 0
        opacity = 0
        blur = Self.flightBlur
        isSettled = false
        firstDrawn = false
        secondDrawn = false
        updateInteractive()
    }

    private func startOrbit() {
        withAnimation(.smooth(duration: Self.appearDuration)) {
            flightProgress = 1
        }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            scaleProgress = 1
            opacity = 1
            blur = 0
            firstDrawn = phase == .sent || phase == .read
            secondDrawn = phase == .read
        }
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

    /// Fades and shrinks the pill in place.
    func hide(animated: Bool) {
        guard isVisible else { return }
        isVisible = false
        isHiding = true
        isSettled = false
        flightTask?.cancel()
        updateInteractive()
        guard animated else {
            clearHiddenState()
            return
        }
        rise = Self.hideRise
        flightProgress = 1
        hideStandard()
        flightTask = Task { @MainActor [weak self] in await self?.runHide() }
    }

    private func hideStandard() {
        // Fade and shrink in place: travelling down made the pill cross the next message's
        // status pill. The longer ease-in keeps the glass from turning dark halfway through.
        withAnimation(.easeIn(duration: 0.4)) {
            scaleProgress = 0
            opacity = 0
            blur = Self.flightBlur
        }
    }

    private func clearFlightState() {
        flightProgress = 0
        scaleProgress = 0
        opacity = 0
        blur = 0
        rise = 0
    }

    private func clearHiddenState() {
        rise = 0
        flightProgress = 0
        scaleProgress = 0
        opacity = 0
        blur = 0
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
            withAnimation(.spring(response: 0.34, dampingFraction: 0.68)) {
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
        expandedText = ""
        accent = .blue
        isExpanded = false
        expandedWidth = Self.size
        clearFlightState()
        firstDrawn = false
        secondDrawn = false
        tickShift = 0
        isInteractive = false
        onTap = nil
        onLayerChange = nil
    }

    private func updateExpandedText(_ readTime: String?) {
        applyExpandedText(readTime.map { String(localized: "Read at \($0)") } ?? String(localized: "Read"))
    }

    private func applyExpandedText(_ text: String) {
        expandedText = text
        let font: UIFont = ChatBubbleLayout.statusFont
        let labelWidth = ceil((expandedText as NSString).size(withAttributes: [.font: font]).width)
        expandedWidth = max(Self.size, labelWidth + 20)
    }

    private func updateDraw(animated: Bool) {
        let first = phase == .sent || phase == .read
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
}
