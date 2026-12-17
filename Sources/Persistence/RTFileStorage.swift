// Architecture: ModelViewUpdate
// Layer: Data
import Foundation

actor RTFileStorage: RTRepository {
    private let rtURL: URL
    private var rtCached: RTSnapshot?

    init(rtURL: URL) {
        self.rtURL = rtURL
    }

    func rtLoad() throws -> RTSnapshot {
        if let rtCached { return rtCached }
        guard FileManager.default.fileExists(atPath: rtURL.path) else {
            let rtEmpty = RTSnapshot()
            rtCached = rtEmpty
            return rtEmpty
        }
        let rtData = try Data(contentsOf: rtURL)
        let rtEnvelope = try JSONDecoder().decode(RTDiskEnvelope.self, from: rtData)
        guard rtEnvelope.rtSchemaVersion == 1 else { throw RTAppError.rtCorruptData }
        try RTEditRules.rtValidate(rtEnvelope.rtSnapshot)
        rtCached = rtEnvelope.rtSnapshot
        return rtEnvelope.rtSnapshot
    }

    func rtCommit(_ rtCandidate: RTSnapshot, rtExpected rtRevision: Int) throws -> RTSnapshot {
        let rtSaved = try rtLoad()
        guard rtSaved.rtRevision == rtRevision,
              rtCandidate.rtRevision == rtRevision,
              rtRevision < Int.max else { throw RTAppError.rtConflict }
        try RTEditRules.rtValidate(rtCandidate)
        var rtNext = rtCandidate
        rtNext.rtRevision += 1
        let rtPayload = try JSONEncoder().encode(RTDiskEnvelope(rtSchemaVersion: 1, rtSnapshot: rtNext))
        try FileManager.default.createDirectory(
            at: rtURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try rtPayload.write(to: rtURL, options: .atomic)
        rtCached = rtNext
        return rtNext
    }
}
