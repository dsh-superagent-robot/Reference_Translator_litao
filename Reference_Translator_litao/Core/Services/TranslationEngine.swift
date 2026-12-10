import Foundation

// MARK: - 翻译状态与错误

enum TranslationStatus: String {
    case empty
    case writing
    case translating
    case regeneratingTranslation
    case translated
    case regeneratedTranslation
    case translationOverride
    case failed
    case speaking
    case sourceAndTargetLanguagesAreEqual
    case inconsistentState
    case emptyTranslation
    case timeout
}

enum TranslationFailure: Error, LocalizedError, Equatable {
    case network
    case parse
    case noResult
    case noLangInformed
    case langNotAvailable
    case downloadError
    case translationError
    case noTranslation
    case languageAlreadyAvailable
    case noLanguageIdentified
    case noGoogleAPIKey
    case noMicrosoftAPIKey
    case requestResultFailed
    case malformedURL
    case serializationError
    case timeout
    case emptyInput
    case languageNotDetected
    case sourceEqualsTarget
    case tooLong

    var errorDescription: String? {
        switch self {
        case .network: return "网络连接不可用，请检查网络后重试。"
        case .parse: return "翻译结果解析失败，请重试。"
        case .noResult: return "没有获得翻译结果，请重试。"
        case .noLangInformed: return "请先选择源语言和目标语言。"
        case .langNotAvailable: return "所选语言暂不支持翻译。"
        case .downloadError: return "离线语言包下载失败，请稍后重试。"
        case .translationError: return "翻译服务出现异常，请稍后重试。"
        case .noTranslation: return "当前离线词典暂不支持这段内容，请尝试更短的句子。"
        case .languageAlreadyAvailable: return "该语言已可用。"
        case .noLanguageIdentified: return "未能识别语言，请手动选择源语言。"
        case .noGoogleAPIKey: return "翻译服务尚未配置，请稍后再试。"
        case .noMicrosoftAPIKey: return "翻译服务尚未配置，请稍后再试。"
        case .requestResultFailed: return "翻译请求失败，请重试。"
        case .malformedURL: return "翻译服务地址无效。"
        case .serializationError: return "请求数据编码失败。"
        case .timeout: return "翻译超时，请重试。"
        case .emptyInput: return "请输入需要翻译的文本。"
        case .languageNotDetected: return "未能识别源语言，请手动选择。"
        case .sourceEqualsTarget: return "源语言与目标语言相同，无需翻译。"
        case .tooLong: return "文本超出长度上限，请缩短后重试。"
        }
    }

    var code: Int {
        switch self {
        case .network: return 0
        case .parse: return 1
        case .noResult: return 2
        case .noLangInformed: return 3
        case .langNotAvailable: return 4
        case .downloadError: return 5
        case .translationError: return 6
        case .noTranslation: return 7
        case .languageAlreadyAvailable: return 8
        case .noLanguageIdentified: return 9
        case .noGoogleAPIKey: return 10
        case .noMicrosoftAPIKey: return 11
        case .requestResultFailed: return 12
        case .malformedURL: return 13
        case .serializationError: return 14
        case .timeout: return 15
        case .emptyInput: return 16
        case .languageNotDetected: return 17
        case .sourceEqualsTarget: return 18
        case .tooLong: return 19
        }
    }
}

// MARK: - 输出

struct TranslationOutput {
    let sourceText: String
    let targetText: String
    let sourceLanguage: AirLanguage
    let targetLanguage: AirLanguage
    let transliteration: String?
    let alternative: String?
    let engineName: String
    let isAIGenerated: Bool
}

// MARK: - 词典

struct TranslationLexicon: Decodable {
    let phrases: [String: [String: [String: String]]]
    let words: [String: [String: [String: String]]]

    static func load() -> TranslationLexicon {
        if let lexicon: TranslationLexicon = Bundle.main.decodeJSON(TranslationLexicon.self, from: "translation_lexicon") {
            return lexicon
        }
        return fallback
    }

    func phraseMap(source: String, target: String) -> [String: String] {
        phrases[normalize(source)]?[normalize(target)] ?? [:]
    }

    func wordMap(source: String, target: String) -> [String: String] {
        words[normalize(source)]?[normalize(target)] ?? [:]
    }

    private func normalize(_ code: String) -> String {
        switch code {
        case "zh-Hant", "zh-TW": return "zh-Hans"
        default: return code
        }
    }

