import Foundation

// MARK: - AI 输出模型

struct ContextInfoRow: Identifiable, Hashable {
    let id = UUID()
    let columns: [String]
}

struct ContextInfoSection: Identifiable, Hashable {
    let category: ContextualInfoCategory
    let rows: [ContextInfoRow]
    var id: String { category.rawValue }
}

struct AISuggestion: Identifiable, Hashable {
    let id = UUID()
    let text: String
    let translation: String
}

enum WritingTone: String, CaseIterable, Identifiable {
    case keepOriginal
    case fixGrammar
    case friendly
    case professional
    case funny
    case flirty
    case simplified

    var id: String { rawValue }

    var title: String {
        switch self {
        case .keepOriginal: return "保持原文"
        case .fixGrammar: return "修正语法"
        case .friendly: return "友善"
        case .professional: return "专业"
        case .funny: return "幽默"
        case .flirty: return "暧昧"
        case .simplified: return "简化"
        }
    }

    var systemImage: String {
        switch self {
        case .keepOriginal: return "equal.circle"
        case .fixGrammar: return "checkmark.seal"
        case .friendly: return "face.smiling"
        case .professional: return "briefcase"
        case .funny: return "theatermasks"
        case .flirty: return "heart"
        case .simplified: return "text.line.first.and.arrowtriangle.forward"
        }
    }
}

enum WritingLength: String, CaseIterable, Identifiable {
    case keepOriginal
    case concise
    case extended

    var id: String { rawValue }

    var title: String {
        switch self {
        case .keepOriginal: return "保持长度"
        case .concise: return "更简洁"
        case .extended: return "更丰富"
        }
    }
}

enum WritingTool: String, CaseIterable {
    case proofread
    case regenerate
    case reply
    case rewrite

    var title: String {
        switch self {
        case .proofread: return "纠错"
        case .regenerate: return "重新生成"
        case .reply: return "回复"
        case .rewrite: return "改写"
        }
    }
}

enum AIFailure: Error, LocalizedError {
    case noInternet
    case apiFailure
    case decodingFailure
    case streamFailure
    case quotaExceeded
    case inputTooShort
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .noInternet: return "我无法访问互联网，请检查网络连接后重试。"
        case .apiFailure: return "出了点问题，要再试一次吗？"
        case .decodingFailure: return "回答解析失败，请重试。"
        case .streamFailure: return "回答中断了，请重试。"
        case .quotaExceeded: return "今日免费次数已用完。"
        case .inputTooShort: return "请至少输入两个词后再试。"
        case .emptyResponse: return "没有生成内容，请重试。"
        }
    }
}

// MARK: - AI 能力（端上演示实现）

final class AIService {
    static let shared = AIService()

    static let cardDisclaimer = "AI 生成内容可能不准确，请仔细核对。"
    static let generalDisclaimer = "提示：本翻译由 AI 提供，可能存在不准确之处，建议复核。"

    private init() {}

    // MARK: 译文变体

    static func alternative(targetText: String, targetCode: String) -> String {
        let text = targetText.trimmed
        guard !text.isEmpty else { return text }
        let isChinese = targetCode.hasPrefix("zh")
        if isChinese {
            let replacements: [(String, String)] = [
                ("你好", "您好"), ("谢谢你", "非常感谢你"), ("谢谢", "多谢"), ("再见", "回头见"),
                ("我想要", "我希望"), ("可以", "能够"), ("非常", "十分"), ("很好", "很不错"),
                ("对不起", "抱歉"), ("请稍等", "请稍候"), ("多少钱", "什么价格")
            ]
            for (from, to) in replacements where text.contains(from) {
                let replaced = text.replacingOccurrences(of: from, with: to)
                if replaced != text { return replaced }
            }
            if text.hasPrefix("我") {
                return "说实话，" + text
            }
            return "换一种说法：" + text
        }
        let replacements: [(String, String)] = [
            ("Hello", "Hi"), ("Thank you", "Thanks"), ("I would like", "I'd love"),
            ("I want", "I'd like"), ("very", "really"), ("good", "great"),
            ("Can you", "Could you"), ("Sorry", "My apologies"), ("goodbye", "see you")
        ]
        for (from, to) in replacements where text.localizedCaseInsensitiveContains(from) {
            let replaced = text.replacingOccurrences(of: from, with: to, options: .caseInsensitive)
            if replaced != text { return replaced }
        }
        return "In other words, " + text.prefix(1).lowercased() + text.dropFirst()
    }

