// Architecture: ModelViewUpdate
// Layer: Application
import Foundation

struct RTFeature: RTFeatureAPI {
    let rtRepository: any RTRepository

    func rtLoad() async throws -> RTSnapshot {
        try await rtRepository.rtLoad()
    }

    func rtChange(_ rtCommand: RTChange) async throws -> RTSnapshot {
        try await rtSend(.rtEdit(rtCommand))
    }

    func rtSend(_ rtMessage: RTFeatureMessage) async throws -> RTSnapshot {
        let rtModel = try await rtRepository.rtLoad()
        let rtOutput = try RTUpdateFunction.rtUpdate(rtMessage, rtModel: rtModel)
        return try await rtRepository.rtCommit(rtOutput.rtModel, rtExpected: rtOutput.rtExpectedRevision)
    }
}