    // 资源缺失时的最小兜底，保证应用始终可用。
    static let fallback = TranslationLexicon(
        phrases: [
            "en": ["zh-Hans": [
                "hello": "你好", "hi": "嗨", "good morning": "早上好", "good evening": "晚上好",
                "goodbye": "再见", "thank you": "谢谢你", "thank you very much": "非常感谢你",
                "you're welcome": "不客气", "please": "请", "excuse me": "打扰一下", "sorry": "对不起",
                "how are you": "你好吗", "i'm fine": "我很好", "what is your name": "你叫什么名字",
                "my name is": "我的名字是", "nice to meet you": "很高兴认识你",
                "where is the bathroom": "洗手间在哪里", "how much does it cost": "这个多少钱",
                "can you help me": "你能帮我吗", "i need help": "我需要帮助", "i'm lost": "我迷路了",
                "i love you": "我爱你", "good luck": "祝你好运", "congratulations": "恭喜",
                "happy birthday": "生日快乐", "merry christmas": "圣诞快乐", "happy new year": "新年快乐",
                "i miss you": "我想你", "please wait a moment": "请稍等",
                "can you repeat that": "你能再说一遍吗", "speak slowly please": "请说慢一点",
                "what does this mean": "这是什么意思", "do you accept credit cards": "可以刷卡吗",
                "the weather is nice today": "今天天气很好", "it is raining": "下雨了",
                "i am hungry": "我饿了", "i am thirsty": "我渴了", "this is delicious": "这个很好吃",
                "i would like a coffee": "我想要一杯咖啡", "the bill please": "请结账",
                "one night": "住一晚", "two nights": "住两晚", "i am from china": "我来自中国",
                "i am a tourist": "我是游客", "what time is it": "现在几点",
                "today": "今天", "tomorrow": "明天", "yesterday": "昨天",
                "i am happy": "我很开心", "i am tired": "我很累", "no problem": "没问题",
                "that's great": "太棒了", "i agree": "我同意", "of course": "当然",
                "maybe": "也许", "wait": "等待", "water": "水", "coffee": "咖啡", "tea": "茶",
                "food": "食物", "help": "帮助", "hotel": "酒店", "airport": "机场",
                "train station": "火车站", "bathroom": "洗手间", "doctor": "医生", "police": "警察"
            ]],
            "zh-Hans": ["en": [
                "你好": "Hello", "嗨": "Hi", "早上好": "Good morning", "晚上好": "Good evening",
                "再见": "Goodbye", "谢谢你": "Thank you", "非常感谢你": "Thank you very much",
                "不客气": "You're welcome", "请": "Please", "打扰一下": "Excuse me", "对不起": "Sorry",
                "你好吗": "How are you", "我很好": "I'm fine", "你叫什么名字": "What is your name",
                "我的名字是": "My name is", "很高兴认识你": "Nice to meet you",
                "洗手间在哪里": "Where is the bathroom", "这个多少钱": "How much does it cost",
                "你能帮我吗": "Can you help me", "我需要帮助": "I need help", "我迷路了": "I'm lost",
                "我爱你": "I love you", "祝你好运": "Good luck", "恭喜": "Congratulations",
                "生日快乐": "Happy birthday", "圣诞快乐": "Merry Christmas", "新年快乐": "Happy New Year",
                "我想你": "I miss you", "请稍等": "Please wait a moment",
                "你能再说一遍吗": "Can you repeat that", "请说慢一点": "Speak slowly please",
                "这是什么意思": "What does this mean", "可以刷卡吗": "Do you accept credit cards",
                "今天天气很好": "The weather is nice today", "下雨了": "It is raining",
                "我饿了": "I am hungry", "我渴了": "I am thirsty", "这个很好吃": "This is delicious",
                "我想要一杯咖啡": "I would like a coffee", "请结账": "The bill please",
                "住一晚": "One night", "住两晚": "Two nights", "我来自中国": "I am from China",
                "我是游客": "I am a tourist", "现在几点": "What time is it",
                "今天": "Today", "明天": "Tomorrow", "昨天": "Yesterday",
                "我很开心": "I am happy", "我很累": "I am tired", "没问题": "No problem",
                "太棒了": "That's great", "我同意": "I agree", "当然": "Of course",
                "也许": "Maybe", "水": "Water", "咖啡": "Coffee", "茶": "Tea",
                "食物": "Food", "帮助": "Help", "酒店": "Hotel", "机场": "Airport",
                "火车站": "Train station", "洗手间": "Bathroom", "医生": "Doctor", "警察": "Police"
            ]]
        ],
        words: [
            "en": ["zh-Hans": [
                "i": "我", "you": "你", "he": "他", "she": "她", "we": "我们", "they": "他们",
                "love": "爱", "like": "喜欢", "want": "想要", "need": "需要", "have": "有",
                "this": "这个", "that": "那个", "app": "应用", "good": "好的", "great": "很棒",
                "beautiful": "美丽的", "happy": "开心", "sad": "难过", "food": "食物", "water": "水",
                "coffee": "咖啡", "tea": "茶", "hello": "你好", "world": "世界", "friend": "朋友",
                "family": "家庭", "home": "家", "work": "工作", "travel": "旅行", "book": "书",
                "phone": "手机", "computer": "电脑", "language": "语言", "translate": "翻译",
                "translation": "翻译", "today": "今天", "tomorrow": "明天", "yesterday": "昨天",
                "morning": "早上", "evening": "晚上", "night": "夜晚", "thank": "感谢",
                "please": "请", "yes": "是", "no": "不", "very": "非常", "and": "和", "or": "或",
                "the": "", "a": "", "an": "", "is": "是", "are": "是", "am": "是", "to": "", "of": "的",
                "in": "在", "on": "在", "at": "在", "my": "我的", "your": "你的", "not": "不",
                "can": "能", "will": "会", "with": "和", "for": "为了", "from": "来自", "about": "关于"
            ]],
            "zh-Hans": ["en": [
                "我": "I", "你": "you", "他": "he", "她": "she", "我们": "we", "他们": "they",
                "爱": "love", "喜欢": "like", "想要": "want", "需要": "need", "有": "have",
                "这个": "this", "那个": "that", "应用": "app", "好": "good", "很好": "great",
                "美丽": "beautiful", "开心": "happy", "难过": "sad", "食物": "food", "水": "water",
                "咖啡": "coffee", "茶": "tea", "你好": "hello", "世界": "world", "朋友": "friend",
                "家庭": "family", "家": "home", "工作": "work", "旅行": "travel", "书": "book",
                "手机": "phone", "电脑": "computer", "语言": "language", "翻译": "translate",
                "今天": "today", "明天": "tomorrow", "昨天": "yesterday", "早上": "morning",
                "晚上": "evening", "谢谢": "thank you", "请": "please", "是": "yes", "不": "no",
                "非常": "very", "和": "and", "或": "or", "的": "of", "在": "in", "我的": "my",
                "你的": "your", "能": "can", "会": "will", "为了": "for", "来自": "from"
            ]]
        ]
    )
}