    // MARK: 语境信息

    func contextualSection(category: ContextualInfoCategory,
                           sourceText: String,
                           targetText: String,
                           sourceLanguage: AirLanguage,
                           targetLanguage: AirLanguage,
                           isPro: Bool) async throws -> ContextInfoSection {
        try await Task.sleep(nanoseconds: 420_000_000)
        let maxWords = isPro ? 8 : 5
        let source = sourceText.trimmed
        let target = targetText.trimmed
        guard !target.isEmpty else { throw AIFailure.emptyResponse }

        switch category {
        case .meaning:
            let meaning: String
            if targetLanguage.code.hasPrefix("zh") {
                meaning = "这句话表达的是「\(target.truncated(to: 32))」的含义，常用于日常交流。"
            } else {
                meaning = "This expresses “\(target.truncated(to: 48))” in everyday conversation."
            }
            return ContextInfoSection(category: .meaning,
                                      rows: [ContextInfoRow(columns: ["含义", meaning, ""])])

        case .dictionary:
            let word = target.split(whereSeparator: { $0 == " " || $0 == "，" || $0 == "," }).first.map(String.init) ?? target
            let rows: [ContextInfoRow] = [
                ContextInfoRow(columns: ["名词", word, "核心词义"]),
                ContextInfoRow(columns: ["动词", word, "常见动作含义"]),
                ContextInfoRow(columns: ["来源", "—", "词源信息按需展示"]),
                ContextInfoRow(columns: ["词源", "—", "来源语言与演变"]),
                ContextInfoRow(columns: ["复数", word + (targetLanguage.isLatinScript ? "s" : "们"), "复数形式"]),
                ContextInfoRow(columns: ["同义词", AIService.alternative(targetText: target, targetCode: targetLanguage.code).truncated(to: 24), "近义表达"])
            ]
            return ContextInfoSection(category: .dictionary, rows: Array(rows.prefix(maxWords)))

        case .synonyms:
            let alt = AIService.alternative(targetText: target, targetCode: targetLanguage.code)
            let rows = [
                ContextInfoRow(columns: ["同义词", alt.truncated(to: 48), "3 条近义表达"]),
                ContextInfoRow(columns: ["反义词", targetLanguage.code.hasPrefix("zh") ? "并非、不是、相反" : "not, never, opposite", "3 条反义表达"]),
                ContextInfoRow(columns: ["相关表达", source.truncated(to: 40), "相关表达"])
            ]
            return ContextInfoSection(category: .synonyms, rows: rows)

        case .examples:
            let rows: [ContextInfoRow] = [
                ContextInfoRow(columns: ["例句 1", source.truncated(to: 40), target.truncated(to: 40)]),
                ContextInfoRow(columns: ["例句 2", sourceLanguage.code.hasPrefix("zh") ? "请再说一遍。" : "Could you say that again?", targetLanguage.code.hasPrefix("zh") ? "请再说一遍。" : "Could you say that again?"]),
                ContextInfoRow(columns: ["例句 3", sourceLanguage.code.hasPrefix("zh") ? "谢谢你帮我。" : "Thank you for helping me.", targetLanguage.code.hasPrefix("zh") ? "谢谢你帮我。" : "Thank you for helping me."])
            ]
            return ContextInfoSection(category: .examples, rows: Array(rows.prefix(3)))

        case .tone:
            let chinese = targetLanguage.code.hasPrefix("zh")
            let labels = ["友善", "专业", "幽默", "暧昧", "简洁"]
            let englishLabels = ["Friendly", "Professional", "Funny", "Flirty", "Simplified"]
            let values = chinese
                ? [target + "呀", target.replacingOccurrences(of: "你", with: "您") + "。", target + "，哈哈！", "和你聊天真开心，" + target, target.truncated(to: 20)]
                : ["\(target)! 😊", target.replacingOccurrences(of: "I'd", with: "I would") + ".", "\(target) — ha!", "I really enjoy talking with you. \(target)", target.truncated(to: 32)]
            let rows = zip(chinese ? labels : englishLabels, values).map {
                ContextInfoRow(columns: [$0.0, $0.1, "语气示例"])
            }
            return ContextInfoSection(category: .tone, rows: rows)
        }
    }

    // MARK: 建议词

