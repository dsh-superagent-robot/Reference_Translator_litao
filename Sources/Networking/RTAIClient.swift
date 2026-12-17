// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import UIKit
import OSLog

struct RTAIChatMessage: Codable, Equatable, Sendable {
    enum RTRole: String, Codable, Sendable {
        case rtSystem = "system"
        case rtUser = "user"
        case rtAssistant = "assistant"
    }

    let rtRole: RTRole
    let rtContent: String
    let rtImageURLs: [String]

    init(rtRole: RTRole, rtContent: String, rtImageURLs: [String] = []) {
        self.rtRole = rtRole
        self.rtContent = rtContent
        self.rtImageURLs = rtImageURLs
    }
}

enum RTAIChatEvent: Sendable {
    case rtReasoning(String)
    case rtContent(String)
    case rtFinished(String?)
}

struct RTAIConfiguration: Sendable {
    let rtProvider: URL
    let rtAPIKey: String
    let rtModel: String
}

struct RTAITranslationResult: Sendable {
    let rtText: String
}

enum RTContextualCategory: String, CaseIterable, Sendable {
    case rtMeaning
    case rtDictionary
    case rtSynonyms
    case rtExamples
    case rtTone

    var rtTitle: String {
        switch self {
        case .rtMeaning: "含义"
        case .rtDictionary: "词典"
        case .rtSynonyms: "同义词 / 反义词"
        case .rtExamples: "例句"
        case .rtTone: "语气"
        }
    }
}

struct RTContextualEntry: Identifiable, Sendable, Equatable {
    let id = UUID()
    let rtTitle: String
    let rtDetail: String
}

private let rtAILogger = Logger(subsystem: "com.random.applications.unique", category: "ai")

struct RTAIClient: Sendable {
    let rtSession: URLSession
    let rtBaseURL: URL

    init(rtSession: URLSession = .shared, rtBaseURL: URL = RTServiceConfiguration.rtBaseURL) {
        self.rtSession = rtSession
        self.rtBaseURL = rtBaseURL
    }

    // MARK: - 第三方配置

    func rtFetchConfiguration() async throws -> RTAIConfiguration {
        let rtGUID = RTKeychain.rtDeviceGUID()
        let rtTimestamp = String(Int(Date().timeIntervalSince1970))
        let rtSign = RTNetworkCrypto.rtMD5(rtGUID + rtTimestamp)
        let rtBody: [String: String] = ["guid": rtGUID, "ts": rtTimestamp, "sign": rtSign]
        let rtURL = rtBaseURL.appendingPathComponent("common/security/third-party/config/deepseek")
        var rtRequest = URLRequest(url: rtURL)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 20
        rtRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rtRequest.httpBody = try JSONSerialization.data(withJSONObject: rtBody)

        do {
            let (rtData, rtResponse) = try await rtSession.data(for: rtRequest)
            _ = try RTHTTP.rtValidate(rtResponse)
            guard let rtText = String(data: rtData, encoding: .utf8) else {
                throw RTAppError.rtConfiguration("AI 服务配置读取失败")
            }
            let rtPlain = try RTNetworkCrypto.rtDecryptAES256(rtText)
            let rtEnvelope = try JSONDecoder().decode(RTConfigEnvelope.self, from: rtPlain)
            guard rtEnvelope.rtCode == 0, let rtPayload = rtEnvelope.rtData,
                  let rtURL = URL(string: rtPayload.rtProvider), !rtPayload.rtKey.isEmpty, !rtPayload.rtModel.isEmpty else {
                throw RTAppError.rtConfiguration(rtEnvelope.rtMsg ?? "AI 服务配置读取失败")
            }
            return RTAIConfiguration(rtProvider: rtURL, rtAPIKey: rtPayload.rtKey, rtModel: rtPayload.rtModel)
        } catch let rtError as RTAppError {
            rtAILogger.error("configuration failed: \(String(describing: rtError), privacy: .public)")
            throw rtError
        } catch {
            rtAILogger.error("configuration failed: \(String(describing: error), privacy: .public)")
            throw RTAppError.rtConfiguration("AI 服务配置读取失败，请稍后重试")
        }
    }

    private struct RTConfigEnvelope: Decodable {
        struct RTPayload: Decodable {
            let rtProvider: String
            let rtKey: String
            let rtModel: String

