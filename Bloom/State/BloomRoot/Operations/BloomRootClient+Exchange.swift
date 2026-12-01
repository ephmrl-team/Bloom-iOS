@preconcurrency import BloomKit
import Foundation

extension BloomRootClient {
    func cancelExchange() {
        client.cancelExchange()
    }

    func exchange(
        type: String?,
        roomID: String?,
        fingerprint: String?
    ) async throws -> String {
        try await run { client in
            var nsError: NSError?
            let result = client.exchange(
                type,
                roomID: roomID,
                fingerprint: fingerprint,
                error: &nsError
            )
            if let nsError {
                throw nsError
            }
            return result
        }
    }

    func generateExchangeFingerprint() -> String {
        client.generateExchangeFingerprint()
    }
}
