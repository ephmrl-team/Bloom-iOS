import BloomKit
import Foundation

@MainActor
final class BloomRootClient {
    private(set) var client: ClientBloomClient
    private var isInitialized = false

    init(configuration: BloomRootConfiguration) throws {
        guard let client = ClientNewClient(
            configuration.baseURL,
            configuration.websocketURL,
            configuration.storagePath,
            configuration.encryptionKey
        ) else {
            throw BloomRootError.clientUnavailable
        }
        self.client = client
    }

    func initialize() throws {
        guard !isInitialized else { return }

        do {
            try client.initialize()
        } catch {
            throw BloomRootError.initializationFailed(error)
        }

        isInitialized = true
    }
}
