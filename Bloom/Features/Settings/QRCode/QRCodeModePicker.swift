//
//  QRCodeModePicker.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Native segmented control in a clear Liquid Glass capsule.
struct QRCodeModePicker: View {
    @Binding var mode: QRCodeMode

    var body: some View {
        NativeModePicker(mode: $mode)
            .frame(width: Theme.qrCode.pickerWidth, height: Theme.qrCode.pickerHeight)
            .glassEffect(
                .clear.tint(Theme.colors.black.opacity(Theme.qrCode.glassTintOpacity)).interactive(),
                in: Capsule()
            )
    }
}

private struct NativeModePicker: UIViewRepresentable {
    @Binding var mode: QRCodeMode

    func makeCoordinator() -> Coordinator {
        Coordinator(mode: $mode)
    }

    func makeUIView(context: Context) -> PickerContainerView {
        let container = PickerContainerView()
        let control = container.control
        configure(control)
        control.selectedSegmentIndex = mode == .myCode ? 0 : 1
        control.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        return container
    }

    func updateUIView(_ container: PickerContainerView, context: Context) {
        let index = mode == .myCode ? 0 : 1
        if container.control.selectedSegmentIndex != index {
            container.control.selectedSegmentIndex = index
        }
        context.coordinator.mode = $mode
    }

    private func configure(_ control: UISegmentedControl) {
        control.overrideUserInterfaceStyle = .dark
        control.backgroundColor = .clear
        control.isOpaque = false
        configureTitles(control)
    }

    private func configureTitles(_ control: UISegmentedControl) {
        let font = UIFont.rounded(size: Theme.qrCode.pickerFontSize, weight: .semibold)
        control.setTitleTextAttributes(
            [.font: font, .foregroundColor: UIColor.white.withAlphaComponent(0.7)],
            for: .normal
        )
        control.setTitleTextAttributes(
            [.font: font, .foregroundColor: UIColor.white],
            for: .selected
        )
    }

    final class Coordinator: NSObject {
        var mode: Binding<QRCodeMode>

        init(mode: Binding<QRCodeMode>) {
            self.mode = mode
        }

        @objc func changed(_ sender: UISegmentedControl) {
            mode.wrappedValue = sender.selectedSegmentIndex == 0 ? .myCode : .scan
        }
    }
}

final class PickerContainerView: UIView {
    let control = UISegmentedControl(items: [
        String(localized: "My code"),
        String(localized: "Scan"),
    ])

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        control.backgroundColor = .clear
        control.translatesAutoresizingMaskIntoConstraints = false
        addSubview(control)
        NSLayoutConstraint.activate([
            control.leadingAnchor.constraint(equalTo: leadingAnchor),
            control.trailingAnchor.constraint(equalTo: trailingAnchor),
            control.topAnchor.constraint(equalTo: topAnchor),
            control.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: Theme.qrCode.pickerHeight)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        control.frame = bounds
    }
}
