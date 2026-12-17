// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import CryptoKit
import CryptoSwift
import Security

enum RTNetworkCrypto {
    static func rtMD5(_ rtText: String) -> String {
        let rtDigest = Insecure.MD5.hash(data: Data(rtText.utf8))
        return rtDigest.map { String(format: "%02x", $0) }.joined()
    }

    static func rtMD5(_ rtData: Data) -> String {
        let rtDigest = Insecure.MD5.hash(data: rtData)
        return rtDigest.map { String(format: "%02x", $0) }.joined()
    }

    /// 第三方配置/Baidu Key：前 32 字符为 AES-256 密钥，IV 取密钥前 16 字节，PKCS#7。
    static func rtDecryptAES256(_ rtResponse: String) throws -> Data {
        let rtText = rtResponse.trimmingCharacters(in: .whitespacesAndNewlines)
        guard rtText.count > 32 else { throw RTAppError.rtServer("响应解密失败") }
        let rtSplit = rtText.index(rtText.startIndex, offsetBy: 32)
        let rtKey = Data(rtText[..<rtSplit].utf8)
        let rtCipherText = String(rtText[rtSplit...])
        guard rtKey.count == 32,
              let rtCipher = Data(base64Encoded: rtCipherText, options: .ignoreUnknownCharacters) else {
            throw RTAppError.rtServer("响应解密失败")
        }
        do {
            let rtAES = try AES(key: Array(rtKey), blockMode: CBC(iv: Array(rtKey.prefix(16))), padding: .pkcs7)
            let rtPlain = try rtAES.decrypt(Array(rtCipher))
            return Data(rtPlain)
        } catch {
            throw RTAppError.rtServer("响应解密失败")
        }
    }

    /// 8110 接口：前 16 字符同时作为 AES-128 Key 与 IV，PKCS#7。
    static func rtDecryptAES128(_ rtResponse: String) throws -> Data {
        let rtText = rtResponse.trimmingCharacters(in: .whitespacesAndNewlines)
        guard rtText.count > 16 else { throw RTAppError.rtServer("响应解密失败") }
        let rtSplit = rtText.index(rtText.startIndex, offsetBy: 16)
        let rtKey = Data(rtText[..<rtSplit].utf8)
        let rtCipherText = String(rtText[rtSplit...])
        guard rtKey.count == 16,
              let rtCipher = Data(base64Encoded: rtCipherText, options: .ignoreUnknownCharacters) else {
            throw RTAppError.rtServer("响应解密失败")
        }
        do {
            let rtAES = try AES(key: Array(rtKey), blockMode: CBC(iv: Array(rtKey)), padding: .pkcs7)
            let rtPlain = try rtAES.decrypt(Array(rtCipher))
            return Data(rtPlain)
        } catch {
            throw RTAppError.rtServer("响应解密失败")
        }
    }
}

enum RTKeychain {
    private static let rtService = "com.random.applications.unique.guid"
    private static let rtAccount = "device-guid"

    static func rtDeviceGUID() -> String {
        if let rtExisting = rtRead() { return rtExisting }
        let rtNew = UUID().uuidString.lowercased()
        rtWrite(rtNew)
        return rtNew
    }

    private static func rtRead() -> String? {
        var rtQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: rtService,
            kSecAttrAccount as String: rtAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var rtResult: AnyObject?
        rtQuery[kSecReturnData as String] = true
        let rtStatus = SecItemCopyMatching(rtQuery as CFDictionary, &rtResult)
        guard rtStatus == errSecSuccess, let rtData = rtResult as? Data else { return nil }
        return String(data: rtData, encoding: .utf8)
    }

    private static func rtWrite(_ rtValue: String) {
        let rtQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: rtService,
            kSecAttrAccount as String: rtAccount
        ]
        SecItemDelete(rtQuery as CFDictionary)
        var rtAttributes = rtQuery
        rtAttributes[kSecValueData as String] = Data(rtValue.utf8)
        rtAttributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(rtAttributes as CFDictionary, nil)
    }
}

enum RTHTTP {
    static func rtUTCDate() -> String {
        let rtFormatter = ISO8601DateFormatter()
        return rtFormatter.string(from: Date())
    }

    static func rtDecodeBase64JSON<T: Decodable>(_ rtType: T.Type, rtData: Data) throws -> T {
        guard let rtText = String(data: rtData, encoding: .utf8) else {
            throw RTAppError.rtServer("响应格式异常")
        }
        let rtTrimmed = rtText.trimmingCharacters(in: .whitespacesAndNewlines)
        let rtJSONData: Data
        if rtTrimmed.hasPrefix("{") || rtTrimmed.hasPrefix("[") {
            rtJSONData = Data(rtTrimmed.utf8)
        } else if let rtDecoded = Data(base64Encoded: rtTrimmed, options: .ignoreUnknownCharacters) {
            rtJSONData = rtDecoded
        } else {
            throw RTAppError.rtServer("响应解析失败")
        }
        do {
            return try JSONDecoder().decode(rtType, from: rtJSONData)
        } catch {
            throw RTAppError.rtServer("响应解析失败")
        }
    }

    static func rtValidate(_ rtResponse: URLResponse) throws -> HTTPURLResponse {
        guard let rtHTTP = rtResponse as? HTTPURLResponse else {
            throw RTAppError.rtNetwork
        }
        guard (200...299).contains(rtHTTP.statusCode) else {
            throw RTAppError.rtServer("服务暂时不可用（\(rtHTTP.statusCode)）")
        }
        return rtHTTP
    }
}
