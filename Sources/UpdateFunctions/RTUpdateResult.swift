// Architecture: ModelViewUpdate
// Layer: Application
import Foundation

struct RTUpdateResult: Sendable {
    let rtModel: RTSnapshot
    let rtExpectedRevision: Int
}

// Architecture: ModelViewUpdate
// Layer: Application
enum RTUpdateFunction {
    static func rtUpdate(_ rtMessage: RTFeatureMessage, rtModel: RTSnapshot) throws -> RTUpdateResult {
        switch rtMessage {
        case .rtEdit(let rtChange):
            return RTUpdateResult(
                rtModel: try RTEditRules.rtApply(rtChange, rtTo: rtModel),
                rtExpectedRevision: rtModel.rtRevision
            )
        case .rtRemoveAll:
            var rtNext = rtModel
            rtNext.rtRecords.removeAll()
            return RTUpdateResult(rtModel: rtNext, rtExpectedRevision: rtModel.rtRevision)
        }
    }
}

// Architecture: ModelViewUpdate
// Layer: Application