            enum CodingKeys: String, CodingKey {
                case rtProvider = "thirty_party_provider"
                case rtKey = "thirty_party_api_key"
                case rtModel = "thirty_party_default_model"
            }
        }
        let rtCode: Int
        let rtMsg: String?
        let rtData: RTPayload?

        enum CodingKeys: String, CodingKey {
            case rtCode = "code"
            case rtMsg = "msg"
            case rtData = "data"
        }
    }

    // MARK: - 流式问答

    func rtStreamChat(
        rtMessages: [RTAIChatMessage],
        rtMaxTokens: Int = 8192,
        rtConfiguration: RTAIConfiguration? = nil
    ) -> AsyncThrowingStream<RTAIChatEvent, Error> {
        AsyncThrowingStream { rtContinuation in
            let rtTask = Task {
                do {
                    let rtConfig: RTAIConfiguration
                    if let rtConfiguration {
                        rtConfig = rtConfiguration
                    } else {
                        rtConfig = try await rtFetchConfiguration()
                    }
                    try await rtRunSSE(
                        rtConfig: rtConfig,
                        rtMessages: rtMessages,
                        rtMaxTokens: rtMaxTokens,
                        rtContinuation: rtContinuation
                    )
                    rtContinuation.finish()
                } catch {
                    rtContinuation.finish(throwing: error)
                }
            }
            rtContinuation.onTermination = { _ in rtTask.cancel() }
        }
    }

    func rtCompleteChat(
        rtMessages: [RTAIChatMessage],
        rtMaxTokens: Int = 4096
    ) async throws -> String {
        var rtAnswer = ""
        var rtFinishReason: String?
        for try await rtEvent in rtStreamChat(rtMessages: rtMessages, rtMaxTokens: rtMaxTokens) {
            switch rtEvent {
            case .rtContent(let rtChunk): rtAnswer += rtChunk
            case .rtFinished(let rtReason): rtFinishReason = rtReason
            case .rtReasoning: break
            }
        }
        let rtTrimmed = rtAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtTrimmed.isEmpty else {
            if rtFinishReason == "length" {
                throw RTAppError.rtServer("AI 回答超出长度限制，请重试")
            }
            throw RTAppError.rtServer("AI 未返回有效内容，请重试")
        }
        return rtTrimmed
    }

    private func rtRunSSE(
        rtConfig: RTAIConfiguration,
        rtMessages: [RTAIChatMessage],
        rtMaxTokens: Int,
        rtContinuation: AsyncThrowingStream<RTAIChatEvent, Error>.Continuation
    ) async throws {
        var rtRequest = URLRequest(url: rtConfig.rtProvider)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 90
        rtRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rtRequest.setValue("Bearer \(rtConfig.rtAPIKey)", forHTTPHeaderField: "Authorization")
        let rtPayload: [String: Any] = [
            "model": rtConfig.rtModel,
            "stream": true,
            "max_tokens": rtMaxTokens,
            "messages": rtMessages.map { rtMessage -> [String: Any] in
                guard !rtMessage.rtImageURLs.isEmpty else {
                    return ["role": rtMessage.rtRole.rawValue, "content": rtMessage.rtContent]
                }
                var rtParts: [[String: Any]] = rtMessage.rtImageURLs.map { rtURL in
                    ["type": "image_url", "image_url": ["url": rtURL]]
                }
                rtParts.append(["type": "text", "text": rtMessage.rtContent])
                return ["role": rtMessage.rtRole.rawValue, "content": rtParts]
            }
        ]
        rtRequest.httpBody = try JSONSerialization.data(withJSONObject: rtPayload)

        let (rtBytes, rtResponse) = try await rtSession.bytes(for: rtRequest)
        _ = try RTHTTP.rtValidate(rtResponse)

        var rtLineBuffer = [UInt8]()
        var rtDataLines: [String] = []
        var rtReceivedContent = false
        var rtSawDone = false

        func rtFlushDataLines() throws {
            guard !rtDataLines.isEmpty else { return }
            let rtJoined = rtDataLines.joined(separator: "\n")
            rtDataLines.removeAll()
            let rtTrimmed = rtJoined.trimmingCharacters(in: .whitespacesAndNewlines)
            if rtTrimmed == "[DONE]" {
                rtSawDone = true
                return
            }
            guard let rtJSON = try? JSONSerialization.jsonObject(with: Data(rtTrimmed.utf8)) as? [String: Any] else {
                return
            }
            guard let rtChoices = rtJSON["choices"] as? [[String: Any]], let rtChoice = rtChoices.first else { return }
            if let rtDelta = rtChoice["delta"] as? [String: Any] {
                if let rtReasoning = rtDelta["reasoning_content"] as? String, !rtReasoning.isEmpty {
                    rtContinuation.yield(.rtReasoning(rtReasoning))
                }
                if let rtContent = rtDelta["content"] as? String, !rtContent.isEmpty {
                    rtReceivedContent = true
                    rtContinuation.yield(.rtContent(rtContent))
                }
            }
            if let rtFinish = rtChoice["finish_reason"] as? String {
                rtContinuation.yield(.rtFinished(rtFinish))
            }
        }

        do {
            for try await rtByte in rtBytes {
                if rtByte == 0x0A {
                    let rtLineBytes = rtLineBuffer.last == 0x0D ? Array(rtLineBuffer.dropLast()) : rtLineBuffer
                    rtLineBuffer.removeAll()
                    guard let rtLine = String(bytes: rtLineBytes, encoding: .utf8) else { continue }
                    if rtLine.isEmpty {
                        try rtFlushDataLines()
                        if rtSawDone { break }
                    } else if rtLine.hasPrefix("data:") {
                        let rtValue = rtLine.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        rtDataLines.append(rtValue)
                    }
                } else {
                    rtLineBuffer.append(rtByte)
                    if rtLineBuffer.count > 1_048_576 {
                        throw RTAppError.rtServer("AI 响应数据过大")
                    }
                }
            }
            if !rtLineBuffer.isEmpty, let rtLine = String(bytes: rtLineBuffer, encoding: .utf8), rtLine.hasPrefix("data:") {
                rtDataLines.append(rtLine.dropFirst(5).trimmingCharacters(in: .whitespaces))
            }
            try rtFlushDataLines()
        } catch is CancellationError {
            throw RTAppError.rtCancelled
        }

        guard rtSawDone || rtReceivedContent else {
            throw RTAppError.rtServer("AI 回答中断，请重试")
        }
    }

