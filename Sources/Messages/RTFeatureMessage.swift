// Architecture: ModelViewUpdate
// Layer: Application
import Foundation

enum RTFeatureMessage: Sendable {
    case rtEdit(RTChange)
    case rtRemoveAll
}
