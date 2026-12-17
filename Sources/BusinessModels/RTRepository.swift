// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

protocol RTRepository: Sendable {
    func rtLoad() async throws -> RTSnapshot
    func rtCommit(_ rtCandidate: RTSnapshot, rtExpected rtRevision: Int) async throws -> RTSnapshot
}
