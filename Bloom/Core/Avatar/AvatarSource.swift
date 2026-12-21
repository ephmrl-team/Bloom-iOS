//
//  AvatarSource.swift
//  Bloom
//

import Foundation

/// Everything AvatarView needs to draw either a remote avatar or the deterministic blob fallback.
struct AvatarSource: Equatable, Sendable {
    var id: String
    var name: String
    var seed: String
    var image: String?
    var thumbhash: String?

    var blobSeed: String {
        seed.isEmpty ? id : seed
    }
}
