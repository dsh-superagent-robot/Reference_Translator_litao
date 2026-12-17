// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

enum RTEditRules {
    static func rtValidate(_ rtSnapshot: RTSnapshot) throws {
        guard rtSnapshot.rtRevision >= 0 else { throw RTAppError.rtCorruptData }
        guard Set(rtSnapshot.rtRecords.map(\.id)).count == rtSnapshot.rtRecords.count else {
            throw RTAppError.rtDuplicateID
        }
        guard rtSnapshot.rtRecords.allSatisfy({
            !$0.rtSourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !$0.rtTargetText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }) else { throw RTAppError.rtEmptyTitle }
    }

    static func rtApply(_ rtChange: RTChange, rtTo rtSource: RTSnapshot) throws -> RTSnapshot {
        try rtValidate(rtSource)
        var rtNext = rtSource
        switch rtChange {
        case .rtSave(var rtRecord):
            rtRecord.rtSourceText = rtRecord.rtSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
            rtRecord.rtTargetText = rtRecord.rtTargetText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rtRecord.rtSourceText.isEmpty, !rtRecord.rtTargetText.isEmpty else {
                throw RTAppError.rtEmptyTitle
            }
            rtRecord.rtUpdatedAt = Date()
            if let rtIndex = rtNext.rtRecords.firstIndex(where: { $0.id == rtRecord.id }) {
                rtNext.rtRecords[rtIndex] = rtRecord
            } else {
                rtNext.rtRecords.append(rtRecord)
            }
            rtNext.rtRecords.sort { $0.rtCreatedAt > $1.rtCreatedAt }
        case .rtDelete(let rtID):
            guard rtNext.rtRecords.contains(where: { $0.id == rtID }) else { throw RTAppError.rtNotFound }
            rtNext.rtRecords.removeAll { $0.id == rtID }
        case .rtToggleFavorite(let rtID):
            guard let rtIndex = rtNext.rtRecords.firstIndex(where: { $0.id == rtID }) else {
                throw RTAppError.rtNotFound
            }
            rtNext.rtRecords[rtIndex].rtIsFavorite.toggle()
            rtNext.rtRecords[rtIndex].rtUpdatedAt = Date()
        case .rtClear:
            rtNext.rtRecords.removeAll()
        }
        return rtNext
    }
}
