// Architecture: ModelViewUpdate
// Layer: Domain
import Foundation

enum RTThemeID: String, CaseIterable, Codable, Sendable {
    case rtDefault = "default"
    case rtTangerine = "tangerine"

    var rtTitle: String {
        switch self {
        case .rtDefault: "海洋蓝"
        case .rtTangerine: "蜜橘橙"
        }
    }
}

enum RTSuggestionPolicy: String, Codable, Sendable {
    case rtUntilFirstTranslation
    case rtAlways
    case rtOff
}

struct RTPreferences: Codable, Equatable, Sendable {
    var rtSourceLanguage: String
    var rtTargetLanguage: String
    var rtThemeID: RTThemeID
    var rtTranslationModel: RTTranslationModel
    var rtAI: RTAIToggles
    var rtSoundEffects: Bool
    var rtOnDeviceTranslation: Bool
    var rtHasCompletedOnboarding: Bool
    var rtShouldShowSuggestions: Bool
    var rtConversationMode: String
    var rtFeedbackAppeared: Bool
    var rtChatDateKey: String
    var rtChatDailyCount: Int
    var rtWritingDateKey: String
    var rtWritingDailyCount: Int
    var rtTranslationCount: Int
    var rtDidRequestReview: Bool
    var rtLastSeenVersion: String

    init() {
        rtSourceLanguage = RTLanguageCatalog.rtAutoCode
        rtTargetLanguage = "zh"
        rtThemeID = .rtDefault
        rtTranslationModel = .rtVolcano
        rtAI = RTAIToggles()
        rtSoundEffects = true
        rtOnDeviceTranslation = false
        rtHasCompletedOnboarding = false
        rtShouldShowSuggestions = true
        rtConversationMode = "handsfree"
        rtFeedbackAppeared = false
        rtChatDateKey = ""
        rtChatDailyCount = 0
        rtWritingDateKey = ""
        rtWritingDailyCount = 0
        rtTranslationCount = 0
        rtDidRequestReview = false
        rtLastSeenVersion = ""
    }

    private enum CodingKeys: String, CodingKey {
        case rtSourceLanguage = "sourceLanguage"
        case rtTargetLanguage = "targetLanguage"
        case rtThemeID = "theme"
        case rtTranslationModel = "translationModel"
        case rtAI = "aiToggles"
        case rtSoundEffects = "soundEffects"
        case rtOnDeviceTranslation = "onDeviceTranslation"
        case rtHasCompletedOnboarding = "hasCompletedOnboarding"
        case rtShouldShowSuggestions = "showSuggestions"
        case rtConversationMode = "conversationMode"
        case rtFeedbackAppeared = "conversationFeedbackAppeared"
        case rtChatDateKey = "chatDateKey"
        case rtChatDailyCount = "chatDailyCount"
        case rtWritingDateKey = "writingDateKey"
        case rtWritingDailyCount = "writingDailyCount"
        case rtTranslationCount = "translationCount"
        case rtDidRequestReview = "didRequestReview"
        case rtLastSeenVersion = "lastSeenVersion"
    }
}

struct RTAIToggles: Codable, Equatable, Sendable {
    var rtContextualization: Bool
    var rtTransliteration: Bool
    var rtVoices: Bool
    var rtAITranslations: Bool
    var rtTransliterationLegacy: Bool
    var rtDeepThinking: Bool

    init() {
        rtContextualization = true
        rtTransliteration = true
        rtVoices = true
        rtAITranslations = true
        rtTransliterationLegacy = false
        rtDeepThinking = false
    }
}

/// 写入 UserDefaults 的偏好存储；界面通过 ObservableObject 观察。
@MainActor
final class RTPreferencesStore: ObservableObject {
    static let rtShared = RTPreferencesStore()

    @Published private(set) var rtPreferences: RTPreferences
    private let rtDefaults: UserDefaults

