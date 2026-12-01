import Foundation

enum BloomRootError: LocalizedError {
    case missingStorage
    case clientUnavailable
    case databaseKeyUnavailable
    case missingPayload
    case initializationFailed(Error)

    var errorDescription: String? {
        switch self {
        case .missingStorage:
            return "App storage is not available."
        case .clientUnavailable:
            return "Failed to create the bloom root client."
        case .databaseKeyUnavailable:
            return "Failed to load the local database key."
        case .missingPayload:
            return "bloom root returned an empty payload."
        case let .initializationFailed(error):
            return "Failed to initialize bloom root: \(error.localizedDescription)"
        }
    }
}
