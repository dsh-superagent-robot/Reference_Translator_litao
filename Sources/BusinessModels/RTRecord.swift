// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

enum RTOrigin: String, Codable, CaseIterable, Sendable {
    case rtText
    case rtCamera
    case rtVoice
    case rtConversation
    case rtAI

    var rtTitle: String {
        switch self {
        case .rtText: "文本"
        case .rtCamera: "相机"
        case .rtVoice: "语音"
        case .rtConversation: "对话"
        case .rtAI: "AI"
        }
    }
}

struct RTRecord: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var rtSourceText: String
    var rtTargetText: String
    var rtSourceLanguage: String
    var rtTargetLanguage: String
    var rtTransliteration: String?
    var rtMeaning: String?
    var rtIsFavorite: Bool
    var rtOrigin: RTOrigin
    var rtCreatedAt: Date
    var rtUpdatedAt: Date

    init(
        id: UUID = UUID(),
        rtSourceText: String,
        rtTargetText: String,
        rtSourceLanguage: String,
        rtTargetLanguage: String,
        rtTransliteration: String? = nil,
        rtMeaning: String? = nil,
        rtIsFavorite: Bool = false,
        rtOrigin: RTOrigin = .rtText,
        rtCreatedAt: Date = Date(),
        rtUpdatedAt: Date = Date()
    ) {
        self.id = id
        self.rtSourceText = rtSourceText
        self.rtTargetText = rtTargetText
        self.rtSourceLanguage = rtSourceLanguage
        self.rtTargetLanguage = rtTargetLanguage
        self.rtTransliteration = rtTransliteration
        self.rtMeaning = rtMeaning
        self.rtIsFavorite = rtIsFavorite
        self.rtOrigin = rtOrigin
        self.rtCreatedAt = rtCreatedAt
        self.rtUpdatedAt = rtUpdatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case rtSourceText = "sourceText"
        case rtTargetText = "targetText"
        case rtSourceLanguage = "sourceLanguage"
        case rtTargetLanguage = "targetLanguage"
        case rtTransliteration = "transliteration"
        case rtMeaning = "meaning"
        case rtIsFavorite = "isFavorite"
        case rtOrigin = "origin"
        case rtCreatedAt = "createdAt"
        case rtUpdatedAt = "updatedAt"
    }
}