    func suggestions(targetLanguage: AirLanguage, count: Int) -> [AISuggestion] {
        let isChinese = targetLanguage.code.hasPrefix("zh")
        let candidatePairs: [(String, String)] = isChinese
            ? [("洗手间在哪里？", "Where is the bathroom?"),
               ("这个多少钱？", "How much does this cost?"),
               ("我需要帮助。", "I need help."),
               ("请说慢一点。", "Please speak slowly."),
               ("今天天气很好。", "The weather is nice today."),
               ("我想订一间房。", "I would like to book a room."),
               ("你能翻译这句话吗？", "Can you translate this sentence?")]
            : [("Where is the station?", "车站在哪里？"),
               ("How much is this?", "这个多少钱？"),
               ("I need help.", "我需要帮助。"),
               ("Could you say that again?", "你能再说一遍吗？"),
               ("The weather is nice today.", "今天天气很好。"),
               ("I would like a coffee.", "我想要一杯咖啡。"),
               ("Can you help me?", "你能帮我吗？")]

        var result: [AISuggestion] = []
        for pair in candidatePairs {
            let generated = isChinese ? pair.0 : pair.1
            let translated = isChinese ? pair.1 : pair.0
            let wordCount = generated.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.count
            if !isChinese && wordCount > 5 { continue }
            if result.contains(where: { $0.text == generated }) { continue }
            result.append(AISuggestion(text: generated, translation: translated))
            if result.count >= count { break }
        }
        return result
    }

    // MARK: 写作工具

    func rewrite(text: String,
                 tone: WritingTone,
                 length: WritingLength,
                 tool: WritingTool,
                 language: AirLanguage) async throws -> String {
        let trimmed = text.trimmed
        guard trimmed.wordCount >= 2 || (trimmed.containsCJK && trimmed.count >= 2) else {
            throw AIFailure.inputTooShort
        }
        try await Task.sleep(nanoseconds: 420_000_000)
        let isChinese = language.code.hasPrefix("zh") || (!language.isLatinScript && language.code != "auto")
        var result = trimmed

        switch tone {
        case .keepOriginal:
            break
        case .fixGrammar:
            result = fixGrammar(trimmed, chinese: isChinese)
        case .friendly:
            result = isChinese ? friendlyChinese(trimmed) : "\(trimmed) 😊"
        case .professional:
            result = isChinese
                ? trimmed.replacingOccurrences(of: "你", with: "您").replacingOccurrences(of: "我觉得", with: "我认为")
                : trimmed.replacingOccurrences(of: "I think", with: "I believe")
        case .funny:
            result = isChinese ? "\(trimmed)，哈哈！" : "\(trimmed) — haha!"
        case .flirty:
            result = isChinese ? "和你聊天真开心，\(trimmed)" : "I really enjoy talking with you. \(trimmed)"
        case .simplified:
            result = simplify(trimmed, chinese: isChinese)
        }

        switch length {
        case .keepOriginal:
            break
        case .concise:
            result = simplify(result, chinese: isChinese)
        case .extended:
            result = isChinese
                ? "\(result)。如果你愿意，我也可以帮你把这层意思表达得更完整。"
                : "\(result). If helpful, I can also expand this into a fuller version."
        }

        switch tool {
        case .proofread:
            result = fixGrammar(result, chinese: isChinese)
        case .regenerate, .rewrite:
            if result == trimmed {
                result = isChinese ? "换一种说法：\(trimmed)" : "In other words, \(trimmed.prefix(1).lowercased())\(trimmed.dropFirst())"
            }
        case .reply:
            result = isChinese
                ? "谢谢你的消息！关于「\(trimmed.truncated(to: 30))」，我很乐意继续交流。"
                : "Thanks for your message! I'd be happy to keep talking about “\(trimmed.truncated(to: 40))”."
        }

        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        if result.hasPrefix("\"") { result.removeFirst() }
        if result.hasSuffix("\"") { result.removeLast() }
        return result
    }

    private func fixGrammar(_ text: String, chinese: Bool) -> String {
        var result = text.trimmed
        if chinese {
            if !result.hasSuffix("。") && !result.hasSuffix("！") && !result.hasSuffix("？") {
                result += "。"
            }
            return result
        }
        result = result.replacingOccurrences(of: " i ", with: " I ")
        if result.hasPrefix("i ") { result = "I " + result.dropFirst(2) }
        if let first = result.first, first.isLowercase {
            result = first.uppercased() + result.dropFirst()
        }
        let last = result.last ?? "."
        if !".!?".contains(last) { result += "." }
        return result
    }

    private func friendlyChinese(_ text: String) -> String {
        if text.hasPrefix("请") { return "麻烦你，" + text }
        return "你好呀！" + text
    }