    // MARK: - AI 多模型文本翻译

    func rtAITranslate(rtText: String, rtSource: String, rtTarget: String, rtModel: String) async throws -> RTAITranslationResult {
        let rtGUID = RTKeychain.rtDeviceGUID()
        let rtTimestamp = Int(Date().timeIntervalSince1970)
        let rtProcessed = rtText.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
        let rtEncodedTo = rtTarget.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? rtTarget
        let rtSign = RTNetworkCrypto.rtMD5("\(rtGUID)\(rtTimestamp)\(rtEncodedTo)\(rtProcessed)O6CaXkLB")
        var rtComponents = URLComponents(url: rtBaseURL.appendingPathComponent("ai/trans"), resolvingAgainstBaseURL: false)
        rtComponents?.queryItems = [
            .init(name: "guid", value: rtGUID),
            .init(name: "ts", value: "\(rtTimestamp)"),
            .init(name: "bid", value: RTServiceConfiguration.rtBundleID),
            .init(name: "version", value: RTServiceConfiguration.rtVersion),
            .init(name: "from", value: rtSource == RTLanguageCatalog.rtAutoCode ? "auto" : rtSource),
            .init(name: "to", value: rtTarget),
            .init(name: "word", value: rtText),
            .init(name: "locale", value: Locale.current.identifier),
            .init(name: "systemVer", value: RTServiceConfiguration.rtSystemVersion),
            .init(name: "device_lang", value: rtSource == RTLanguageCatalog.rtAutoCode ? "auto" : rtSource),
            .init(name: "lang", value: rtTarget),
            .init(name: "sign", value: rtSign),
            .init(name: "model", value: rtModel)
        ]
        guard let rtURL = rtComponents?.url else { throw RTAppError.rtServer("请求地址异常") }
        var rtRequest = URLRequest(url: rtURL)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 45
        rtRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rtRequest.httpBody = Data(rtText.utf8)
        do {
            let (rtData, rtResponse) = try await rtSession.data(for: rtRequest)
            _ = try RTHTTP.rtValidate(rtResponse)
            let rtEnvelope = try JSONDecoder().decode(RTAITransResponse.self, from: rtData)
            guard rtEnvelope.rtCode == 0,
                  let rtResult = rtEnvelope.rtData?.rtResult?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rtResult.isEmpty else {
                throw RTAppError.rtEmptyTranslation
            }
            return RTAITranslationResult(rtText: rtResult)
        } catch let rtError as RTAppError {
            throw rtError
        } catch {
            throw RTAppError.rtNetwork
        }
    }

