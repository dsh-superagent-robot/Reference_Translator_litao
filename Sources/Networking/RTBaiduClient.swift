// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import UIKit
import CoreImage

struct RTImagePayload: Sendable {
    let rtData: Data
    let rtWidth: Int
    let rtHeight: Int

    var rtPixelSize: CGSize { CGSize(width: rtWidth, height: rtHeight) }
}

struct RTImageTranslationResult: Sendable {
    let rtSourceText: String
    let rtTargetText: String
    let rtSourceCode: String?
    let rtTargetCode: String?
    let rtPasteImageBase64: String?
}

struct RTBaiduCredentials: Sendable {
    let rtAppID: String
    let rtSecretKey: String
    let rtAccessToken: String
}

struct RTBaiduClient: Sendable {
    let rtSession: URLSession
    let rtBaseURL: URL

    init(rtSession: URLSession = .shared, rtBaseURL: URL = RTServiceConfiguration.rtBaseURL) {
        self.rtSession = rtSession
        self.rtBaseURL = rtBaseURL
    }

    private struct RTKeyEnvelope: Decodable {
        struct RTData: Decodable {
            let rtAppID: String
            let rtSecretKey: String
            let rtAccessToken: String
            enum CodingKeys: String, CodingKey {
                case rtAppID = "baidu_translate_appid"
                case rtSecretKey = "baidu_translate_secret_key"
                case rtAccessToken = "baidu_translate_access_token"
            }
        }
        let rtCode: Int
        let rtMsg: String?
        let rtData: RTData?
        enum CodingKeys: String, CodingKey { case rtCode = "code"; case rtMsg = "msg"; case rtData = "data" }
    }

    private struct RTImageResponse: Decodable {
        struct RTData: Decodable {
            let rtFrom: String?
            let rtTo: String?
            let rtSumSource: String?
            let rtSumTarget: String?
            let rtPasteImage: String?
            enum CodingKeys: String, CodingKey {
                case rtFrom = "from"
                case rtTo = "to"
                case rtSumSource = "sumSrc"
                case rtSumTarget = "sumDst"
                case rtPasteImage = "pasteImg"
            }
        }
        let rtErrorCode: String
        let rtErrorMsg: String?
        let rtData: RTData?
        enum CodingKeys: String, CodingKey { case rtErrorCode = "error_code"; case rtErrorMsg = "error_msg"; case rtData = "data" }
    }

    func rtFetchCredentials() async throws -> RTBaiduCredentials {
        let rtGUID = UUID().uuidString.lowercased()
        let rtTimestamp = String(Int(Date().timeIntervalSince1970))
        let rtSign = RTNetworkCrypto.rtMD5(rtGUID + rtTimestamp)
        let rtBody = ["guid": rtGUID, "ts": rtTimestamp, "sign": rtSign]
        let rtURL = rtBaseURL.appendingPathComponent("baidu/security/token")
        var rtRequest = URLRequest(url: rtURL)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 20
        rtRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rtRequest.httpBody = try JSONSerialization.data(withJSONObject: rtBody)
        do {
            let (rtData, rtResponse) = try await rtSession.data(for: rtRequest)
            _ = try RTHTTP.rtValidate(rtResponse)
            guard let rtText = String(data: rtData, encoding: .utf8) else {
                throw RTAppError.rtServer("图片翻译凭证读取失败")
            }
            let rtPlain = try RTNetworkCrypto.rtDecryptAES256(rtText)
            let rtEnvelope = try JSONDecoder().decode(RTKeyEnvelope.self, from: rtPlain)
            guard rtEnvelope.rtCode == 0, let rtPayload = rtEnvelope.rtData,
                  !rtPayload.rtAppID.isEmpty, !rtPayload.rtSecretKey.isEmpty, !rtPayload.rtAccessToken.isEmpty else {
                throw RTAppError.rtServer(rtEnvelope.rtMsg ?? "图片翻译凭证读取失败")
            }
            return RTBaiduCredentials(rtAppID: rtPayload.rtAppID, rtSecretKey: rtPayload.rtSecretKey, rtAccessToken: rtPayload.rtAccessToken)
        } catch let rtError as RTAppError {
            throw rtError
        } catch {
            throw RTAppError.rtNetwork
        }
    }

