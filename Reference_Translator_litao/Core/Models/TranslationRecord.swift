import Foundation

// MARK: - 翻译记录（对应原应用 Translation / LanguageStream 模型）

struct TranslationRecord: Identifiable, Codable, Hashable {
    var id: String
    var sourceText: String
    var targetText: String
    var sourceLanguageCode: String
    var targetLanguageCode: String
    var sourceTransliteration: String?
    var targetTransliteration: String?
    var translationVoiceSource: String
    var translationTextSource: String
    var translationCategory: String
    var isFavorite: Bool
    var isSync: Bool
    var dateCreate: Date
    var dateUpdate: Date
    var contextualMeaning: String?
    var personID: String?

    init(id: String = UUID().uuidString,
         sourceText: String,
         targetText: String,
         sourceLanguageCode: String,
         targetLanguageCode: String,
         sourceTransliteration: String? = nil,
         targetTransliteration: String? = nil,
         translationVoiceSource: String = "apple",
         translationTextSource: String = "text",
         translationCategory: String = "general",
         isFavorite: Bool = false,
         isSync: Bool = false,
         dateCreate: Date = Date(),
         dateUpdate: Date = Date(),
         contextualMeaning: String? = nil,
         personID: String? = nil) {
        self.id = id
        self.sourceText = sourceText
        self.targetText = targetText
        self.sourceLanguageCode = sourceLanguageCode
        self.targetLanguageCode = targetLanguageCode
        self.sourceTransliteration = sourceTransliteration
        self.targetTransliteration = targetTransliteration
        self.translationVoiceSource = translationVoiceSource
        self.translationTextSource = translationTextSource
        self.translationCategory = translationCategory
        self.isFavorite = isFavorite
        self.isSync = isSync
        self.dateCreate = dateCreate
        self.dateUpdate = dateUpdate
        self.contextualMeaning = contextualMeaning
        self.personID = personID
    }

    var sourceLanguage: AirLanguage? { AirLanguage.language(for: sourceLanguageCode) }
    var targetLanguage: AirLanguage? { AirLanguage.language(for: targetLanguageCode) }

    var languagePairTitle: String {
        "\(sourceLanguage?.displayName ?? "自动检测") → \(targetLanguage?.displayName ?? "未知")"
    }

    var sourceSnippet: String { sourceText.trimmed.truncated(to: 120) }
    var targetSnippet: String { targetText.trimmed.truncated(to: 120) }

    var sourceKindTitle: String {
        switch translationTextSource {
        case "voice": return "语音"
        case "camera": return "相机"
        case "ar": return "AR"
        case "conversation": return "对话"
        case "news": return "新闻"
        default: return "文本"
        }
    }
}

// MARK: - 历史与收藏仓库

@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var records: [TranslationRecord] = []

    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        let dir = base.appendingPathComponent("ReferenceTranslator", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("history.json")
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? decoder.decode([TranslationRecord].self, from: data) else {
            records = []
            return
        }
        records = decoded.sorted { $0.dateCreate > $1.dateCreate }
    }

    private func persist() {
        do {
            let data = try encoder.encode(records)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("历史记录保存失败：\(error.localizedDescription)")
        }
    }

    func record(id: String) -> TranslationRecord? {
        records.first { $0.id == id }
    }

    @discardableResult
    func add(_ record: TranslationRecord) -> TranslationRecord {
        records.insert(record, at: 0)
        persist()
        return record
    }

    func add(sourceText: String,
             targetText: String,
             sourceLanguageCode: String,
             targetLanguageCode: String,
             targetTransliteration: String? = nil,
             source: String = "text",
             category: String = "general",
             voiceSource: String = "apple",
             meaning: String? = nil) -> TranslationRecord {
        let record = TranslationRecord(sourceText: sourceText,
                                       targetText: targetText,
                                       sourceLanguageCode: sourceLanguageCode,
                                       targetLanguageCode: targetLanguageCode,
                                       targetTransliteration: targetTransliteration,
                                       translationVoiceSource: voiceSource,
                                       translationTextSource: source,
                                       translationCategory: category,
                                       contextualMeaning: meaning)
        return add(record)
    }

    func toggleFavorite(_ record: TranslationRecord) {
        guard let index = records.firstIndex(where: { $0.id == record.id }) else { return }
        records[index].isFavorite.toggle()
        records[index].dateUpdate = Date()
        persist()
    }

    func setFavorite(id: String, value: Bool) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].isFavorite = value
        records[index].dateUpdate = Date()
        persist()
    }

    func delete(id: String) {
        records.removeAll { $0.id == id }
        persist()
    }

    func delete(ids: Set<String>) {
        records.removeAll { ids.contains($0.id) }
        persist()
    }

    func deleteAll() {
        records.removeAll()
        persist()
    }

    func updateMeaning(id: String, meaning: String) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].contextualMeaning = meaning
        records[index].dateUpdate = Date()
        persist()
    }

    func recent(limit: Int = 5) -> [TranslationRecord] {
        Array(records.prefix(limit))
    }

    func favorites() -> [TranslationRecord] {
        records.filter { $0.isFavorite }
    }

    func search(_ text: String, favoritesOnly: Bool = false) -> [TranslationRecord] {
        var result = favoritesOnly ? records.filter(\.isFavorite) : records
        let query = text.trimmed
        if !query.isEmpty {
            result = result.filter {
                $0.sourceText.localizedCaseInsensitiveContains(query) ||
                $0.targetText.localizedCaseInsensitiveContains(query) ||
                $0.languagePairTitle.localizedCaseInsensitiveContains(query)
            }
        }
        return result
    }
}
