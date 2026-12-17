// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

enum RTChange: Codable, Equatable, Sendable {
    case rtSave(RTRecord)
    case rtDelete(UUID)
    case rtToggleFavorite(UUID)
    case rtClear

    private enum CodingKeys: String, CodingKey {
        case rtSave = "save"
        case rtDelete = "delete"
        case rtToggleFavorite = "toggleFavorite"
        case rtClear = "clear"
    }
}