    private struct RTAITransResponse: Decodable {
        struct RTData: Decodable { let rtResult: String?; enum CodingKeys: String, CodingKey { case rtResult = "result" } }
        let rtCode: Int
        let rtData: RTData?
        enum CodingKeys: String, CodingKey { case rtCode = "code"; case rtData = "data" }
    }

    // MARK: - 写作工具（8110 提问 / 轮询）

    enum RTWritingAction: String, Sendable {
        case rtProofread
        case rtRewrite
        case rtTone
        case rtLength
        case rtReply
        case rtRegenerate

        var rtTitle: String {
            switch self {
            case .rtProofread: "语法纠错"
            case .rtRewrite: "AI 润色"
            case .rtTone: "语气"
            case .rtLength: "长度"
            case .rtReply: "回复"
            case .rtRegenerate: "重新生成"
            }
        }
    }

    enum RTTone: String, CaseIterable, Sendable {
        case rtKeep = "keepOriginal"
        case rtFriendly = "friendly"
        case rtProfessional = "professional"
        case rtFunny = "funny"
        case rtFlirty = "flirty"
        case rtSimplified = "simplified"

        var rtTitle: String {
            switch self {
            case .rtKeep: "原语气"
            case .rtFriendly: "友好"
            case .rtProfessional: "专业"
            case .rtFunny: "幽默"
            case .rtFlirty: "俏皮"
            case .rtSimplified: "简洁"
            }
        }
    }

    enum RTLength: String, CaseIterable, Sendable {
        case rtKeep = "keepOriginal"
        case rtConcise = "concise"
        case rtExtended = "extended"

        var rtTitle: String {
            switch self {
            case .rtKeep: "原长度"
            case .rtConcise: "缩短"
            case .rtExtended: "扩写"
            }
        }
    }

    func rtWriting(
        rtInput: String,
        rtAction: RTWritingAction,
        rtTone: RTTone = .rtKeep,
        rtLength: RTLength = .rtKeep,
        rtModel: String = "doubao"
    ) async throws -> String {
        let rtPrompt = rtWritingPrompt(rtInput: rtInput, rtAction: rtAction, rtTone: rtTone, rtLength: rtLength)
        let rtQuestionURL = RTServiceConfiguration.rtAIQuestionURL.appendingPathComponent("ai/question")
        let rtBoundary = "Boundary-\(UUID().uuidString)"
        var rtRequest = URLRequest(url: rtQuestionURL)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 60
        rtRequest.setValue("multipart/form-data; boundary=\(rtBoundary)", forHTTPHeaderField: "Content-Type")
        var rtBody = Data()
        let rtFields: [String: String] = [
            "guid": RTKeychain.rtDeviceGUID(),
            "bid": RTServiceConfiguration.rtBundleID,
            "msg": rtPrompt,
            "model": rtModel,
            "locale": "zh-Hans",
            "is_stream": "0"
        ]
        for (rtKey, rtValue) in rtFields {
            rtBody.append(Data("--\(rtBoundary)\r\n".utf8))
            rtBody.append(Data("Content-Disposition: form-data; name=\"\(rtKey)\"\r\n\r\n".utf8))
            rtBody.append(Data("\(rtValue)\r\n".utf8))
        }
        rtBody.append(Data("--\(rtBoundary)--\r\n".utf8))
        rtRequest.httpBody = rtBody

        let (rtData, rtResponse) = try await rtSession.data(for: rtRequest)
        _ = try RTHTTP.rtValidate(rtResponse)
        guard let rtText = String(data: rtData, encoding: .utf8) else { throw RTAppError.rtServer("写作工具响应异常") }
        let rtPlain = try RTNetworkCrypto.rtDecryptAES128(rtText)
        let rtEnvelope = try JSONDecoder().decode(RTQuestionEnvelope.self, from: rtPlain)
        guard rtEnvelope.rtCode == 0, let rtQuestionID = rtEnvelope.rtData else {
            throw RTAppError.rtServer(rtEnvelope.rtMsg ?? "写作工具请求失败")
        }

        var rtAccumulated = ""
        for rtAttempt in 0..<40 {
            if rtAttempt > 0 {
                try await Task.sleep(nanoseconds: 1_500_000_000)
            }
            let (rtAnswerData, rtAnswerResponse) = try await rtAnswer(rtQuestionID: rtQuestionID)
            _ = try RTHTTP.rtValidate(rtAnswerResponse)
            guard let rtAnswerText = String(data: rtAnswerData, encoding: .utf8) else { continue }
            let rtAnswerPlain = try RTNetworkCrypto.rtDecryptAES128(rtAnswerText)
            let rtAnswer = try JSONDecoder().decode(RTAnswerEnvelope.self, from: rtAnswerPlain)
            guard rtAnswer.rtCode == 0, let rtPayload = rtAnswer.rtData else { continue }
            rtAccumulated = rtPayload.rtAnswer
            if rtPayload.rtStatus == 1 {
                let rtResult = rtAccumulated.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rtResult.isEmpty else { throw RTAppError.rtEmptyTranslation }
                return rtResult
            }
            if rtPayload.rtStatus == 2 { throw RTAppError.rtServer("AI 处理失败，请重试") }
        }
        throw RTAppError.rtTimeout
    }

