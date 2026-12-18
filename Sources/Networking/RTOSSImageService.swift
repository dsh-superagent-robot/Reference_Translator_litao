// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import UIKit
import AliyunOSSiOS
import OSLog

struct RTOSSConfiguration: Sendable {
    let rtAccessKeyID: String
    let rtAccessKeySecret: String
    let rtSecurityToken: String
    let rtBucket: String
    let rtEndpoint: String
}

enum RTOSSImageError: Error, LocalizedError {
    case rtUnavailable
    case rtInvalidImage
    case rtTooLarge
    case rtUploadFailed(String)
    case rtPresignFailed

    var errorDescription: String? {
        switch self {
        case .rtUnavailable: "图片上传服务暂不可用"
        case .rtInvalidImage: "图片尺寸不符合要求（宽高需大于 14px，总像素不超过 3600 万）"
        case .rtTooLarge: "图片压缩后仍超过 8MB，请更换图片"
        case .rtUploadFailed(let rtMessage): "图片上传失败：\(rtMessage)"
        case .rtPresignFailed: "图片地址生成失败，请重试"
        }
    }
}

/// OSSTask 由 SDK 内部任务队列驱动，仅在后台线程等待完成，不跨执行器共享其可变状态。
private final class RTOSSTaskBox: @unchecked Sendable {
    let rtTask: OSSTask<AnyObject>
    init(rtTask: OSSTask<AnyObject>) { self.rtTask = rtTask }
}

private let rtOSSLogger = Logger(subsystem: "com.random.applications.unique", category: "oss")

