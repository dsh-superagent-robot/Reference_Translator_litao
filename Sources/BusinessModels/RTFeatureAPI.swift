// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

protocol RTFeatureAPI: Sendable {
    func rtLoad() async throws -> RTSnapshot
    func rtChange(_ rtCommand: RTChange) async throws -> RTSnapshot
}
