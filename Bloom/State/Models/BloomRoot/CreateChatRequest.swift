import Foundation

struct CreateChatRequest: Sendable {
    var userId: String
    var mlKem768PublicKey: String
    var x448PublicKey: String
    var ed448PublicKey: String

    init(
        userId: String,
        mlKem768PublicKey: String = "",
        x448PublicKey: String = "",
        ed448PublicKey: String = ""
    ) {
        self.userId = userId
        self.mlKem768PublicKey = mlKem768PublicKey
        self.x448PublicKey = x448PublicKey
        self.ed448PublicKey = ed448PublicKey
    }
}