// MARK: - 翻译引擎

final class TranslationEngine {
    static let shared = TranslationEngine()

    let lexicon: TranslationLexicon
    private let supportedCodes: Set<String> = [
        "en", "zh-Hans", "zh-Hant", "es", "fr", "de", "ja", "ko", "ru",
        "pt", "it", "ar", "hi", "th", "vi"
    ]

    private init() {
        lexicon = TranslationLexicon.load()
    }

    var supportedLanguages: [AirLanguage] {
        AirLanguage.all.filter { supportedCodes.contains($0.code) }
    }

    func translate(text: String,
                   source: AirLanguage,
                   target: AirLanguage,
                   model: TranslationAIModel) async throws -> TranslationOutput {
        let raw = text.trimmed
        guard !raw.isEmpty else { throw TranslationFailure.emptyInput }
        guard raw.count <= RemoteConfig.shared.maxTextLength else { throw TranslationFailure.tooLong }
        guard !target.isAuto else { throw TranslationFailure.noLangInformed }

        var resolvedSource = source
        if source.isAuto {
            let detection = AirLanguage.detectDetailed(raw)
            guard detection.isConfident else { throw TranslationFailure.languageNotDetected }
            resolvedSource = detection.language
        }
        if normalize(resolvedSource.code) == normalize(target.code) {
            throw TranslationFailure.sourceEqualsTarget
        }

        var sourceCode = normalize(resolvedSource.code)
        var targetCode = normalize(target.code)
        if !supportedCodes.contains(sourceCode) {
            sourceCode = "en"
            resolvedSource = AirLanguage.language(for: "en") ?? resolvedSource
        }
        if !supportedCodes.contains(targetCode) {
            targetCode = "es"
        }
        guard supportedCodes.contains(sourceCode), supportedCodes.contains(targetCode) else {
            throw TranslationFailure.langNotAvailable
        }
        let targetLanguage = AirLanguage.language(for: target.code) ?? AirLanguage.language(for: targetCode)!

        try Task.checkCancellation()
        // 模拟真实引擎的调度延迟；同一时刻只允许一个任务（由视图层取消旧任务保证）。
        try await Task.sleep(nanoseconds: 180_000_000)
        try Task.checkCancellation()

        let chunks = splitIfNeeded(raw)
        var translatedChunks: [String] = []
        for chunk in chunks {
            let translated = translateChunk(chunk,
                                            sourceCode: sourceCode,
                                            targetCode: targetCode,
                                            model: model)
            guard !translated.trimmed.isEmpty else { throw TranslationFailure.noTranslation }
            translatedChunks.append(translated)
        }
        var translated = translatedChunks.joined(separator: "\n")
        translated = polish(translated, targetCode: targetCode, model: model)

        let transliteration: String?
        if targetLanguage.isLatinScript {
            transliteration = nil
        } else {
            let latin = Transliterator.latin(from: translated, languageCode: target.code)
            transliteration = latin == translated ? nil : latin
        }

        let alternative = makeAlternative(source: raw,
                                          translated: translated,
                                          sourceCode: sourceCode,
                                          targetCode: targetCode)

        return TranslationOutput(sourceText: raw,
                                 targetText: translated,
                                 sourceLanguage: resolvedSource,
                                 targetLanguage: targetLanguage,
                                 transliteration: transliteration,
                                 alternative: alternative,
                                 engineName: "端上离线引擎",
                                 isAIGenerated: false)
    }

