// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

struct RTSnapshot: Codable, Equatable, Sendable {
    var rtRevision: Int
    var rtRecords: [RTRecord]

    init(rtRevision: Int = 0, rtRecords: [RTRecord] = []) {
        self.rtRevision = rtRevision
        self.rtRecords = rtRecords
    }

    private enum CodingKeys: String, CodingKey {
        case rtRevision = "revision"
        case rtRecords = "records"
    }
}
