// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

struct RTLanguage: Identifiable, Hashable, Sendable {
    let rtCode: String
    let rtName: String
    let rtEnglishName: String
    let rtFlag: String
    let rtVolcanoCode: String?
    let rtBaiduCode: String?
    let rtMLKitCode: String?
    let rtIsRightToLeft: Bool

    var id: String { rtCode }

    init(
        rtCode: String,
        rtName: String,
        rtEnglishName: String,
        rtFlag: String,
        rtVolcanoCode: String? = nil,
        rtBaiduCode: String? = nil,
        rtMLKitCode: String? = nil,
        rtIsRightToLeft: Bool = false
    ) {
        self.rtCode = rtCode
        self.rtName = rtName
        self.rtEnglishName = rtEnglishName
        self.rtFlag = rtFlag
        self.rtVolcanoCode = rtVolcanoCode ?? rtCode
        self.rtBaiduCode = rtBaiduCode
        self.rtMLKitCode = rtMLKitCode ?? rtCode
        self.rtIsRightToLeft = rtIsRightToLeft
    }
}

enum RTLanguageCatalog {
    static let rtAutoCode = "auto"

    /// 火山引擎文本翻译文档列明的 36 种语言；同时维护百度图片翻译与 ML Kit 需要的独立码表。
    static let rtAll: [RTLanguage] = [
        .init(rtCode: "en", rtName: "英语", rtEnglishName: "English", rtFlag: "🇬🇧", rtBaiduCode: "en", rtMLKitCode: "en"),
        .init(rtCode: "zh", rtName: "简体中文", rtEnglishName: "Chinese (Simplified)", rtFlag: "🇨🇳", rtBaiduCode: "zh", rtMLKitCode: "zh"),
        .init(rtCode: "zh-Hant", rtName: "繁体中文", rtEnglishName: "Chinese (Traditional)", rtFlag: "🇭🇰", rtBaiduCode: "cht", rtMLKitCode: "zh-Hant"),
        .init(rtCode: "ja", rtName: "日语", rtEnglishName: "Japanese", rtFlag: "🇯🇵", rtBaiduCode: "jp", rtMLKitCode: "ja"),
        .init(rtCode: "ko", rtName: "韩语", rtEnglishName: "Korean", rtFlag: "🇰🇷", rtBaiduCode: "kor", rtMLKitCode: "ko"),
        .init(rtCode: "fr", rtName: "法语", rtEnglishName: "French", rtFlag: "🇫🇷", rtBaiduCode: "fra", rtMLKitCode: "fr"),
        .init(rtCode: "de", rtName: "德语", rtEnglishName: "German", rtFlag: "🇩🇪", rtBaiduCode: "de", rtMLKitCode: "de"),
        .init(rtCode: "es", rtName: "西班牙语", rtEnglishName: "Spanish", rtFlag: "🇪🇸", rtBaiduCode: "spa", rtMLKitCode: "es"),
        .init(rtCode: "ru", rtName: "俄语", rtEnglishName: "Russian", rtFlag: "🇷🇺", rtBaiduCode: "ru", rtMLKitCode: "ru", rtIsRightToLeft: false),
        .init(rtCode: "ar", rtName: "阿拉伯语", rtEnglishName: "Arabic", rtFlag: "🇸🇦", rtBaiduCode: "ara", rtMLKitCode: "ar", rtIsRightToLeft: true),
        .init(rtCode: "pt", rtName: "葡萄牙语", rtEnglishName: "Portuguese", rtFlag: "🇵🇹", rtBaiduCode: "pt", rtMLKitCode: "pt"),
        .init(rtCode: "it", rtName: "意大利语", rtEnglishName: "Italian", rtFlag: "🇮🇹", rtBaiduCode: "it", rtMLKitCode: "it"),
        .init(rtCode: "nl", rtName: "荷兰语", rtEnglishName: "Dutch", rtFlag: "🇳🇱", rtBaiduCode: "nl", rtMLKitCode: "nl"),
        .init(rtCode: "pl", rtName: "波兰语", rtEnglishName: "Polish", rtFlag: "🇵🇱", rtBaiduCode: "pl", rtMLKitCode: "pl"),
        .init(rtCode: "da", rtName: "丹麦语", rtEnglishName: "Danish", rtFlag: "🇩🇰", rtBaiduCode: "dan", rtMLKitCode: "da"),
        .init(rtCode: "fi", rtName: "芬兰语", rtEnglishName: "Finnish", rtFlag: "🇫🇮", rtMLKitCode: "fi"),
        .init(rtCode: "cs", rtName: "捷克语", rtEnglishName: "Czech", rtFlag: "🇨🇿", rtMLKitCode: "cs"),
        .init(rtCode: "ro", rtName: "罗马尼亚语", rtEnglishName: "Romanian", rtFlag: "🇷🇴", rtBaiduCode: "rom", rtMLKitCode: "ro"),
        .init(rtCode: "ms", rtName: "马来语", rtEnglishName: "Malay", rtFlag: "🇲🇾", rtBaiduCode: "may", rtMLKitCode: "ms"),
        .init(rtCode: "th", rtName: "泰语", rtEnglishName: "Thai", rtFlag: "🇹🇭", rtBaiduCode: "th", rtMLKitCode: "th"),
        .init(rtCode: "nb", rtName: "挪威语", rtEnglishName: "Norwegian", rtFlag: "🇳🇴", rtMLKitCode: "no"),
        .init(rtCode: "sv", rtName: "瑞典语", rtEnglishName: "Swedish", rtFlag: "🇸🇪", rtBaiduCode: "swe", rtMLKitCode: "sv"),
        .init(rtCode: "vi", rtName: "越南语", rtEnglishName: "Vietnamese", rtFlag: "🇻🇳", rtBaiduCode: "vie", rtMLKitCode: "vi"),
        .init(rtCode: "hi", rtName: "印地语", rtEnglishName: "Hindi", rtFlag: "🇮🇳", rtBaiduCode: "hi", rtMLKitCode: "hi"),
        .init(rtCode: "id", rtName: "印尼语", rtEnglishName: "Indonesian", rtFlag: "🇮🇩", rtBaiduCode: "id", rtMLKitCode: "id"),
        .init(rtCode: "tr", rtName: "土耳其语", rtEnglishName: "Turkish", rtFlag: "🇹🇷", rtBaiduCode: "tr", rtMLKitCode: "tr"),
        .init(rtCode: "el", rtName: "希腊语", rtEnglishName: "Greek", rtFlag: "🇬🇷", rtBaiduCode: "el", rtMLKitCode: "el"),
        .init(rtCode: "hu", rtName: "匈牙利语", rtEnglishName: "Hungarian", rtFlag: "🇭🇺", rtBaiduCode: "hu", rtMLKitCode: "hu"),
        .init(rtCode: "hr", rtName: "克罗地亚语", rtEnglishName: "Croatian", rtFlag: "🇭🇷", rtMLKitCode: "hr"),
        .init(rtCode: "uk", rtName: "乌克兰语", rtEnglishName: "Ukrainian", rtFlag: "🇺🇦", rtMLKitCode: "uk"),
        .init(rtCode: "bg", rtName: "保加利亚语", rtEnglishName: "Bulgarian", rtFlag: "🇧🇬", rtMLKitCode: "bg"),
        .init(rtCode: "ca", rtName: "加泰罗尼亚语", rtEnglishName: "Catalan", rtFlag: "🇪🇸", rtMLKitCode: "ca"),
        .init(rtCode: "sk", rtName: "斯洛伐克语", rtEnglishName: "Slovak", rtFlag: "🇸🇰", rtMLKitCode: "sk"),
        .init(rtCode: "sl", rtName: "斯洛文尼亚语", rtEnglishName: "Slovenian", rtFlag: "🇸🇮", rtMLKitCode: "sl"),
        .init(rtCode: "ta", rtName: "泰米尔语", rtEnglishName: "Tamil", rtFlag: "🇮🇳", rtMLKitCode: "ta"),
        .init(rtCode: "he", rtName: "希伯来语", rtEnglishName: "Hebrew", rtFlag: "🇮🇱", rtMLKitCode: "he", rtIsRightToLeft: true)
    ]

