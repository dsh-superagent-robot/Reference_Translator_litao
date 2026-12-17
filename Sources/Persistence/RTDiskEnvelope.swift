// Architecture: ModelViewUpdate
// Layer: Data
import Foundation

// Architecture: ModelViewUpdate
// Layer: Data
import Foundation

struct RTDiskEnvelope: Codable, Sendable {
    let rtSchemaVersion: Int
    let rtSnapshot: RTSnapshot

    private enum CodingKeys: String, CodingKey {
        case rtSchemaVersion = "schemaVersion"
        case rtSnapshot = "snapshot"
    }
}