    private enum RTKey {
        static let rtPreferences = "rt.preferences.v1"
        static let rtSourceLanguage = "rt.sourceLanguage"
        static let rtTargetLanguage = "rt.targetLanguage"
        static let rtTheme = "appThemeId"
        static let rtModel = "translationModel"
        static let rtContextualization = "isAiContextualizationEnabled"
        static let rtTransliteration = "isAiTransliterationEnabled"
        static let rtVoices = "isAiVoicesEnabled"
        static let rtAITranslations = "isAiTranslationsEnabled"
        static let rtTransliterationLegacy = "transliteration"
        static let rtSound = "soundEffects"
        static let rtOnDevice = "isOnDeviceTranslationEnabled"
        static let rtOnboarding = "rt.hasCompletedOnboarding"
        static let rtSuggestions = "shouldShowSuggestions"
        static let rtConversationMode = "AirVoiceTrasnlation.voiceSelectedMode"
        static let rtFeedback = "AirVoiceTrasnlation.feedbackAppeared"
        static let rtChatCount = "rt.chatDailyCount"
        static let rtChatDate = "rt.chatDateKey"
        static let rtWritingCount = "rt.writingDailyCount"
        static let rtWritingDate = "rt.writingDateKey"
        static let rtTranslationCount = "rt.translationCount"
        static let rtReviewed = "rt.didRequestReview"
    }

    init(rtDefaults: UserDefaults = .standard) {
        self.rtDefaults = rtDefaults
        var rtValue = RTPreferences()
        if let rtData = rtDefaults.data(forKey: RTKey.rtPreferences),
           let rtDecoded = try? JSONDecoder().decode(RTPreferences.self, from: rtData) {
            rtValue = rtDecoded
        }
        // 兼容需求文档列出的独立 UserDefaults 键，并让它们成为权威值。
        if let rtSource = rtDefaults.string(forKey: RTKey.rtSourceLanguage) { rtValue.rtSourceLanguage = rtSource }
        if let rtTarget = rtDefaults.string(forKey: RTKey.rtTargetLanguage) { rtValue.rtTargetLanguage = rtTarget }
        if let rtTheme = rtDefaults.string(forKey: RTKey.rtTheme), let rtParsed = RTThemeID(rawValue: rtTheme) {
            rtValue.rtThemeID = rtParsed
        }
        if let rtModel = rtDefaults.string(forKey: RTKey.rtModel),
           let rtParsed = RTTranslationModel(rawValue: rtModel) {
            rtValue.rtTranslationModel = rtParsed
        }
        if rtDefaults.object(forKey: RTKey.rtContextualization) != nil {
            rtValue.rtAI.rtContextualization = rtDefaults.bool(forKey: RTKey.rtContextualization)
        }
        if rtDefaults.object(forKey: RTKey.rtTransliteration) != nil {
            rtValue.rtAI.rtTransliteration = rtDefaults.bool(forKey: RTKey.rtTransliteration)
        }
        if rtDefaults.object(forKey: RTKey.rtVoices) != nil {
            rtValue.rtAI.rtVoices = rtDefaults.bool(forKey: RTKey.rtVoices)
        }
        if rtDefaults.object(forKey: RTKey.rtTransliterationLegacy) != nil {
            rtValue.rtAI.rtTransliterationLegacy = rtDefaults.bool(forKey: RTKey.rtTransliterationLegacy)
        }
        if rtDefaults.object(forKey: RTKey.rtSound) != nil {
            rtValue.rtSoundEffects = rtDefaults.bool(forKey: RTKey.rtSound)
        }
        if rtDefaults.object(forKey: RTKey.rtOnDevice) != nil {
            rtValue.rtOnDeviceTranslation = rtDefaults.bool(forKey: RTKey.rtOnDevice)
        }
        if rtDefaults.object(forKey: RTKey.rtOnboarding) != nil {
            rtValue.rtHasCompletedOnboarding = rtDefaults.bool(forKey: RTKey.rtOnboarding)
        }
        if let rtMode = rtDefaults.string(forKey: RTKey.rtConversationMode) {
            rtValue.rtConversationMode = rtMode
        }
        if rtDefaults.object(forKey: RTKey.rtFeedback) != nil {
            rtValue.rtFeedbackAppeared = rtDefaults.bool(forKey: RTKey.rtFeedback)
        }
        rtValue.rtChatDailyCount = rtDefaults.integer(forKey: RTKey.rtChatCount)
        rtValue.rtChatDateKey = rtDefaults.string(forKey: RTKey.rtChatDate) ?? ""
        rtValue.rtWritingDailyCount = rtDefaults.integer(forKey: RTKey.rtWritingCount)
        rtValue.rtWritingDateKey = rtDefaults.string(forKey: RTKey.rtWritingDate) ?? ""
        rtValue.rtTranslationCount = rtDefaults.integer(forKey: RTKey.rtTranslationCount)
        rtValue.rtDidRequestReview = rtDefaults.bool(forKey: RTKey.rtReviewed)
        self.rtPreferences = rtValue
        rtPersist()
    }

