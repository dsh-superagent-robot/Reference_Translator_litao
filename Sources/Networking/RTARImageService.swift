// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import UIKit

struct RTARTranslationBlock: Sendable, Equatable {
    let rtSourceText: String
    let rtTranslatedText: String
    let rtPoints: [CGPoint]
    let rtLineCount: Int
    let rtPasteImageData: Data?
}

struct RTARTranslationPayload: Sendable {
    let rtBlocks: [RTARTranslationBlock]
    let rtUploadedImage: RTImagePayload
}

struct RTARImageService: Sendable {
    let rtSession: URLSession
    let rtBaseURL: URL

    init(rtSession: URLSession = .shared, rtBaseURL: URL = RTServiceConfiguration.rtBaseURL) {
        self.rtSession = rtSession
        self.rtBaseURL = rtBaseURL
    }

    func rtTranslateForAR(_ rtImage: RTImagePayload, rtTarget: String) async throws -> RTARTranslationPayload {
        guard let rtLanguage = RTLanguageCatalog.rtLanguage(rtCode: rtTarget), let rtTo = rtLanguage.rtBaiduCode else {
            throw RTAppError.rtUnsupportedLanguage(RTLanguageCatalog.rtName(rtCode: rtTarget))
        }
        let rtCredentials = try await RTBaiduClient().rtFetchCredentials()
        let rtBody: [String: Any] = [
            "appid": rtCredentials.rtAppID,
            "from": "auto",
            "to": rtTo,
            "content": rtImage.rtData.base64EncodedString(),
            "paste": 2,
            "view_type": 1,
            "model_type": "nmt",
            "need_intervene": 0
        ]
        var rtRequest = URLRequest(url: URL(string: "https://fanyi-api.baidu.com/ait/api/picture/translate")!)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 60
        rtRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rtRequest.setValue("Bearer \(rtCredentials.rtAccessToken)", forHTTPHeaderField: "Authorization")
        rtRequest.httpBody = try JSONSerialization.data(withJSONObject: rtBody)
        do {
            let (rtData, rtResponse) = try await rtSession.data(for: rtRequest)
            _ = try RTHTTP.rtValidate(rtResponse)
            guard let rtJSON = try JSONSerialization.jsonObject(with: rtData) as? [String: Any] else {
                throw RTAppError.rtServer("AR 翻译响应解析失败")
            }
            let rtErrorCode = Self.rtString(rtJSON["error_code"]) ?? "0"
            if rtErrorCode != "0" {
                throw RTAppError.rtServer(RTBaiduClient.rtErrorMessage(rtErrorCode, Self.rtString(rtJSON["error_msg"])))
            }
            var rtContents = rtJSON["contents"] as? [[String: Any]] ?? []
            if rtContents.isEmpty, let rtDataObject = rtJSON["data"] as? [String: Any] {
                rtContents = (rtDataObject["contents"] as? [[String: Any]]) ?? (rtDataObject["content"] as? [[String: Any]]) ?? []
            }
            guard !rtContents.isEmpty else {
                throw RTAppError.rtServer("未找到可贴合的译文区域")
            }
            var rtBlocks: [RTARTranslationBlock] = []
            for rtContent in rtContents {
                let rtTarget = (Self.rtString(rtContent["dst"]) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rtTarget.isEmpty else { continue }
                let rtPoints = Self.rtPoints(rtContent["points"] ?? rtContent["point"])
                guard rtPoints.count >= 4 else { continue }
                let rtSource = Self.rtString(rtContent["src"]) ?? ""
                let rtLineCount = Self.rtInt(rtContent["line_count"] ?? rtContent["lineCount"]) ?? 1
                let rtPaste = Self.rtPasteData(rtContent["paste_img"] ?? rtContent["pasteImg"])
                rtBlocks.append(RTARTranslationBlock(
                    rtSourceText: rtSource,
                    rtTranslatedText: rtTarget,
                    rtPoints: Array(rtPoints.prefix(4)),
                    rtLineCount: max(rtLineCount, 1),
                    rtPasteImageData: rtPaste
                ))
            }
            guard !rtBlocks.isEmpty else {
                throw RTAppError.rtServer("未找到可贴合的译文区域")
            }
            return RTARTranslationPayload(rtBlocks: rtBlocks, rtUploadedImage: rtImage)
        } catch let rtError as RTAppError {
            throw rtError
        } catch {
            throw RTAppError.rtNetwork
        }
    }

    private static func rtString(_ rtValue: Any?) -> String? {
        if let rtString = rtValue as? String { return rtString }
        if let rtNumber = rtValue as? NSNumber { return rtNumber.stringValue }
        return nil
    }

    private static func rtInt(_ rtValue: Any?) -> Int? {
        if let rtInt = rtValue as? Int { return rtInt }
        if let rtString = rtValue as? String { return Int(rtString) }
        if let rtNumber = rtValue as? NSNumber { return rtNumber.intValue }
        return nil
    }

    private static func rtDouble(_ rtValue: Any?) -> Double? {
        if let rtDouble = rtValue as? Double { return rtDouble }
        if let rtNumber = rtValue as? NSNumber { return rtNumber.doubleValue }
        if let rtString = rtValue as? String { return Double(rtString) }
        return nil
    }

    private static func rtPoints(_ rtValue: Any?) -> [CGPoint] {
        var rtRaw: Any? = rtValue
        if let rtString = rtValue as? String,
           let rtData = rtString.data(using: .utf8),
           let rtParsed = try? JSONSerialization.jsonObject(with: rtData) {
            rtRaw = rtParsed
        }
        guard let rtArray = rtRaw as? [Any] else { return [] }
        var rtPoints: [CGPoint] = []
        for rtItem in rtArray {
            if let rtPair = rtItem as? [Any], rtPair.count >= 2,
               let rtX = rtDouble(rtPair[0]), let rtY = rtDouble(rtPair[1]) {
                rtPoints.append(CGPoint(x: rtX, y: rtY))
            } else if let rtDict = rtItem as? [String: Any],
                      let rtX = rtDouble(rtDict["x"]), let rtY = rtDouble(rtDict["y"]) {
                rtPoints.append(CGPoint(x: rtX, y: rtY))
            }
        }
        return rtPoints
    }

    private static func rtPasteData(_ rtValue: Any?) -> Data? {
        guard var rtText = rtValue as? String, !rtText.isEmpty else { return nil }
        if let rtRange = rtText.range(of: "base64,") {
            rtText = String(rtText[rtRange.upperBound...])
        }
        rtText = rtText.removingPercentEncoding ?? rtText
        return Data(base64Encoded: rtText, options: .ignoreUnknownCharacters)
    }
}

extension RTCameraImageProcessor {
    /// AR 上传图：最长边不超过 1280px，最终体积不超过 512 KiB，最多 16 次压缩尝试。
    static func rtARCompress(rtData: Data) -> RTImagePayload? {
        guard let rtSource = UIImage(data: rtData) else { return nil }
        let rtPixelWidth = rtSource.size.width * rtSource.scale
        let rtPixelHeight = rtSource.size.height * rtSource.scale
        var rtLongest = max(rtPixelWidth, rtPixelHeight)
        var rtScale = rtLongest > 1280 ? 1280 / rtLongest : 1
        var rtQuality: CGFloat = 0.9
        var rtAttempts = 0
        while rtAttempts < 16 {
            rtAttempts += 1
            let rtTarget = CGSize(
                width: max(1, floor(rtPixelWidth * rtScale)),
                height: max(1, floor(rtPixelHeight * rtScale))
            )
            let rtFormat = UIGraphicsImageRendererFormat()
            rtFormat.scale = 1
            rtFormat.opaque = true
            let rtRenderer = UIGraphicsImageRenderer(size: rtTarget, format: rtFormat)
            let rtImage = rtRenderer.image { _ in
                rtSource.draw(in: CGRect(origin: .zero, size: rtTarget))
            }
            guard let rtJPEG = rtImage.jpegData(compressionQuality: rtQuality) else { return nil }
            if rtJPEG.count <= 512 * 1024 {
                return RTImagePayload(rtData: rtJPEG, rtWidth: Int(rtTarget.width), rtHeight: Int(rtTarget.height))
            }
            if rtQuality > 0.1 {
                rtQuality = max(0.1, rtQuality - 0.1)
            } else {
                rtScale *= 0.9
                rtQuality = 0.9
                rtLongest *= 0.9
            }
        }
        return nil
    }
}