    static let rtAuto = RTLanguage(
        rtCode: rtAutoCode,
        rtName: "自动检测",
        rtEnglishName: "Auto detect",
        rtFlag: "✨",
        rtVolcanoCode: nil,
        rtBaiduCode: "auto",
        rtMLKitCode: nil
    )

    static func rtLanguage(rtCode: String) -> RTLanguage? {
        if rtCode == rtAutoCode { return rtAuto }
        return rtAll.first { $0.rtCode == rtCode }
    }

    static func rtName(rtCode: String) -> String {
        rtLanguage(rtCode: rtCode)?.rtName ?? rtCode
    }

    static var rtPopular: [RTLanguage] {
        rtAll.filter { ["en", "zh", "ja", "ko", "fr", "de", "es", "ru", "ar", "pt"].contains($0.rtCode) }
    }

    static var rtChineseName: String { "简体中文" }
}

enum RTTranslationModel: String, CaseIterable, Codable, Sendable {
    case rtVolcano
    case rtDeepSeek
    case rtDoubao

    var rtTitle: String {
        switch self {
        case .rtVolcano: "默认翻译"
        case .rtDeepSeek: "DeepSeek"
        case .rtDoubao: "豆包"
        }
    }

    var rtSubtitle: String {
        switch self {
        case .rtVolcano: "火山引擎文本翻译"
        case .rtDeepSeek: "AI 翻译模型，适合长句润色"
        case .rtDoubao: "AI 翻译模型，中文表现优秀"
        }
    }

    var rtIsPremium: Bool {
        switch self {
        case .rtVolcano: false
        case .rtDeepSeek, .rtDoubao: true
        }
    }

    var rtAIModelValue: String? {
        switch self {
        case .rtVolcano: nil
        case .rtDeepSeek: "deepseek1"
        case .rtDoubao: "doubao"
        }
    }
}