    func rtResetForUITests() {
        if let rtDomain = Bundle.main.bundleIdentifier {
            rtDefaults.removePersistentDomain(forName: rtDomain)
        }
        rtPreferences = RTPreferences()
        rtPersist()
    }

    func rtUpdate(_ rtMutate: (inout RTPreferences) -> Void) {
        var rtValue = rtPreferences
        rtMutate(&rtValue)
        rtPreferences = rtValue
        rtPersist()
    }

    func rtSetSourceLanguage(_ rtCode: String) {
        rtUpdate { $0.rtSourceLanguage = rtCode }
        rtDefaults.set(rtCode, forKey: RTKey.rtSourceLanguage)
    }

    func rtSetTargetLanguage(_ rtCode: String) {
        rtUpdate { $0.rtTargetLanguage = rtCode }
        rtDefaults.set(rtCode, forKey: RTKey.rtTargetLanguage)
    }

    func rtSetTheme(_ rtTheme: RTThemeID) {
        rtUpdate { $0.rtThemeID = rtTheme }
        rtDefaults.set(rtTheme.rawValue, forKey: RTKey.rtTheme)
    }

    func rtSetModel(_ rtModel: RTTranslationModel) {
        rtUpdate { $0.rtTranslationModel = rtModel }
        rtDefaults.set(rtModel.rawValue, forKey: RTKey.rtModel)
    }

    func rtSetContextualization(_ rtOn: Bool) {
        rtUpdate { $0.rtAI.rtContextualization = rtOn }
        rtDefaults.set(rtOn, forKey: RTKey.rtContextualization)
    }

    func rtSetAITransliteration(_ rtOn: Bool) {
        rtUpdate {
            $0.rtAI.rtTransliteration = rtOn
            if rtOn { $0.rtAI.rtTransliterationLegacy = true }
        }
        rtDefaults.set(rtOn, forKey: RTKey.rtTransliteration)
        rtDefaults.set(rtPreferences.rtAI.rtTransliterationLegacy, forKey: RTKey.rtTransliterationLegacy)
    }

    func rtSetLegacyTransliteration(_ rtOn: Bool) {
        rtUpdate {
            $0.rtAI.rtTransliterationLegacy = rtOn
            if !rtOn { $0.rtAI.rtTransliteration = false }
        }
        rtDefaults.set(rtOn, forKey: RTKey.rtTransliterationLegacy)
        rtDefaults.set(rtPreferences.rtAI.rtTransliteration, forKey: RTKey.rtTransliteration)
    }

    func rtSetAIVoices(_ rtOn: Bool) {
        rtUpdate { $0.rtAI.rtVoices = rtOn }
        rtDefaults.set(rtOn, forKey: RTKey.rtVoices)
        NotificationCenter.default.post(name: .rtAIVoicesChanged, object: nil)
    }

    func rtSetAITranslations(_ rtOn: Bool) {
        rtUpdate { $0.rtAI.rtAITranslations = rtOn }
        rtDefaults.set(rtOn, forKey: RTKey.rtAITranslations)
    }

    func rtSetDeepThinking(_ rtOn: Bool) {
        rtUpdate { $0.rtAI.rtDeepThinking = rtOn }
    }

    func rtSetSoundEffects(_ rtOn: Bool) {
        rtUpdate { $0.rtSoundEffects = rtOn }
        rtDefaults.set(rtOn, forKey: RTKey.rtSound)
        NotificationCenter.default.post(name: .rtSoundEffectsChanged, object: nil)
    }

    func rtSetOnDeviceTranslation(_ rtOn: Bool) {
        rtUpdate { $0.rtOnDeviceTranslation = rtOn }
        rtDefaults.set(rtOn, forKey: RTKey.rtOnDevice)
    }

