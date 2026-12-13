@preconcurrency import BloomRoot
import Foundation
import OSLog

@MainActor
final class BloomRootClient {
    /// The BloomRoot release bundled with this build, as reported by the framework.
    static var version: String {
        ClientVersion()
    }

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
            guard BloomRootError.isDatabaseFailure(error) else {
                throw BloomRootError.initializationFailed(error)
            }
            // The database was written by an older build: recreate it once instead of refusing to start.
            try BloomRootStorage.resetDatabase()
            do {
                try client.initialize()
            } catch {
                throw BloomRootError.initializationFailed(error)
            }
        }

        isInitialized = true
    }

    func freeMemory() {
        client.freeMemory()
    }

    /// Go runtime memory used by bloom-root, for the debug overlay. Zero when the stats payload fails.
    func memoryUsage() -> BloomRootMemory {
        do {
            let data = try client.memoryUsageJSON()
            return try BloomRootJSON.makeDecoder().decode(BloomRootMemory.self, from: data)
        } catch {
            Logger.bloom.error("bloom-root memory stats failed: \(error, privacy: .public)")
            return .zero
        }
    }

    func run<T: Sendable>(_ operation: @escaping @Sendable (ClientBloomClient) throws -> T) async throws -> T {
        let client = client
        return try await Task.detached(priority: .userInitiated) { @Sendable in
            try operation(client)
        }.value
    }
}