    private func rtAnswer(rtQuestionID: Int) async throws -> (Data, URLResponse) {
        let rtURL = RTServiceConfiguration.rtAIQuestionURL.appendingPathComponent("ai/answer")
        var rtRequest = URLRequest(url: rtURL)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 30
        rtRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rtRequest.httpBody = try JSONSerialization.data(withJSONObject: ["id": rtQuestionID])
        return try await rtSession.data(for: rtRequest)
    }

    private func rtWritingPrompt(rtInput: String, rtAction: RTWritingAction, rtTone: RTTone, rtLength: RTLength) -> String {
        var rtRules = """
        输出要求：
        1) 保持与输入相同的语言，不要翻译成英文；
        2) 只输出处理后的文本，不要加引号、解释或前后缀；
        3) 不改变原意，不新增事实信息。
        """
        switch rtAction {
        case .rtProofread:
            rtRules += "\n4) 修正拼写与语法错误。"
        case .rtRewrite, .rtRegenerate:
            rtRules += "\n4) 在保持原意的前提下润色表达；重新生成时必须是全新变体，不重复上次相同词句。"
        case .rtTone:
            rtRules += "\n4) 使用“\(rtTone.rtTitle)”语气；若语气为原语气则不得改动内容。"
        case .rtLength:
            rtRules += "\n4) 输出长度调整为“\(rtLength.rtTitle)”；若长度为原长度则不得改动内容。"
        case .rtReply:
            rtRules += "\n4) 根据输入生成一段自然的回复。"
        }
        return "你是一个写作助手。\n\(rtRules)\n待处理文本：\(rtInput)"
    }

    private struct RTQuestionEnvelope: Decodable {
        let rtCode: Int
        let rtMsg: String?
        let rtData: Int?
        enum CodingKeys: String, CodingKey { case rtCode = "code"; case rtMsg = "msg"; case rtData = "data" }
    }

    private struct RTAnswerEnvelope: Decodable {
        struct RTPayload: Decodable {
            let rtAnswer: String
            let rtStatus: Int
            enum CodingKeys: String, CodingKey { case rtAnswer = "answer"; case rtStatus = "status" }
        }
        let rtCode: Int
        let rtMsg: String?
        let rtData: RTPayload?
        enum CodingKeys: String, CodingKey { case rtCode = "code"; case rtMsg = "msg"; case rtData = "data" }
    }

    // MARK: - AI 能力族

    func rtTransliteration(rtText: String, rtTargetLanguage: RTLanguage) async throws -> String {
        let rtLatin = ["en", "fr", "de", "es", "pt", "it", "nl", "pl", "da", "fi", "cs", "ro", "ms", "sv", "vi", "id", "tr", "hu", "hr", "sk", "sl", "ca"].contains(rtTargetLanguage.rtCode)
        let rtInstruction = rtLatin
            ? "请用英文字符写出下面译文在目标语言中的读音，只输出读音，不要解释。"
            : "请用原文语言字符写出下面译文在目标语言中的读音，只输出读音，不要解释。"
        let rtMessages = [
            RTAIChatMessage(rtRole: .rtSystem, rtContent: rtInstruction),
            RTAIChatMessage(rtRole: .rtUser, rtContent: rtText)
        ]
        return try await rtCompleteChat(rtMessages: rtMessages, rtMaxTokens: 2048)
    }