    func rtSetSuggestions(_ rtOn: Bool) {
        rtUpdate { $0.rtShouldShowSuggestions = rtOn }
        rtDefaults.set(rtOn, forKey: RTKey.rtSuggestions)
    }

    func rtSetConversationMode(_ rtMode: String) {
        rtUpdate { $0.rtConversationMode = rtMode }
        rtDefaults.set(rtMode, forKey: RTKey.rtConversationMode)
    }

    func rtMarkFeedbackAppeared() {
        rtUpdate { $0.rtFeedbackAppeared = true }
        rtDefaults.set(true, forKey: RTKey.rtFeedback)
    }

    func rtCompleteOnboarding() {
        rtUpdate { $0.rtHasCompletedOnboarding = true }
        rtDefaults.set(true, forKey: RTKey.rtOnboarding)
    }

    func rtRegisterTranslationForReview() -> Bool {
        let rtCount = rtPreferences.rtTranslationCount + 1
        rtDefaults.set(rtCount, forKey: RTKey.rtTranslationCount)
        rtUpdate { $0.rtTranslationCount = rtCount }
        if rtCount == 3, !rtPreferences.rtDidRequestReview {
            rtUpdate { $0.rtDidRequestReview = true }
            rtDefaults.set(true, forKey: RTKey.rtReviewed)
            return true
        }
        return false
    }

    func rtConsumeChatAllowance(rtLimit: Int) -> Bool {
        let rtToday = Self.rtDayKey()
        rtUpdate {
            if $0.rtChatDateKey != rtToday {
                $0.rtChatDateKey = rtToday
                $0.rtChatDailyCount = 0
            }
        }
        rtDefaults.set(rtPreferences.rtChatDateKey, forKey: RTKey.rtChatDate)
        if rtPreferences.rtChatDailyCount >= rtLimit { return false }
        let rtNext = rtPreferences.rtChatDailyCount + 1
        rtUpdate { $0.rtChatDailyCount = rtNext }
        rtDefaults.set(rtNext, forKey: RTKey.rtChatCount)
        return true
    }

    func rtChatCount() -> Int {
        let rtToday = Self.rtDayKey()
        if rtPreferences.rtChatDateKey != rtToday { return 0 }
        return rtPreferences.rtChatDailyCount
    }

    func rtConsumeWritingAllowance(rtLimit: Int) -> Bool {
        let rtToday = Self.rtDayKey()
        rtUpdate {
            if $0.rtWritingDateKey != rtToday {
                $0.rtWritingDateKey = rtToday
                $0.rtWritingDailyCount = 0
            }
        }
        rtDefaults.set(rtPreferences.rtWritingDateKey, forKey: RTKey.rtWritingDate)
        if rtPreferences.rtWritingDailyCount >= rtLimit { return false }
        let rtNext = rtPreferences.rtWritingDailyCount + 1
        rtUpdate { $0.rtWritingDailyCount = rtNext }
        rtDefaults.set(rtNext, forKey: RTKey.rtWritingCount)
        return true
    }

    func rtWritingCount() -> Int {
        let rtToday = Self.rtDayKey()
        if rtPreferences.rtWritingDateKey != rtToday { return 0 }
        return rtPreferences.rtWritingDailyCount
    }

    private func rtPersist() {
        guard let rtData = try? JSONEncoder().encode(rtPreferences) else { return }
        rtDefaults.set(rtData, forKey: RTKey.rtPreferences)
    }

    private static func rtDayKey() -> String {
        let rtFormatter = DateFormatter()
        rtFormatter.calendar = Calendar(identifier: .gregorian)
        rtFormatter.locale = Locale(identifier: "zh_CN")
        rtFormatter.dateFormat = "yyyy-MM-dd"
        return rtFormatter.string(from: Date())
    }
}

extension Notification.Name {
    static let rtAIVoicesChanged = Notification.Name("rt.aiVoicesChanged")
    static let rtSoundEffectsChanged = Notification.Name("rt.soundEffectsChanged")
    static let rtOpenDeepLink = Notification.Name("rt.openDeepLink")
    static let rtOpenPaywall = Notification.Name("rt.openPaywall")
}
