// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
#if canImport(MLKitTranslate)
import MLKitTranslate
#endif

enum RTOfflineModelStatus: Equatable, Sendable {
    case rtDownloaded
    case rtDownloading
    case rtNotDownloaded
    case rtUnsupported

    var rtTitle: String {
        switch self {
        case .rtDownloaded: "已下载"
        case .rtDownloading: "下载中"
        case .rtNotDownloaded: "下载"
        case .rtUnsupported: "不支持离线"
        }
    }
}

enum RTOfflineTranslationError: Error, LocalizedError {
    case rtUnsupportedAutoLanguage
    case rtSameLanguage
    case rtUnsupportedLanguage
    case rtEmptyResult
    case rtPackageMissing(String)

    var errorDescription: String? {
        switch self {
        case .rtUnsupportedAutoLanguage: "离线翻译暂不支持自动检测，请手动选择源语言"
        case .rtSameLanguage: "源语言和目标语言不能相同"
        case .rtUnsupportedLanguage: "当前语言不支持 Google 离线翻译"
        case .rtEmptyResult: "离线翻译结果为空"
        case .rtPackageMissing(let rtLanguage): "请先下载 \(rtLanguage) 离线语言包"
        }
    }
}

/// Google ML Kit 端侧翻译；默认在线，用户开启离线开关后走该链路。
actor RTOfflineTranslationService {
    static let rtShared = RTOfflineTranslationService()

    #if canImport(MLKitTranslate)
    private var rtTranslators: [String: Translator] = [:]
    private var rtDownloading: Set<String> = []

    func rtStatus(rtLanguageCode: String) -> RTOfflineModelStatus {
        guard let rtLanguage = rtLanguage(rtLanguageCode) else { return .rtUnsupported }
        if rtLanguage == .english { return .rtDownloaded }
        if rtDownloading.contains(rtLanguageCode) { return .rtDownloading }
        let rtModel = TranslateRemoteModel.translateRemoteModel(language: rtLanguage)
        return ModelManager.modelManager().isModelDownloaded(rtModel) ? .rtDownloaded : .rtNotDownloaded
    }

    func rtDownload(rtLanguageCode: String) async throws {
        guard let rtLanguage = rtLanguage(rtLanguageCode) else {
            throw RTOfflineTranslationError.rtUnsupportedLanguage
        }
        if rtLanguage == .english { return }
        if rtDownloading.contains(rtLanguageCode) { return }
        let rtModel = TranslateRemoteModel.translateRemoteModel(language: rtLanguage)
        if ModelManager.modelManager().isModelDownloaded(rtModel) { return }
        rtDownloading.insert(rtLanguageCode)
        defer { rtDownloading.remove(rtLanguageCode) }
        _ = ModelManager.modelManager().download(
            rtModel,
            conditions: ModelDownloadConditions(allowsCellularAccess: true, allowsBackgroundDownloading: false)
        )
        // 文档要求轮询 1 秒 × 最多 120 次，避免依赖单一回调。
        for _ in 0..<120 {
            try await Task.sleep(nanoseconds: 1_000_000_000)
            if ModelManager.modelManager().isModelDownloaded(rtModel) { return }
        }
        throw RTAppError.rtTimeout
    }

    func rtDelete(rtLanguageCode: String) throws {
        guard let rtLanguage = rtLanguage(rtLanguageCode), rtLanguage != .english else { return }
        let rtModel = TranslateRemoteModel.translateRemoteModel(language: rtLanguage)
        if ModelManager.modelManager().isModelDownloaded(rtModel) {
            ModelManager.modelManager().deleteDownloadedModel(rtModel) { _ in }
        }
        rtTranslators.removeValue(forKey: "\(rtLanguageCode)->any")
    }

    func rtTranslate(rtText: String, rtSource: String, rtTarget: String) async throws -> String {
        let rtInput = rtText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtInput.isEmpty else { return "" }
        guard rtSource != RTLanguageCatalog.rtAutoCode else { throw RTOfflineTranslationError.rtUnsupportedAutoLanguage }
        guard rtSource != rtTarget else { throw RTOfflineTranslationError.rtSameLanguage }
        guard let rtSourceLanguage = rtLanguage(rtSource),
              let rtTargetLanguage = rtLanguage(rtTarget) else {
            throw RTOfflineTranslationError.rtUnsupportedLanguage
        }
        let rtSourceModel = TranslateRemoteModel.translateRemoteModel(language: rtSourceLanguage)
        let rtTargetModel = TranslateRemoteModel.translateRemoteModel(language: rtTargetLanguage)
        if rtSourceLanguage != .english, !ModelManager.modelManager().isModelDownloaded(rtSourceModel) {
            throw RTOfflineTranslationError.rtPackageMissing(RTLanguageCatalog.rtName(rtCode: rtSource))
        }
        if rtTargetLanguage != .english, !ModelManager.modelManager().isModelDownloaded(rtTargetModel) {
            throw RTOfflineTranslationError.rtPackageMissing(RTLanguageCatalog.rtName(rtCode: rtTarget))
        }
        let rtKey = "\(rtSource)->\(rtTarget)"
        let rtTranslator: Translator
        if let rtCached = rtTranslators[rtKey] {
            rtTranslator = rtCached
        } else {
            let rtOptions = TranslatorOptions(sourceLanguage: rtSourceLanguage, targetLanguage: rtTargetLanguage)
            rtTranslator = Translator.translator(options: rtOptions)
            rtTranslators[rtKey] = rtTranslator
        }
        try await withCheckedThrowingContinuation { (rtContinuation: CheckedContinuation<Void, Error>) in
            rtTranslator.downloadModelIfNeeded { rtError in
                if let rtError {
                    rtContinuation.resume(throwing: rtError)
                } else {
                    rtContinuation.resume()
                }
            }
        }
        let rtResult: String = try await withCheckedThrowingContinuation { rtContinuation in
            rtTranslator.translate(rtInput) { rtTranslated, rtError in
                if let rtError {
                    rtContinuation.resume(throwing: rtError)
                } else if let rtTranslated, !rtTranslated.isEmpty {
                    rtContinuation.resume(returning: rtTranslated)
                } else {
                    rtContinuation.resume(throwing: RTOfflineTranslationError.rtEmptyResult)
                }
            }
        }
        return rtResult
    }

    private func rtLanguage(_ rtCode: String) -> TranslateLanguage? {
        guard TranslateLanguage.allLanguages().contains(where: { $0.rawValue == rtCode }) else { return nil }
        return TranslateLanguage(rawValue: rtCode)
    }

    func rtAllStatuses(rtCodes: [String]) -> [String: RTOfflineModelStatus] {
        var rtResult: [String: RTOfflineModelStatus] = [:]
        for rtCode in rtCodes {
            rtResult[rtCode] = rtStatus(rtLanguageCode: rtCode)
        }
        return rtResult
    }
    #else
    func rtStatus(rtLanguageCode: String) -> RTOfflineModelStatus { .rtUnsupported }
    func rtDownload(rtLanguageCode: String) async throws { throw RTOfflineTranslationError.rtUnsupportedLanguage }
    func rtDelete(rtLanguageCode: String) throws {}
    func rtTranslate(rtText: String, rtSource: String, rtTarget: String) async throws -> String {
        throw RTOfflineTranslationError.rtUnsupportedLanguage
    }
    private func rtLanguage(_ rtCode: String) -> TranslateLanguage? {
        guard TranslateLanguage.allLanguages().contains(where: { $0.rawValue == rtCode }) else { return nil }
        return TranslateLanguage(rawValue: rtCode)
    }

    func rtAllStatuses(rtCodes: [String]) -> [String: RTOfflineModelStatus] {
        Dictionary(uniqueKeysWithValues: rtCodes.map { ($0, RTOfflineModelStatus.rtUnsupported) })
    }
    #endif
}
