import Foundation

// MARK: - 语言模型

struct AirLanguage: Identifiable, Codable, Hashable {
    let code: String
    let displayName: String
    let englishName: String
    let flag: String
    let googleCode: String?
    let microsoftCode: String?
    let isLatinScript: Bool
    let nativeName: String

    var id: String { code }

    var isAuto: Bool { code == AirLanguage.autoCode }

    static let autoCode = "auto"

    static let auto = AirLanguage(code: autoCode,
                                  displayName: "自动检测",
                                  englishName: "Auto Detect",
                                  flag: "🌐",
                                  googleCode: nil,
                                  microsoftCode: nil,
                                  isLatinScript: false,
                                  nativeName: "Auto")

    /// 新应用支持的语言集合（由项目方裁剪）。两端语言码表分别维护。
    static let all: [AirLanguage] = [
        AirLanguage(code: "zh-Hans", displayName: "简体中文", englishName: "Chinese (Simplified)", flag: "🇨🇳",
                    googleCode: "zh-CN", microsoftCode: "zh-Hans", isLatinScript: false, nativeName: "简体中文"),
        AirLanguage(code: "zh-Hant", displayName: "繁体中文", englishName: "Chinese (Traditional)", flag: "🇭🇰",
                    googleCode: "zh-TW", microsoftCode: "zh-Hant", isLatinScript: false, nativeName: "繁體中文"),
        AirLanguage(code: "en", displayName: "英语", englishName: "English", flag: "🇬🇧",
                    googleCode: "en", microsoftCode: "en", isLatinScript: true, nativeName: "English"),
        AirLanguage(code: "es", displayName: "西班牙语", englishName: "Spanish", flag: "🇪🇸",
                    googleCode: "es", microsoftCode: "es", isLatinScript: true, nativeName: "Español"),
        AirLanguage(code: "fr", displayName: "法语", englishName: "French", flag: "🇫🇷",
                    googleCode: "fr", microsoftCode: "fr", isLatinScript: true, nativeName: "Français"),
        AirLanguage(code: "de", displayName: "德语", englishName: "German", flag: "🇩🇪",
                    googleCode: "de", microsoftCode: "de", isLatinScript: true, nativeName: "Deutsch"),
        AirLanguage(code: "ja", displayName: "日语", englishName: "Japanese", flag: "🇯🇵",
                    googleCode: "ja", microsoftCode: "ja", isLatinScript: false, nativeName: "日本語"),
        AirLanguage(code: "ko", displayName: "韩语", englishName: "Korean", flag: "🇰🇷",
                    googleCode: "ko", microsoftCode: "ko", isLatinScript: false, nativeName: "한국어"),
        AirLanguage(code: "ru", displayName: "俄语", englishName: "Russian", flag: "🇷🇺",
                    googleCode: "ru", microsoftCode: "ru", isLatinScript: false, nativeName: "Русский"),
        AirLanguage(code: "pt", displayName: "葡萄牙语", englishName: "Portuguese", flag: "🇵🇹",
                    googleCode: "pt", microsoftCode: "pt", isLatinScript: true, nativeName: "Português"),
        AirLanguage(code: "it", displayName: "意大利语", englishName: "Italian", flag: "🇮🇹",
                    googleCode: "it", microsoftCode: "it", isLatinScript: true, nativeName: "Italiano"),
        AirLanguage(code: "ar", displayName: "阿拉伯语", englishName: "Arabic", flag: "🇸🇦",
                    googleCode: "ar", microsoftCode: "ar", isLatinScript: false, nativeName: "العربية"),
        AirLanguage(code: "hi", displayName: "印地语", englishName: "Hindi", flag: "🇮🇳",
                    googleCode: "hi", microsoftCode: "hi", isLatinScript: false, nativeName: "हिन्दी"),
        AirLanguage(code: "th", displayName: "泰语", englishName: "Thai", flag: "🇹🇭",
                    googleCode: "th", microsoftCode: "th", isLatinScript: false, nativeName: "ไทย"),
        AirLanguage(code: "vi", displayName: "越南语", englishName: "Vietnamese", flag: "🇻🇳",
                    googleCode: "vi", microsoftCode: "vi", isLatinScript: true, nativeName: "Tiếng Việt"),
        AirLanguage(code: "id", displayName: "印尼语", englishName: "Indonesian", flag: "🇮🇩",
                    googleCode: "id", microsoftCode: "id", isLatinScript: true, nativeName: "Bahasa Indonesia"),
        AirLanguage(code: "ms", displayName: "马来语", englishName: "Malay", flag: "🇲🇾",
                    googleCode: "ms", microsoftCode: "ms", isLatinScript: true, nativeName: "Bahasa Melayu"),
        AirLanguage(code: "tr", displayName: "土耳其语", englishName: "Turkish", flag: "🇹🇷",
                    googleCode: "tr", microsoftCode: "tr", isLatinScript: true, nativeName: "Türkçe"),
        AirLanguage(code: "nl", displayName: "荷兰语", englishName: "Dutch", flag: "🇳🇱",
                    googleCode: "nl", microsoftCode: "nl", isLatinScript: true, nativeName: "Nederlands"),
        AirLanguage(code: "pl", displayName: "波兰语", englishName: "Polish", flag: "🇵🇱",
                    googleCode: "pl", microsoftCode: "pl", isLatinScript: true, nativeName: "Polski"),
        AirLanguage(code: "sv", displayName: "瑞典语", englishName: "Swedish", flag: "🇸🇪",
                    googleCode: "sv", microsoftCode: "sv", isLatinScript: true, nativeName: "Svenska"),
        AirLanguage(code: "da", displayName: "丹麦语", englishName: "Danish", flag: "🇩🇰",
                    googleCode: "da", microsoftCode: "da", isLatinScript: true, nativeName: "Dansk"),
        AirLanguage(code: "nb", displayName: "挪威语", englishName: "Norwegian", flag: "🇳🇴",
                    googleCode: "no", microsoftCode: "nb", isLatinScript: true, nativeName: "Norsk"),
        AirLanguage(code: "fi", displayName: "芬兰语", englishName: "Finnish", flag: "🇫🇮",
                    googleCode: "fi", microsoftCode: "fi", isLatinScript: true, nativeName: "Suomi"),
        AirLanguage(code: "cs", displayName: "捷克语", englishName: "Czech", flag: "🇨🇿",
                    googleCode: "cs", microsoftCode: "cs", isLatinScript: true, nativeName: "Čeština"),
        AirLanguage(code: "el", displayName: "希腊语", englishName: "Greek", flag: "🇬🇷",
                    googleCode: "el", microsoftCode: "el", isLatinScript: false, nativeName: "Ελληνικά"),
        AirLanguage(code: "he", displayName: "希伯来语", englishName: "Hebrew", flag: "🇮🇱",
                    googleCode: "iw", microsoftCode: "he", isLatinScript: false, nativeName: "עברית"),
        AirLanguage(code: "uk", displayName: "乌克兰语", englishName: "Ukrainian", flag: "🇺🇦",
                    googleCode: "uk", microsoftCode: "uk", isLatinScript: false, nativeName: "Українська"),
        AirLanguage(code: "ro", displayName: "罗马尼亚语", englishName: "Romanian", flag: "🇷🇴",
                    googleCode: "ro", microsoftCode: "ro", isLatinScript: true, nativeName: "Română"),
        AirLanguage(code: "hu", displayName: "匈牙利语", englishName: "Hungarian", flag: "🇭🇺",
                    googleCode: "hu", microsoftCode: "hu", isLatinScript: true, nativeName: "Magyar"),
        AirLanguage(code: "fa", displayName: "波斯语", englishName: "Persian", flag: "🇮🇷",
                    googleCode: "fa", microsoftCode: "fa", isLatinScript: false, nativeName: "فارسی"),
        AirLanguage(code: "ur", displayName: "乌尔都语", englishName: "Urdu", flag: "🇵🇰",
                    googleCode: "ur", microsoftCode: "ur", isLatinScript: false, nativeName: "اردو"),
        AirLanguage(code: "bn", displayName: "孟加拉语", englishName: "Bengali", flag: "🇧🇩",
                    googleCode: "bn", microsoftCode: "bn", isLatinScript: false, nativeName: "বাংলা"),
        AirLanguage(code: "ta", displayName: "泰米尔语", englishName: "Tamil", flag: "🇱🇰",
                    googleCode: "ta", microsoftCode: "ta", isLatinScript: false, nativeName: "தமிழ்"),
        AirLanguage(code: "sw", displayName: "斯瓦希里语", englishName: "Swahili", flag: "🇰🇪",
                    googleCode: "sw", microsoftCode: "sw", isLatinScript: true, nativeName: "Kiswahili"),
        AirLanguage(code: "ca", displayName: "加泰罗尼亚语", englishName: "Catalan", flag: "🏴",
                    googleCode: "ca", microsoftCode: "ca", isLatinScript: true, nativeName: "Català"),
        AirLanguage(code: "sr", displayName: "塞尔维亚语", englishName: "Serbian", flag: "🇷🇸",
                    googleCode: "sr", microsoftCode: "sr-Cyrl", isLatinScript: false, nativeName: "Српски"),
        AirLanguage(code: "hr", displayName: "克罗地亚语", englishName: "Croatian", flag: "🇭🇷",
                    googleCode: "hr", microsoftCode: "hr", isLatinScript: true, nativeName: "Hrvatski"),
        AirLanguage(code: "sk", displayName: "斯洛伐克语", englishName: "Slovak", flag: "🇸🇰",
                    googleCode: "sk", microsoftCode: "sk", isLatinScript: true, nativeName: "Slovenčina"),
        AirLanguage(code: "bg", displayName: "保加利亚语", englishName: "Bulgarian", flag: "🇧🇬",
                    googleCode: "bg", microsoftCode: "bg", isLatinScript: false, nativeName: "Български"),
        AirLanguage(code: "lt", displayName: "立陶宛语", englishName: "Lithuanian", flag: "🇱🇹",
                    googleCode: "lt", microsoftCode: "lt", isLatinScript: true, nativeName: "Lietuvių"),
        AirLanguage(code: "lv", displayName: "拉脱维亚语", englishName: "Latvian", flag: "🇱🇻",
                    googleCode: "lv", microsoftCode: "lv", isLatinScript: true, nativeName: "Latviešu"),
        AirLanguage(code: "et", displayName: "爱沙尼亚语", englishName: "Estonian", flag: "🇪🇪",
                    googleCode: "et", microsoftCode: "et", isLatinScript: true, nativeName: "Eesti"),
        AirLanguage(code: "sl", displayName: "斯洛文尼亚语", englishName: "Slovenian", flag: "🇸🇮",
                    googleCode: "sl", microsoftCode: "sl", isLatinScript: true, nativeName: "Slovenščina"),
        AirLanguage(code: "is", displayName: "冰岛语", englishName: "Icelandic", flag: "🇮🇸",
                    googleCode: "is", microsoftCode: "is", isLatinScript: true, nativeName: "Íslenska"),
        AirLanguage(code: "af", displayName: "南非荷兰语", englishName: "Afrikaans", flag: "🇿🇦",
                    googleCode: "af", microsoftCode: "af", isLatinScript: true, nativeName: "Afrikaans"),
        AirLanguage(code: "am", displayName: "阿姆哈拉语", englishName: "Amharic", flag: "🇪🇹",
                    googleCode: "am", microsoftCode: "am", isLatinScript: false, nativeName: "አማርኛ"),
        AirLanguage(code: "ne", displayName: "尼泊尔语", englishName: "Nepali", flag: "🇳🇵",
                    googleCode: "ne", microsoftCode: "ne", isLatinScript: false, nativeName: "नेपाली"),
        AirLanguage(code: "si", displayName: "僧伽罗语", englishName: "Sinhala", flag: "🇱🇰",
                    googleCode: "si", microsoftCode: "si", isLatinScript: false, nativeName: "සිංහල"),
        AirLanguage(code: "km", displayName: "高棉语", englishName: "Khmer", flag: "🇰🇭",
                    googleCode: "km", microsoftCode: "km", isLatinScript: false, nativeName: "ខ្មែរ"),
        AirLanguage(code: "lo", displayName: "老挝语", englishName: "Lao", flag: "🇱🇦",
                    googleCode: "lo", microsoftCode: "lo", isLatinScript: false, nativeName: "ລາວ"),
        AirLanguage(code: "my", displayName: "缅甸语", englishName: "Burmese", flag: "🇲🇲",
                    googleCode: "my", microsoftCode: "my", isLatinScript: false, nativeName: "မြန်မာ"),
        AirLanguage(code: "mn", displayName: "蒙古语", englishName: "Mongolian", flag: "🇲🇳",
                    googleCode: "mn", microsoftCode: "mn", isLatinScript: false, nativeName: "Монгол"),
        AirLanguage(code: "ka", displayName: "格鲁吉亚语", englishName: "Georgian", flag: "🇬🇪",
                    googleCode: "ka", microsoftCode: "ka", isLatinScript: false, nativeName: "ქართული"),
        AirLanguage(code: "hy", displayName: "亚美尼亚语", englishName: "Armenian", flag: "🇦🇲",
                    googleCode: "hy", microsoftCode: "hy", isLatinScript: false, nativeName: "Հայերեն"),
        AirLanguage(code: "az", displayName: "阿塞拜疆语", englishName: "Azerbaijani", flag: "🇦🇿",
                    googleCode: "az", microsoftCode: "az", isLatinScript: true, nativeName: "Azərbaycan"),
        AirLanguage(code: "kk", displayName: "哈萨克语", englishName: "Kazakh", flag: "🇰🇿",
                    googleCode: "kk", microsoftCode: "kk", isLatinScript: false, nativeName: "Қазақ"),
        AirLanguage(code: "uz", displayName: "乌兹别克语", englishName: "Uzbek", flag: "🇺🇿",
                    googleCode: "uz", microsoftCode: "uz", isLatinScript: true, nativeName: "Oʻzbek"),
        AirLanguage(code: "zu", displayName: "祖鲁语", englishName: "Zulu", flag: "🇿🇦",
                    googleCode: "zu", microsoftCode: "zu", isLatinScript: true, nativeName: "isiZulu")
    ]