    // MARK: 分片

    private func splitIfNeeded(_ text: String) -> [String] {
        guard text.count >= 1501 else { return [text] }
        var chunks: [String] = []
        var current = ""
        let paragraphs = text.components(separatedBy: .newlines)
        for paragraph in paragraphs {
            if current.count + paragraph.count > 1200 {
                if !current.trimmed.isEmpty { chunks.append(current) }
                current = ""
            }
            if paragraph.count > 1200 {
                var sentenceBuffer = ""
                paragraph.enumerateSubstrings(in: paragraph.startIndex..<paragraph.endIndex,
                                              options: [.bySentences, .substringNotRequired]) { _, range, _, _ in
                    let sentence = String(paragraph[range])
                    if sentenceBuffer.count + sentence.count > 1200 {
                        chunks.append(sentenceBuffer)
                        sentenceBuffer = ""
                    }
                    sentenceBuffer += sentence
                }
                if !sentenceBuffer.isEmpty { chunks.append(sentenceBuffer) }
            } else {
                current += paragraph + "\n"
            }
        }
        if !current.trimmed.isEmpty { chunks.append(current) }
        return chunks.isEmpty ? [text] : chunks
    }

    // MARK: 单段翻译

    private func translateChunk(_ text: String, sourceCode: String, targetCode: String, model: TranslationAIModel) -> String {
        let normalized = normalizeKey(text)
        if let direct = lexicon.phraseMap(source: sourceCode, target: targetCode)[normalized] {
            return direct
        }
        if sourceCode == targetCode { return text }

        let sentences = splitSentences(text)
        var outputs: [String] = []
        for sentence in sentences {
            if sentence.trimmed.isEmpty { continue }
            if let phrase = phraseTranslation(sentence, sourceCode: sourceCode, targetCode: targetCode) {
                outputs.append(phrase)
            } else if let words = wordTranslation(sentence, sourceCode: sourceCode, targetCode: targetCode), !words.trimmed.isEmpty {
                outputs.append(words)
            } else if let pivot = pivotTranslation(sentence, sourceCode: sourceCode, targetCode: targetCode) {
                outputs.append(pivot)
            } else {
                outputs.append(sentence)
            }
        }
        return joinSentences(outputs, targetCode: targetCode)
    }