    func rtTranslateImage(_ rtImage: RTImagePayload, rtTarget: String) async throws -> RTImageTranslationResult {
        guard let rtLanguage = RTLanguageCatalog.rtLanguage(rtCode: rtTarget), let rtTo = rtLanguage.rtBaiduCode else {
            throw RTAppError.rtUnsupportedLanguage(RTLanguageCatalog.rtName(rtCode: rtTarget))
        }
        try RTCameraImageProcessor.rtValidate(rtImage)
        let rtCredentials = try await rtFetchCredentials()
        let rtCUID = "APICUID"
        let rtMAC = "mac"
        let rtSalt = String(UInt64.random(in: 1_000_000_000...9_999_999_999))
        let rtImageMD5 = RTNetworkCrypto.rtMD5(rtImage.rtData)
        let rtSign = RTNetworkCrypto.rtMD5(rtCredentials.rtAppID + rtImageMD5 + rtSalt + rtCUID + rtMAC + rtCredentials.rtSecretKey)

        var rtComponents = URLComponents(string: "https://fanyi-api.baidu.com/api/trans/sdk/picture")!
        rtComponents.queryItems = [
            .init(name: "from", value: "auto"),
            .init(name: "to", value: rtTo),
            .init(name: "appid", value: rtCredentials.rtAppID),
            .init(name: "salt", value: rtSalt),
            .init(name: "cuid", value: rtCUID),
            .init(name: "mac", value: rtMAC),
            .init(name: "version", value: "3"),
            .init(name: "sign", value: rtSign),
            .init(name: "paste", value: "1"),
            .init(name: "needIntervene", value: "0")
        ]
        let rtBoundary = "Boundary-\(UUID().uuidString)"
        var rtBody = Data()
        rtBody.append(Data("--\(rtBoundary)\r\n".utf8))
        rtBody.append(Data("Content-Disposition: form-data; name=\"image\"; filename=\"image.jpg\"\r\n".utf8))
        rtBody.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        rtBody.append(rtImage.rtData)
        rtBody.append(Data("\r\n--\(rtBoundary)--\r\n".utf8))

        guard let rtURL = rtComponents.url else { throw RTAppError.rtServer("图片翻译请求地址异常") }
        var rtRequest = URLRequest(url: rtURL)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 60
        rtRequest.setValue("multipart/form-data; boundary=\(rtBoundary)", forHTTPHeaderField: "Content-Type")
        rtRequest.httpBody = rtBody
        do {
            let (rtData, rtResponse) = try await rtSession.data(for: rtRequest)
            _ = try RTHTTP.rtValidate(rtResponse)
            let rtEnvelope = try JSONDecoder().decode(RTImageResponse.self, from: rtData)
            guard rtEnvelope.rtErrorCode == "0" else {
                throw RTAppError.rtServer(Self.rtErrorMessage(rtEnvelope.rtErrorCode, rtEnvelope.rtErrorMsg))
            }
            guard let rtPayload = rtEnvelope.rtData,
                  let rtSource = rtPayload.rtSumSource, let rtTarget = rtPayload.rtSumTarget,
                  !rtSource.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !rtTarget.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  let rtPaste = rtPayload.rtPasteImage, !rtPaste.isEmpty else {
                throw RTAppError.rtServer("未识别到可翻译的文字")
            }
            return RTImageTranslationResult(
                rtSourceText: rtSource,
                rtTargetText: rtTarget,
                rtSourceCode: rtPayload.rtFrom,
                rtTargetCode: rtPayload.rtTo,
                rtPasteImageBase64: rtPaste
            )
        } catch let rtError as RTAppError {
            throw rtError
        } catch {
            throw RTAppError.rtNetwork
        }
    }

    static func rtErrorMessage(_ rtCode: String, _ rtMessage: String?) -> String {
        switch rtCode {
        case "52001": "请求超时，请稍后重试"
        case "52002": "图片翻译服务暂时不可用，请稍后重试"
        case "52003": "图片翻译服务未授权"
        case "54001": "图片翻译签名校验失败"
        case "54003": "请求过于频繁，请稍后重试"
        case "54004": "图片翻译服务额度不足"
        case "58001": "当前语言方向不支持图片翻译"
        case "69001": "上传的图片数据有误"
        case "69002": "图片识别超时，请重试"
        case "69003": "未识别到图片中的文字"
        case "69004": "识别内容为空，请更换图片"
        case "69005": "图片超过 4MB，请压缩后重试"
        case "69006": "图片尺寸不符合要求"
        case "69007": "图片格式不支持"
        case "69012": "文字贴合参数异常"
        default: rtMessage?.isEmpty == false ? rtMessage! : "图片翻译失败，请重试"
        }
    }
}