actor RTOSSImageService {
    static let rtShared = RTOSSImageService()

    private var rtCachedConfiguration: (RTOSSConfiguration, Date)?

    func rtUploadImage(_ rtData: Data) async throws -> URL {
        var rtLastError: Error = RTOSSImageError.rtUnavailable
        for _ in 0..<2 {
            do {
                return try await rtPerformUpload(rtData)
            } catch {
                rtLastError = error
                rtOSSLogger.error("upload attempt failed: \(String(describing: error), privacy: .public)")
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        throw rtLastError
    }

    private func rtPerformUpload(_ rtData: Data) async throws -> URL {
        let rtConfiguration = try await rtSTSConfiguration()
        let rtProvider = OSSStsTokenCredentialProvider(
            accessKeyId: rtConfiguration.rtAccessKeyID,
            secretKeyId: rtConfiguration.rtAccessKeySecret,
            securityToken: rtConfiguration.rtSecurityToken
        )
        let rtEndpoint = rtConfiguration.rtEndpoint.hasPrefix("http")
            ? rtConfiguration.rtEndpoint
            : "https://\(rtConfiguration.rtEndpoint)"
        let rtClient = OSSClient(endpoint: rtEndpoint, credentialProvider: rtProvider)
        let rtObjectKey = "uploads/\(RTNetworkCrypto.rtMD5(rtData)).jpg"
        let rtRequest = OSSPutObjectRequest()
        rtRequest.bucketName = rtConfiguration.rtBucket
        rtRequest.objectKey = rtObjectKey
        rtRequest.uploadingData = rtData
        rtRequest.contentType = "image/jpeg"
        let rtPutTask = rtClient.putObject(rtRequest)
        let rtPutBox = RTOSSTaskBox(rtTask: rtPutTask)
        try await rtWaitForTask(rtPutBox)
        if let rtError = rtPutTask.error {
            throw RTOSSImageError.rtUploadFailed(rtError.localizedDescription)
        }
        let rtPresignTask = rtClient.presignConstrainURL(
            withBucketName: rtConfiguration.rtBucket,
            withObjectKey: rtObjectKey,
            withExpirationInterval: 3600
        )
        let rtPresignBox = RTOSSTaskBox(rtTask: rtPresignTask)
        try await rtWaitForTask(rtPresignBox)
        if let rtError = rtPresignTask.error {
            throw RTOSSImageError.rtUploadFailed(rtError.localizedDescription)
        }
        let rtURLString: String?
        if let rtResult = rtPresignTask.result as? URL {
            rtURLString = rtResult.absoluteString
        } else if let rtResult = rtPresignTask.result as? String {
            rtURLString = rtResult
        } else {
            rtURLString = nil
        }
        let rtURL = rtURLString.flatMap(URL.init(string:))
        guard let rtURL else { throw RTOSSImageError.rtPresignFailed }
        return rtURL
    }

    private func rtWaitForTask(_ rtBox: RTOSSTaskBox) async throws {
        // 轮询而不是阻塞等待，避免 OSS 网络异常时无限挂起。
        for _ in 0..<80 {
            if rtBox.rtTask.isCompleted { return }
            try await Task.sleep(nanoseconds: 500_000_000)
        }
        throw RTOSSImageError.rtUploadFailed("上传超时，请重试")
    }

    private func rtSTSConfiguration() async throws -> RTOSSConfiguration {
        if let rtCachedConfiguration,
           Date().timeIntervalSince(rtCachedConfiguration.1) < 300 {
            return rtCachedConfiguration.0
        }
        let rtGUID = UUID().uuidString.lowercased()
        let rtTimestamp = String(Int(Date().timeIntervalSince1970 * 1000))
        let rtSign = RTNetworkCrypto.rtMD5(rtGUID + rtTimestamp + "O6CaXkLB")
        let rtURL = URL(string: "http://\(RTServiceConfiguration.rtHost):8097/aliyun/security/token")!
        var rtRequest = URLRequest(url: rtURL)
        rtRequest.httpMethod = "POST"
        rtRequest.timeoutInterval = 20
        rtRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        rtRequest.httpBody = try JSONSerialization.data(withJSONObject: [
            "guid": rtGUID, "ts": rtTimestamp, "sign": rtSign
        ])
        do {
            let (rtData, rtResponse) = try await URLSession.shared.data(for: rtRequest)
            _ = try RTHTTP.rtValidate(rtResponse)
            let rtJSONData: Data
            if let rtText = String(data: rtData, encoding: .utf8),
               let rtDecoded = Data(base64Encoded: rtText.trimmingCharacters(in: .whitespacesAndNewlines)) {
                rtJSONData = rtDecoded
            } else {
                rtJSONData = rtData
            }
            let rtEnvelope = try JSONDecoder().decode(RTSTSEnvelope.self, from: rtJSONData)
            guard rtEnvelope.rtCode == 0, let rtPayload = rtEnvelope.rtData,
                  !rtPayload.rtAccessKeyID.isEmpty, !rtPayload.rtAccessKeySecret.isEmpty,
                  !rtPayload.rtSecurityToken.isEmpty, !rtPayload.rtBucket.isEmpty,
                  !rtPayload.rtEndpoint.isEmpty else {
                throw RTOSSImageError.rtUnavailable
            }
            let rtConfiguration = RTOSSConfiguration(
                rtAccessKeyID: rtPayload.rtAccessKeyID,
                rtAccessKeySecret: rtPayload.rtAccessKeySecret,
                rtSecurityToken: rtPayload.rtSecurityToken,
                rtBucket: rtPayload.rtBucket,
                rtEndpoint: rtPayload.rtEndpoint
            )
            rtCachedConfiguration = (rtConfiguration, Date())
            return rtConfiguration
        } catch let rtError as RTAppError {
            rtOSSLogger.error("STS failed: \(String(describing: rtError), privacy: .public)")
            throw rtError
        } catch {
            rtOSSLogger.error("STS failed: \(String(describing: error), privacy: .public)")
            throw RTOSSImageError.rtUnavailable
        }
    }

    private struct RTSTSEnvelope: Decodable {
        struct RTPayload: Decodable {
            let rtAccessKeyID: String
            let rtAccessKeySecret: String
            let rtBucket: String
            let rtEndpoint: String
            let rtSecurityToken: String

            enum CodingKeys: String, CodingKey {
                case rtAccessKeyID = "AccessKeyId"
                case rtAccessKeySecret = "AccessKeySecret"
                case rtBucket = "BucketName"
                case rtEndpoint = "Endpoint"
                case rtSecurityToken = "SecurityToken"
            }
        }
        let rtCode: Int
        let rtMsg: String?
        let rtData: RTPayload?
        enum CodingKeys: String, CodingKey { case rtCode = "code"; case rtMsg = "msg"; case rtData = "data" }
    }
}

enum RTImageCompression {
    /// 图文问答压缩：最长边 2048，单图 ≤ 8 MiB；宽高 > 14px，总像素 ≤ 3600 万。
    static func rtPrepareForChat(_ rtData: Data) -> Data? {
        guard let rtSource = UIImage(data: rtData) else { return nil }
        let rtPixelWidth = rtSource.size.width * rtSource.scale
        let rtPixelHeight = rtSource.size.height * rtSource.scale
        guard rtPixelWidth > 14, rtPixelHeight > 14, rtPixelWidth * rtPixelHeight <= 36_000_000 else {
            return nil
        }
        let rtLongest = max(rtPixelWidth, rtPixelHeight)
        let rtScale = rtLongest > 2048 ? 2048 / rtLongest : 1
        let rtTarget = CGSize(
            width: max(15, floor(rtPixelWidth * rtScale)),
            height: max(15, floor(rtPixelHeight * rtScale))
        )
        let rtFormat = UIGraphicsImageRendererFormat()
        rtFormat.scale = 1
        rtFormat.opaque = true
        let rtRenderer = UIGraphicsImageRenderer(size: rtTarget, format: rtFormat)
        let rtImage = rtRenderer.image { _ in
            rtSource.draw(in: CGRect(origin: .zero, size: rtTarget))
        }
        var rtQuality: CGFloat = 0.85
        var rtResult = rtImage.jpegData(compressionQuality: rtQuality)
        while let rtCurrent = rtResult, rtCurrent.count > 8 * 1024 * 1024, rtQuality > 0.3 {
            rtQuality -= 0.1
            rtResult = rtImage.jpegData(compressionQuality: rtQuality)
        }
        guard let rtFinal = rtResult, rtFinal.count <= 10 * 1024 * 1024 else { return nil }
        return rtFinal
    }
}
