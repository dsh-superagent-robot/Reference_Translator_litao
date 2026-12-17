// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import UIKit

struct RTTranslationResult: Sendable {
    let rtText: String
    let rtDetectedSource: String?
    let rtChunks: [String]
}

struct RTHuoshanClient: Sendable {
    let rtBaseURL: URL
    let rtSession: URLSession

    init(rtBaseURL: URL = RTServiceConfiguration.rtBaseURL, rtSession: URLSession = .shared) {
        self.rtBaseURL = rtBaseURL
        self.rtSession = rtSession
    }

    private struct RTEnvelope: Decodable {
        struct RTData: Decodable {
            struct RTItem: Decodable {
                let rtTranslation: String
                let rtDetectedSourceLanguage: String?

                enum CodingKeys: String, CodingKey {
                    case rtTranslation = "Translation"
                    case rtDetectedSourceLanguage = "DetectedSourceLanguage"
                }
            }
            let rtTranslationList: [RTItem]

            enum CodingKeys: String, CodingKey {
                case rtTranslationList = "TranslationList"
            }
        }
        let rtCode: Int
        let rtMsg: String?
        let rtData: RTData?

        enum CodingKeys: String, CodingKey {
            case rtCode = "code"
            case rtMsg = "msg"
            case rtData = "data"
        }
    }

    func rtTranslate(rtText: String, rtSource: String, rtTarget: String) async throws -> RTTranslationResult {
        let rtInput = rtText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtInput.isEmpty else { throw RTAppError.rtEmptyInput }
        guard rtSource != rtTarget else { throw RTAppError.rtSameLanguage }
        guard let rtTargetLanguage = RTLanguageCatalog.rtLanguage(rtCode: rtTarget),
              let rtTargetCode = rtTargetLanguage.rtVolcanoCode else {
            throw RTAppError.rtUnsupportedLanguage(RTLanguageCatalog.rtName(rtCode: rtTarget))
        }
        let rtSourceCode: String?
        if rtSource == RTLanguageCatalog.rtAutoCode {
            rtSourceCode = nil
        } else if let rtLanguage = RTLanguageCatalog.rtLanguage(rtCode: rtSource),
                  let rtCode = rtLanguage.rtVolcanoCode {
            rtSourceCode = rtCode
        } else {
            throw RTAppError.rtUnsupportedLanguage(RTLanguageCatalog.rtName(rtCode: rtSource))
        }

        let rtChunks = rtSplit(rtInput)
        var rtTranslations: [String] = []
        var rtDetected: String?
        for rtChunkBatch in rtChunks {
            let rtItems = try await rtRequest(rtTexts: rtChunkBatch, rtSource: rtSourceCode, rtTarget: rtTargetCode)
            rtTranslations.append(contentsOf: rtItems.map(\.rtTranslation))
            if rtDetected == nil {
                rtDetected = rtItems.first?.rtDetectedSourceLanguage
            }
        }
        let rtJoined = rtTranslations.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtJoined.isEmpty else { throw RTAppError.rtEmptyTranslation }
        return RTTranslationResult(rtText: rtJoined, rtDetectedSource: rtDetected, rtChunks: rtChunks.flatMap { $0 })
    }

    /// 文档规定单请求 1–16 条、总长 5000 字符；≥1501 字符走分片路径并以换行连接。
    private func rtSplit(_ rtText: String) -> [[String]] {
        guard rtText.count >= 1501 else { return [[rtText]] }
        var rtBatches: [[String]] = []
        var rtCurrent: [String] = []
        var rtCurrentLength = 0
        let rtPieces = rtText.components(separatedBy: "\n")
        for rtPiece in rtPieces {
            var rtRemaining = rtPiece
            while !rtRemaining.isEmpty {
                let rtChunkLimit = 4800
                let rtTake = String(rtRemaining.prefix(rtChunkLimit))
                rtRemaining = String(rtRemaining.dropFirst(rtChunkLimit))
                if rtCurrentLength + rtTake.count > 4800 || rtCurrent.count >= 16 {
                    rtBatches.append(rtCurrent)
                    rtCurrent = []
                    rtCurrentLength = 0
                }
                rtCurrent.append(rtTake)
                rtCurrentLength += rtTake.count
            }
        }
        if !rtCurrent.isEmpty { rtBatches.append(rtCurrent) }
        return rtBatches.isEmpty ? [[rtText]] : rtBatches
    }

    private func rtRequest(rtTexts: [String], rtSource: String?, rtTarget: String) async throws -> [RTEnvelope.RTData.RTItem] {
        var rtBodyJSON: [String: Any] = [
            "TextList": rtTexts,
            "TargetLanguage": rtTarget
        ]
        if let rtSource { rtBodyJSON["SourceLanguage"] = rtSource }
        let rtBody: [String: Any] = [
            "addr": "https://translate.volcengineapi.com",
            "path": "/",
            "service": "translate",
            "region": "cn-north-1",
            "action": "TranslateText",
            "version": "2020-06-01",
            "method": "POST",
            "contentType": "application/json",
            "bodyJson": rtBodyJSON
        ]
        let rtURL = rtBaseURL.appendingPathComponent("huoshan/common/request")
        var rtRequest = URLRequest(url: rtURL)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 30
        rtRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rtRequest.httpBody = try JSONSerialization.data(withJSONObject: rtBody)
        do {
            let (rtData, rtResponse) = try await rtSession.data(for: rtRequest)
            _ = try RTHTTP.rtValidate(rtResponse)
            let rtEnvelope = try RTHTTP.rtDecodeBase64JSON(RTEnvelope.self, rtData: rtData)
            guard rtEnvelope.rtCode == 0 else {
                throw RTAppError.rtServer(rtEnvelope.rtMsg?.isEmpty == false ? rtEnvelope.rtMsg! : "翻译失败")
            }
            guard let rtItems = rtEnvelope.rtData?.rtTranslationList, !rtItems.isEmpty else {
                throw RTAppError.rtEmptyTranslation
            }
            guard rtItems.allSatisfy({ !$0.rtTranslation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
                throw RTAppError.rtEmptyTranslation
            }
            return rtItems
        } catch let rtError as RTAppError {
            throw rtError
        } catch is URLError {
            throw RTAppError.rtNetwork
        } catch {
            throw RTAppError.rtServer("翻译失败，请稍后重试")
        }
    }
}

enum RTServiceConfiguration {
    /// 服务主机来自项目信息.json 的 app.ip；第三方地址与凭据走配置接口。
    static let rtHost = "47.237.114.146"
    static let rtBaseURL = URL(string: "http://\(rtHost):8089")!
    static let rtAIQuestionURL = URL(string: "http://\(rtHost):8110")!
    static let rtBundleID = Bundle.main.bundleIdentifier ?? "com.random.applications.unique"
    static let rtVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    static let rtPrivacyURL = URL(string: "https://oneridelt.xyz/fanyiruanjian/privacy.html")!
    static let rtCustomerEmail = "litaor_dev@163.com"
    static let rtAppStoreID = "6823523482"

    static var rtSystemVersion: String {
        "iOS \(UIDevice.current.systemVersion)"
    }
}