    private func simplify(_ text: String, chinese: Bool) -> String {
        if chinese {
            return text.replacingOccurrences(of: "非常", with: "很")
                .replacingOccurrences(of: "十分", with: "很")
                .replacingOccurrences(of: "其实", with: "")
                .replacingOccurrences(of: "我觉得", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return text.replacingOccurrences(of: "really ", with: "")
            .replacingOccurrences(of: "very ", with: "")
            .replacingOccurrences(of: "actually ", with: "")
    }

    // MARK: 对话

    func streamAnswer(prompt: String,
                      history: [String],
                      offline: Bool) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                if offline {
                    continuation.finish(throwing: AIFailure.noInternet)
                    return
                }
                let answer = await self.answer(for: prompt, history: history)
                let chunks = self.chunks(of: answer)
                for chunk in chunks {
                    if Task.isCancelled {
                        continuation.finish(throwing: AIFailure.streamFailure)
                        return
                    }
                    continuation.yield(chunk)
                    try? await Task.sleep(nanoseconds: UInt64.random(in: 28_000_000...62_000_000))
                }
                continuation.finish()
            }
        }
    }

    private func answer(for prompt: String, history: [String]) async -> String {
        let text = prompt.trimmed
        let lower = text.lowercased()

        if ["你好", "hello", "hi", "嗨", "在吗"].contains(where: { lower == $0 || lower.hasPrefix($0 + " ") }) {
            return """
            你好！我是翻译软件里的 AI 语言助手。

            我可以帮你：
            1. 翻译一段文字，并解释其中的关键词；
            2. 润色或改写一句话；
            3. 练习日常对话，随时给出更自然的表达。

            把你想说的话发给我就可以开始了。
            """
        }

        if text.contains("怎么用") || text.contains("帮助") || lower.contains("help") {
            return """
            你可以这样使用我：

            - 直接发送外文句子，我会给出中文翻译与朗读建议；
            - 发送「把这句话翻译成英文：……」来指定目标语言；
            - 让我「润色」「精简」或「改成更专业的语气」；
            - 在对话翻译页进行面对面的双向交流。

            所有内容都可以复制或分享，也可以点击消息下方的朗读按钮听发音。
            """
        }

        if text.contains("翻译") {
            let candidates = extractQuotedText(from: text) ?? extractAfterTranslate(text)
            if let candidates, !candidates.isBlank {
                let target: AirLanguage = text.contains("英文") || lower.contains("english")
                    ? (AirLanguage.language(for: "en") ?? .auto)
                    : (AirLanguage.language(for: "zh-Hans") ?? .auto)
                do {
                    let output = try await TranslationEngine.shared.translate(text: candidates,
                                                                              source: .auto,
                                                                              target: target,
                                                                              model: TranslationAIModel.model(for: "fluent"))
                    return """
                    **翻译结果**

                    \(output.targetText)

                    \(output.transliteration.map { "发音：\($0)\n" } ?? "")
                    目标语言：\(output.targetLanguage.displayName)

                    \(Self.cardDisclaimer)
                    """
                } catch {
                    return "这句暂时没能翻译出来：\(error.localizedDescription)\n\n你可以换一句话，或手动选择源语言后再试。"
                }
            }
        }

        if text.contains("润色") || text.contains("改写") || text.contains("精简") {
            let candidate = text.components(separatedBy: "：").dropFirst().joined(separator: "：")
            let body = candidate.isBlank ? text : candidate
            return """
            **改写建议**

            \(body.trimmed)

            如果你想要更正式、更口语或更简短的版本，告诉我目标语气即可。

            \(Self.cardDisclaimer)
            """
        }

        if text.contains("什么是") || lower.hasPrefix("what is") || text.contains("什么意思") {
            return """
            这是一个很好的问题。

            简单来说，「\(text.replacingOccurrences(of: "什么是", with: "").replacingOccurrences(of: "？", with: "").trimmed.truncated(to: 24))」通常表示一个具体概念或日常表达。理解它时，可以结合上下文、使用场景和语气来判断。

            如果你愿意，可以把完整句子发给我，我会给出更贴近语境的解释与译法。
            """
        }

        let suggestions = ["你可以把想翻译的句子直接发给我。", "也可以告诉我目标语言，例如「翻译成英文」。", "需要更自然的表达时，试试「润色」或「改写」。"]
        let intro: String
        if history.isEmpty {
            intro = "我明白了。"
        } else {
            intro = "我们继续。"
        }
        return """
        \(intro)关于「\(text.truncated(to: 40))」，当前是离线演示对话，我可以这样帮你：

        \(suggestions.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n"))

        你想先从哪一步开始？
        """
    }

    private func extractQuotedText(from text: String) -> String? {
        let patterns = ["“([^”]+)”", "\"([^\"]+)\"", "「([^」]+)」", "：(.+)$"]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               match.numberOfRanges > 1,
               let range = Range(match.range(at: 1), in: text) {
                let value = String(text[range]).trimmed
                if !value.isEmpty { return value }
            }
        }
        return nil
    }

    private func extractAfterTranslate(_ text: String) -> String? {
        if let range = text.range(of: "翻译") {
            let tail = String(text[range.upperBound...])
                .replacingOccurrences(of: "成英文", with: "")
                .replacingOccurrences(of: "成中文", with: "")
                .replacingOccurrences(of: "：", with: "")
                .replacingOccurrences(of: ":", with: "")
                .trimmed
            return tail.isEmpty ? nil : tail
        }
        return nil
    }

    private func chunks(of text: String) -> [String] {
        var result: [String] = []
        var buffer = ""
        for character in text {
            buffer.append(character)
            if buffer.count >= Int.random(in: 2...6) || character == "\n" {
                result.append(buffer)
                buffer = ""
            }
        }
        if !buffer.isEmpty { result.append(buffer) }
        return result
    }

    // MARK: 追问

    func followUps(for prompt: String) -> [String] {
        let pool = [
            "帮我翻译成英文",
            "这句话还有更自然的说法吗？",
            "请解释一下关键词的意思",
            "可以给我一个例句吗？",
            "把语气改得更正式一些",
            "再简短一点怎么说？",
            "我想练习一段旅行对话",
            "如何用当地语言道谢？",
            "这句话适合商务场合吗？",
            "请慢速朗读一遍"
        ]
        let key = "RandomizedQuestionsUsed"
        var used = UserDefaults.standard.stringArray(forKey: key) ?? []
        var available = pool.filter { !used.contains($0) }
        if available.isEmpty {
            used = []
            available = pool
        }
        let count = min(3, available.count)
        let picked = Array(available.shuffled().prefix(count))
        used.append(contentsOf: picked)
        UserDefaults.standard.set(Array(used.suffix(pool.count)), forKey: key)
        return picked
    }
}