    static let supported: [AirLanguage] = [auto] + all

    static let popular: [AirLanguage] = {
        let codes = ["en", "zh-Hans", "es", "fr", "de", "ja", "ko", "ru", "pt", "it", "ar", "hi"]
        return all.filter { codes.contains($0.code) }
    }()

    static func language(for code: String) -> AirLanguage? {
        if code == autoCode { return auto }
        return all.first { $0.code == code }
    }

    static func displayName(for code: String) -> String {
        language(for: code)?.displayName ?? "未知语言"
    }

    // MARK: 语言检测

    struct Detection {
        let language: AirLanguage
        let confidence: Double
        let scores: [(AirLanguage, Double)]
        let isConfident: Bool
    }

    static func detect(_ text: String) -> AirLanguage? {
        let detection = detectDetailed(text)
        return detection.isConfident ? detection.language : nil
    }

    static func detectDetailed(_ text: String) -> Detection {
        let sample = text.trimmed
        guard !sample.isEmpty else {
            return Detection(language: .auto, confidence: 0, scores: [], isConfident: false)
        }

        let scalars = sample.unicodeScalars
        func contains(_ range: ClosedRange<UInt32>, _ minimum: Int = 1) -> Bool {
            scalars.filter { range.contains($0.value) }.count >= minimum
        }

        // 文字系统优先
        if contains(0x3040...0x30FF) {
            return Detection(language: language(for: "ja")!, confidence: 0.99, scores: [], isConfident: true)
        }
        if contains(0xAC00...0xD7AF) {
            return Detection(language: language(for: "ko")!, confidence: 0.99, scores: [], isConfident: true)
        }
        if contains(0x4E00...0x9FFF, 2) {
            return Detection(language: language(for: "zh-Hans")!, confidence: 0.97, scores: [], isConfident: true)
        }
        if contains(0x0600...0x06FF, 2) {
            return Detection(language: language(for: "ar")!, confidence: 0.95, scores: [], isConfident: true)
        }
        if contains(0x0400...0x04FF, 2) {
            return Detection(language: language(for: "ru")!, confidence: 0.9, scores: [], isConfident: true)
        }
        if contains(0x0900...0x097F, 2) {
            return Detection(language: language(for: "hi")!, confidence: 0.95, scores: [], isConfident: true)
        }
        if contains(0x0E00...0x0E7F, 2) {
            return Detection(language: language(for: "th")!, confidence: 0.95, scores: [], isConfident: true)
        }
        if contains(0x0590...0x05FF, 2) {
            return Detection(language: language(for: "he")!, confidence: 0.95, scores: [], isConfident: true)
        }
        if contains(0x0370...0x03FF, 2) {
            return Detection(language: language(for: "el")!, confidence: 0.95, scores: [], isConfident: true)
        }
        if contains(0x0530...0x058F, 2) {
            return Detection(language: language(for: "hy")!, confidence: 0.95, scores: [], isConfident: true)
        }
        if contains(0x10A0...0x10FF, 2) {
            return Detection(language: language(for: "ka")!, confidence: 0.95, scores: [], isConfident: true)
        }

        // 拉丁文字：按高频功能词打分
        let lower = sample.lowercased()
        let tokens = lower.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        let stopwords: [String: [String]] = [
            "en": ["the", "and", "is", "are", "you", "to", "of", "in", "that", "it", "for", "with", "hello", "thank", "what", "how", "good", "please"],
            "es": ["el", "la", "los", "las", "y", "es", "que", "de", "en", "un", "una", "por", "para", "hola", "gracias", "cómo", "qué", "buenos"],
            "fr": ["le", "la", "les", "et", "est", "que", "de", "un", "une", "pour", "avec", "bonjour", "merci", "comment", "vous", "je"],
            "de": ["der", "die", "das", "und", "ist", "nicht", "ein", "eine", "mit", "für", "hallo", "danke", "wie", "sie", "ich"],
            "pt": ["o", "a", "os", "as", "e", "é", "que", "de", "um", "uma", "para", "com", "olá", "obrigado", "como", "você"],
            "it": ["il", "la", "gli", "le", "e", "è", "che", "di", "un", "una", "per", "con", "ciao", "grazie", "come", "tu"],
            "nl": ["de", "het", "een", "en", "is", "niet", "van", "voor", "met", "hallo", "dank", "hoe", "je", "ik"],
            "tr": ["ve", "bir", "bu", "için", "ile", "değil", "merhaba", "teşekkür", "nasıl", "ben", "sen"],
            "id": ["dan", "yang", "di", "untuk", "dengan", "tidak", "adalah", "halo", "terima", "kasih", "apa", "saya"],
            "vi": ["và", "là", "của", "cho", "với", "không", "một", "xin", "chào", "cảm", "ơn", "bạn"],
            "sw": ["na", "ya", "kwa", "ni", "wa", "habari", "asante", "karibu", "vipi"],
            "af": ["die", "en", "is", "nie", "van", "vir", "met", "hallo", "dankie", "hoe"],
            "ca": ["el", "la", "els", "les", "i", "és", "que", "de", "un", "una", "per", "amb", "hola", "gràcies"],
            "pl": ["i", "jest", "nie", "na", "do", "w", "z", "się", "cześć", "dziękuję", "jak"],
            "cs": ["a", "je", "není", "na", "do", "v", "z", "se", "ahoj", "děkuji", "jak"],
            "ro": ["și", "este", "nu", "de", "în", "un", "o", "pentru", "salut", "mulțumesc"],
            "hu": ["és", "van", "nem", "a", "az", "egy", "szia", "köszönöm", "hogy"],
            "fi": ["ja", "on", "ei", "se", "että", "yksi", "hei", "kiitos", "miten"],
            "sv": ["och", "är", "inte", "det", "en", "ett", "för", "hej", "tack", "hur"],
            "da": ["og", "er", "ikke", "det", "en", "et", "for", "hej", "tak", "hvordan"],
            "nb": ["og", "er", "ikke", "det", "en", "et", "for", "hei", "takk", "hvordan"],
            "hr": ["i", "je", "nije", "na", "do", "u", "z", "se", "bok", "hvala", "kako"],
            "sk": ["a", "je", "nie", "na", "do", "v", "z", "sa", "ahoj", "ďakujem", "ako"],
            "sl": ["in", "je", "ni", "na", "do", "v", "z", "se", "zdravo", "hvala", "kako"],
            "lt": ["ir", "yra", "ne", "į", "iš", "su", "labas", "ačiū", "kaip"],
            "lv": ["un", "ir", "nav", "uz", "no", "ar", "sveiki", "paldies", "kā"],
            "et": ["ja", "on", "ei", "see", "et", "tere", "aitäh", "kuidas"],
            "is": ["og", "er", "ekki", "að", "í", "halló", "takk", "hvernig"]
        ]

        var scores: [(AirLanguage, Double)] = []
        for (code, words) in stopwords {
            guard let language = language(for: code) else { continue }
            var score = 0.0
            for token in tokens where words.contains(token) { score += 1 }
            score += Double(tokens.filter { words.contains($0) }.count) * 0.5
            if !tokens.isEmpty { score /= Double(tokens.count) }
            if score > 0 { scores.append((language, score)) }
        }
        scores.sort { $0.1 > $1.1 }
        guard let best = scores.first else {
            let fallback = language(for: "en")!
            return Detection(language: fallback, confidence: 0.3, scores: scores, isConfident: false)
        }
        let second = scores.dropFirst().first?.1 ?? 0
        let confidence = min(0.99, best.1 * 1.6 + (best.1 - second))
        let confident = best.1 >= 0.08 && (best.1 - second) >= 0.02
        return Detection(language: best.0, confidence: confidence, scores: scores, isConfident: confident)
    }
}

// MARK: - 翻译模型

struct TranslationAIModel: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let systemImage: String
    let isPremium: Bool

    static let all: [TranslationAIModel] = [
        TranslationAIModel(id: "standard", name: "标准翻译", subtitle: "快速、均衡的日常翻译", systemImage: "bolt.fill", isPremium: false),
        TranslationAIModel(id: "fluent", name: "流畅翻译", subtitle: "更自然的口语表达", systemImage: "text.bubble.fill", isPremium: false),
        TranslationAIModel(id: "pro", name: "专业翻译", subtitle: "面向正式文本与商务场景", systemImage: "sparkles", isPremium: true),
        TranslationAIModel(id: "literal", name: "直译模式", subtitle: "逐词对照，保留原文结构", systemImage: "textformat.abc", isPremium: false)
    ]

    static func model(for id: String) -> TranslationAIModel {
        all.first { $0.id == id } ?? all[0]
    }
}