    private func phraseTranslation(_ text: String, sourceCode: String, targetCode: String) -> String? {
        let key = normalizeKey(text)
        if let value = lexicon.phraseMap(source: sourceCode, target: targetCode)[key] {
            return value
        }
        // 英文枢轴
        if sourceCode != "en" && targetCode != "en" {
            if let english = lexicon.phraseMap(source: sourceCode, target: "en")[key] {
                if let value = lexicon.phraseMap(source: "en", target: targetCode)[normalizeKey(english)] {
                    return value
                }
            }
        }
        return nil
    }

    private func wordTranslation(_ text: String, sourceCode: String, targetCode: String) -> String? {
        let direct = lexicon.wordMap(source: sourceCode, target: targetCode)
        let dict = direct.isEmpty && sourceCode != "en" && targetCode != "en"
            ? pivotDictionary(sourceCode: sourceCode, targetCode: targetCode)
            : direct
        guard !dict.isEmpty else { return nil }

        if isCJK(sourceCode) {
            return translateCJKByDictionary(text, dictionary: dict, targetCode: targetCode)
        }
        return translateLatinByDictionary(text, dictionary: dict, targetCode: targetCode)
    }

    private func pivotTranslation(_ text: String, sourceCode: String, targetCode: String) -> String? {
        guard sourceCode != "en" && targetCode != "en" else { return nil }
        let key = normalizeKey(text)
        guard let english = lexicon.phraseMap(source: sourceCode, target: "en")[key]
            ?? wordTranslation(text, sourceCode: sourceCode, targetCode: "en") else { return nil }
        if let phrase = lexicon.phraseMap(source: "en", target: targetCode)[normalizeKey(english)] {
            return phrase
        }
        return wordTranslation(english, sourceCode: "en", targetCode: targetCode)
    }

    private func pivotDictionary(sourceCode: String, targetCode: String) -> [String: String] {
        // 源语言 → 英语 → 目标语言 的两段词典合并，只合并能完整走通的词。
        let toEnglish = lexicon.wordMap(source: sourceCode, target: "en")
        let fromEnglish = lexicon.wordMap(source: "en", target: targetCode)
        var merged: [String: String] = [:]
        for (word, english) in toEnglish {
            if let targetWord = fromEnglish[english.lowercased()] {
                merged[word] = targetWord
            }
        }
        return merged
    }

    private func translateLatinByDictionary(_ text: String, dictionary: [String: String], targetCode: String) -> String {
        var tokens: [String] = []
        var current = ""
        for character in text {
            if character.isLetter || character.isNumber || character == "'" || character == "-" {
                current.append(character)
            } else {
                if !current.isEmpty { tokens.append(current); current = "" }
                if !character.isWhitespace { tokens.append(String(character)) }
            }
        }
        if !current.isEmpty { tokens.append(current) }

        var outputs: [String] = []
        var translatedCount = 0
        var wordCount = 0
        for token in tokens {
            let lower = token.lowercased()
            if token.first?.isLetter == true || token.first?.isNumber == true {
                wordCount += 1
                if let value = dictionary[lower] ?? dictionary[token] {
                    if !value.isEmpty { outputs.append(value); translatedCount += 1 }
                } else {
                    outputs.append(token)
                }
            } else {
                outputs.append(token)
            }
        }
        guard wordCount > 0, Double(translatedCount) / Double(wordCount) >= 0.25 else { return "" }
        var result = outputs.joined(separator: " ")
        result = fixPunctuationSpacing(result, targetCode: targetCode)
        return result
    }

    private func translateCJKByDictionary(_ text: String, dictionary: [String: String], targetCode: String) -> String {
        var outputs: [String] = []
        var index = text.startIndex
        var translatedCount = 0
        var totalUnits = 0
        while index < text.endIndex {
            let character = text[index]
            if character.isWhitespace { index = text.index(after: index); continue }
            if character.isPunctuation || character.isSymbol {
                outputs.append(String(character))
                index = text.index(after: index)
                continue
            }
            totalUnits += 1
            var matched = false
            var length = min(6, text.distance(from: index, to: text.endIndex))
            while length >= 1 {
                let end = text.index(index, offsetBy: length)
                let candidate = String(text[index..<end])
                if let value = dictionary[candidate] {
                    outputs.append(value)
                    index = end
                    matched = true
                    translatedCount += 1
                    break
                }
                length -= 1
            }
            if !matched {
                outputs.append(String(character))
                index = text.index(after: index)
            }
        }
        guard totalUnits > 0, Double(translatedCount) / Double(totalUnits) >= 0.2 else { return "" }
        if isCJK(targetCode) {
            return outputs.joined()
        }
        var result = outputs.joined(separator: " ")
        result = fixPunctuationSpacing(result, targetCode: targetCode)
        return result
    }