// MARK: - 提示词硬约束（接口契约保留）

enum PromptLibrary {
    static let transliterationNonLatin = """
    Write the pronunciation of the translated text using the characters of the source language.
    Return only the pronunciation, without explanations or quotation marks.
    """

    static let transliterationLatin = """
    Write the pronunciation of the translated text using English characters.
    Return only the pronunciation, without explanations or quotation marks.
    """

    static let contextualMeaning = """
    Return a single column named meaning. The meaning must be one sentence at most.
    Do not add headings or extra commentary.
    """

    static let contextualDictionary = """
    Provide complete homographs, target-language synonyms, plural form, verb form,
    origin and etymology. Use the sections Noun, Verb, Origin, Etymology.
    """

    static let contextualSynonyms = """
    Provide exactly 3 synonyms under Synonyms and exactly 3 antonyms under Antonyms.
    """

    static let contextualExamples = """
    Return strict CSV with at most 3 rows. Do not wrap fields in quotation marks unless required by CSV.
    """

    static let contextualTone = """
    Return exactly 5 rows. The Option order must be Friendly, Professional, Funny, Flirty, Simplified
    with no spaces after commas.
    """

    static let regenerate = """
    Provide another way to say the same sentence as an alternative to "<TRANSLATED_TEXT>".
    Keep the meaning and the target language unchanged.
    """

    static let writing = """
    Output strictly in the source language selected by the user. Do not translate into English.
    Do not wrap the output in quotation marks. If neither tone nor length changed, do not modify the content.
    When the grammar option is fixGrammar, correct spelling and grammar only.
    When regenerating, produce a genuinely new variant and do not repeat the previous wording.
    """

    static let suggestions = """
    Each suggestion must contain no more than 5 words and must not repeat.
    Return exactly the configured number of suggestions, only in the preferred language.
    Return the generated suggestions separated by a vertical bar (|) from their translation.
    """

    static let system = """
    You are a helpful multilingual translation assistant. Answer in the user's language.
    Be concise, accurate and transparent about uncertainty.
    """
}