    func rtAlternativeTranslation(rtText: String, rtSource: String, rtTarget: String) async throws -> String {
        let rtMessages = [
            RTAIChatMessage(rtRole: .rtSystem, rtContent: "你是专业翻译。请为给定原文提供一个更贴合语境、与现有译文不同的替代译文，只输出替代译文，不要解释。目标语言：\(RTLanguageCatalog.rtName(rtCode: rtTarget))。"),
            RTAIChatMessage(rtRole: .rtUser, rtContent: "原文：\(rtText)")
        ]
        return try await rtCompleteChat(rtMessages: rtMessages, rtMaxTokens: 2048)
    }

    func rtSuggestions(rtTargetLanguage: String, rtCount: Int = 3) async throws -> [String] {
        let rtMessages = [
            RTAIChatMessage(rtRole: .rtSystem, rtContent: "请只输出 \(rtCount) 条适合翻译应用首页的短建议词，每条不超过 5 个词，不得重复，用竖线 | 分隔，不要编号或解释。语言：\(RTLanguageCatalog.rtName(rtCode: rtTargetLanguage))。"),
            RTAIChatMessage(rtRole: .rtUser, rtContent: "生成建议词")
        ]
        let rtAnswer = try await rtCompleteChat(rtMessages: rtMessages, rtMaxTokens: 2048)
        let rtParts = rtAnswer.components(separatedBy: "|").map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty && $0.components(separatedBy: .whitespaces).count <= 5 }
        guard rtParts.count >= min(rtCount, 1) else { throw RTAppError.rtServer("建议词生成失败") }
        return Array(rtParts.prefix(rtCount))
    }

    func rtContextualInfo(
        rtText: String,
        rtTargetLanguage: String,
        rtCategory: RTContextualCategory,
        rtPaid: Bool
    ) async throws -> [RTContextualEntry] {
        let rtLimit = rtPaid ? 8 : 3
        let rtFormat: String
        switch rtCategory {
        case .rtMeaning:
            rtFormat = "只输出一行“含义：<一句话解释>”，不超过一句话。"
        case .rtDictionary:
            rtFormat = "输出词典信息，Section 使用 Noun、Verb、Origin、Etymology 之一，尽量给出完整同形异义词、目标语同义词、复数、动词、词源与词源学，每行格式为“Section：内容”。"
        case .rtSynonyms:
            rtFormat = "输出同义词与反义词，各给 \(rtLimit) 条，每行格式为“同义词：词1, 词2”或“反义词：词1, 词2”。"
        case .rtExamples:
            rtFormat = "输出最多 3 条例句，严格 CSV，每行“原文,译文”，不要表头。"
        case .rtTone:
            rtFormat = "固定输出 5 行，Option 顺序必须为 Friendly, Professional, Funny, Flirty, Simplified，逗号之间不得有空格，每行格式为“Option：表达”。"
        }
        let rtMessages = [
            RTAIChatMessage(rtRole: .rtSystem, rtContent: "你是语言学习助手。目标语言：\(RTLanguageCatalog.rtName(rtCode: rtTargetLanguage))。\(rtFormat) 不要输出无关解释。"),
            RTAIChatMessage(rtRole: .rtUser, rtContent: rtText)
        ]
        let rtAnswer = try await rtCompleteChat(rtMessages: rtMessages, rtMaxTokens: 4096)
        let rtRows = rtAnswer.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if rtCategory == .rtMeaning {
            return [RTContextualEntry(rtTitle: "含义", rtDetail: rtAnswer.trimmingCharacters(in: .whitespacesAndNewlines))]
        }
        return rtRows.map { rtLine in
            if let rtRange = rtLine.range(of: "：") {
                let rtTitle = String(rtLine[..<rtRange.lowerBound])
                let rtDetail = String(rtLine[rtRange.upperBound...])
                return RTContextualEntry(rtTitle: rtTitle, rtDetail: rtDetail)
            }
            return RTContextualEntry(rtTitle: rtCategory.rtTitle, rtDetail: rtLine)
        }
    }

    func rtGenerateTitle(rtText: String) async throws -> String {
        let rtMessages = [
            RTAIChatMessage(rtRole: .rtSystem, rtContent: "用不超过 12 个汉字概括下面文本的主题，只输出标题，不要标点。"),
            RTAIChatMessage(rtRole: .rtUser, rtContent: rtText)
        ]
        return try await rtCompleteChat(rtMessages: rtMessages, rtMaxTokens: 1024)
    }
}