enum RTCameraImageProcessor {
    static func rtValidate(_ rtImage: RTImagePayload) throws {
        let rtShort = min(rtImage.rtWidth, rtImage.rtHeight)
        let rtLong = max(rtImage.rtWidth, rtImage.rtHeight)
        guard rtImage.rtData.count <= 4 * 1024 * 1024,
              rtShort >= 30, rtLong <= 4096, rtShort > 0,
              Double(rtLong) / Double(rtShort) <= 3 else {
            throw RTAppError.rtServer("图片需小于 4MB、最短边至少 30px、最长边不超过 4096px 且长宽比不超过 3:1")
        }
    }

    /// 从拍摄/相册图生成满足百度接口约束的 JPEG 数据（最终二进制即签名与上传所用数据）。
    static func rtJPEG(from rtData: Data, rtMaxEdge: CGFloat = 2000, rtQuality: CGFloat = 0.85) -> RTImagePayload? {
        guard let rtSource = UIImage(data: rtData) else { return nil }
        let rtPixelWidth = rtSource.size.width * rtSource.scale
        let rtPixelHeight = rtSource.size.height * rtSource.scale
        let rtLongest = max(rtPixelWidth, rtPixelHeight)
        let rtRatio = rtLongest > rtMaxEdge ? rtMaxEdge / rtLongest : 1
        let rtTargetSize = CGSize(width: max(1, floor(rtPixelWidth * rtRatio)), height: max(1, floor(rtPixelHeight * rtRatio)))
        let rtFormat = UIGraphicsImageRendererFormat()
        rtFormat.scale = 1
        rtFormat.opaque = true
        let rtRenderer = UIGraphicsImageRenderer(size: rtTargetSize, format: rtFormat)
        let rtImage = rtRenderer.image { _ in
            rtSource.draw(in: CGRect(origin: .zero, size: rtTargetSize))
        }
        guard var rtJPEG = rtImage.jpegData(compressionQuality: rtQuality) else { return nil }
        if rtJPEG.count > 4 * 1024 * 1024 {
            rtJPEG = rtImage.jpegData(compressionQuality: 0.5) ?? rtJPEG
        }
        return RTImagePayload(rtData: rtJPEG, rtWidth: Int(rtTargetSize.width), rtHeight: Int(rtTargetSize.height))
    }

    /// 任意四边形透视裁剪：Core Image + CIContext，输出最长边 ≤ 500pt。
    static func rtCropPerspective(
        rtData: Data,
        rtNormalizedPoints: [CGPoint],
        rtMaxEdge: CGFloat = 500
    ) -> RTImagePayload? {
        guard rtNormalizedPoints.count == 4,
              let rtInput = CIImage(data: rtData) else { return nil }
        let rtWidth = rtInput.extent.width
        let rtHeight = rtInput.extent.height
        let rtPoints = rtNormalizedPoints.map {
            CIVector(x: $0.x * rtWidth, y: (1 - $0.y) * rtHeight)
        }
        guard let rtFilter = CIFilter(name: "CIPerspectiveCorrection") else { return nil }
        rtFilter.setValue(rtInput, forKey: kCIInputImageKey)
        rtFilter.setValue(rtPoints[0], forKey: "inputTopLeft")
        rtFilter.setValue(rtPoints[1], forKey: "inputTopRight")
        rtFilter.setValue(rtPoints[2], forKey: "inputBottomRight")
        rtFilter.setValue(rtPoints[3], forKey: "inputBottomLeft")
        guard let rtOutput = rtFilter.outputImage else { return nil }
        let rtExtent = rtOutput.extent.integral
        guard rtExtent.width > 4, rtExtent.height > 4 else { return nil }
        let rtContext = CIContext(options: [.useSoftwareRenderer: false])
        guard let rtCGImage = rtContext.createCGImage(rtOutput, from: rtExtent) else { return nil }
        let rtLong = max(rtExtent.width, rtExtent.height)
        let rtScale = rtLong > rtMaxEdge ? rtMaxEdge / rtLong : 1
        let rtTargetSize = CGSize(width: max(1, floor(rtExtent.width * rtScale)), height: max(1, floor(rtExtent.height * rtScale)))
        let rtFormat = UIGraphicsImageRendererFormat()
        rtFormat.scale = 1
        rtFormat.opaque = true
        let rtRenderer = UIGraphicsImageRenderer(size: rtTargetSize, format: rtFormat)
        let rtCropped = rtRenderer.image { _ in
            UIImage(cgImage: rtCGImage).draw(in: CGRect(origin: .zero, size: rtTargetSize))
        }
        guard let rtJPEG = rtCropped.jpegData(compressionQuality: 0.9) else { return nil }
        return RTImagePayload(rtData: rtJPEG, rtWidth: Int(rtTargetSize.width), rtHeight: Int(rtTargetSize.height))
    }
}