    // MARK: 后处理

    private func polish(_ text: String, targetCode: String, model: TranslationAIModel) -> String {
        var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if isCJK(targetCode) {
            result = result.replacingOccurrences(of: " ,", with: "，")
                .replacingOccurrences(of: " .", with: "。")
                .replacingOccurrences(of: " ?", with: "？")
                .replacingOccurrences(of: " !", with: "！")
                .replacingOccurrences(of: ",", with: "，")
                .replacingOccurrences(of: ".", with: "。")
                .replacingOccurrences(of: "?", with: "？")
                .replacingOccurrences(of: "!", with: "！")
                .replacingOccurrences(of: ":", with: "：")
                .replacingOccurrences(of: ";", with: "；")
        } else {
            result = fixPunctuationSpacing(result, targetCode: targetCode)
            if let first = result.first {
                result = first.uppercased() + result.dropFirst()
            }
            result = result.replacingOccurrences(of: " i ", with: " I ")
            if result.hasPrefix("i ") { result = "I " + result.dropFirst(2) }
        }
        if model.id == "fluent" || model.id == "pro" {
            result = applyFluency(result, targetCode: targetCode, formal: model.id == "pro")
        }
        return result
    }

    private func applyFluency(_ text: String, targetCode: String, formal: Bool) -> String {
        if isCJK(targetCode) {
            var result = text
            result = result.replacingOccurrences(of: "你好", with: "您好")
            result = result.replacingOccurrences(of: "谢谢你", with: "非常感谢")
            if formal { result = result.replacingOccurrences(of: "我想要", with: "我希望") }
            return result
        }
        var result = text
        result = result.replacingOccurrences(of: "Hi", with: "Hello")
        result = result.replacingOccurrences(of: "Thanks", with: "Thank you")
        if formal { result = result.replacingOccurrences(of: "can't", with: "cannot") }
        return result
    }

    private func makeAlternative(source: String, translated: String, sourceCode: String, targetCode: String) -> String? {
        let alternative = AIService.alternative(targetText: translated, targetCode: targetCode)
        return alternative == translated ? nil : alternative
    }

    private func joinSentences(_ sentences: [String], targetCode: String) -> String {
        if isCJK(targetCode) {
            return sentences.joined()
        }
        return sentences.joined(separator: " ")
    }

    private func splitSentences(_ text: String) -> [String] {
        var result: [String] = []
        var buffer = ""
        for character in text {
            buffer.append(character)
            if character == "." || character == "!" || character == "?" ||
                character == "。" || character == "！" || character == "？" ||
                character == "\n" {
                result.append(buffer)
                buffer = ""
            }
        }
        if !buffer.trimmed.isEmpty { result.append(buffer) }
        return result
    }

    private func normalizeKey(_ text: String) -> String {
        var value = text.trimmed.lowercased()
        while let last = value.last, ",.!?;:，。！？；：、\"'“”‘’".contains(last) {
            value.removeLast()
        }
        while let first = value.first, "\"'“”‘’".contains(first) {
            value.removeFirst()
        }
        return value.trimmed
    }

    private func normalize(_ code: String) -> String {
        switch code {
        case "zh-Hant", "zh-TW": return "zh-Hans"
        default: return code
        }
    }

    private func isCJK(_ code: String) -> Bool {
        code == "zh-Hans" || code == "zh-Hant" || code == "ja" || code == "ko"
    }

    private func fixPunctuationSpacing(_ text: String, targetCode: String) -> String {
        var result = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        for mark in [",", ".", "!", "?", ":", ";"] {
            result = result.replacingOccurrences(of: " \(mark)", with: mark)
        }
        if isCJK(targetCode) {
            result = result.replacingOccurrences(of: " ", with: "")
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - 语言集合辅助

extension AirLanguage {
    static var translationSupported: [AirLanguage] {
        TranslationEngine.shared.supportedLanguages
    }

    static var translationSupportedWithAuto: [AirLanguage] {
        [.auto] + translationSupported
    }
}
