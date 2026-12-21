//
//  ChatListHost.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Hosts the UIKit chat list inside the SwiftUI navigation screen.
struct ChatListHost: UIViewControllerRepresentable {
    let snapshot: ChatListSnapshot
    let topInset: CGFloat
    let bottomInset: CGFloat
    let bloomManager: BloomManager
    let router: Router

    func makeUIViewController(context: Context) -> ChatListViewController {
        ChatListViewController(bloomManager: bloomManager, router: router)
    }

    func updateUIViewController(_ controller: ChatListViewController, context: Context) {
        controller.update(snapshot: snapshot, topInset: topInset, bottomInset: bottomInset)
    }
}
