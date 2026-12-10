import Foundation

// MARK: - 远程配置读取层
//
// 原应用的所有 *_key 都是接口契约。新应用不重建后台，统一在这里提供
// 一个可被 UserDefaults 覆盖的读取层；无下发时使用需求文档 §19 的建议默认值。

final class RemoteConfig {
    static let shared = RemoteConfig()

    private let defaults = UserDefaults.standard
    private let overridePrefix = "remoteConfig."

    private init() {}

    func bool(_ key: String, default fallback: Bool) -> Bool {
        if let value = defaults.object(forKey: overridePrefix + key) as? Bool { return value }
        return fallback
    }

    func int(_ key: String, default fallback: Int) -> Int {
        if let value = defaults.object(forKey: overridePrefix + key) as? Int { return value }
        return fallback
    }

    func double(_ key: String, default fallback: Double) -> Double {
        if let value = defaults.object(forKey: overridePrefix + key) as? Double { return value }
        return fallback
    }

    func string(_ key: String, default fallback: String) -> String {
        if let value = defaults.object(forKey: overridePrefix + key) as? String { return value }
        return fallback
    }

    func override(_ key: String, _ value: Any?) {
        defaults.set(value, forKey: overridePrefix + key)
    }

    // MARK: AI 能力开关

    var displayAITranslation: Bool { bool("display_ai_translations", default: true) }
    var displayRegenerate: Bool { bool("display_regenerate", default: true) }
    var displayContextualInfo: Bool { bool("display_contextual_info", default: true) }
    var aiTransliteration: Bool { bool("ai_transliteration", default: true) }
    var displayAIVoices: Bool { bool("display_ai_voices", default: true) }
    var displayCameraToolbar: Bool { bool("display_camera_toolbar", default: true) }

    var contextualInfoCategories: [ContextualInfoCategory] {
        let raw = defaults.array(forKey: overridePrefix + "contextual_info_categories") as? [String]
            ?? ["examples", "synonyms", "dictionary"]
        return raw.compactMap(ContextualInfoCategory.init(rawValue:))
    }

    var defaultModelTitle: String { string("text_translation_default_model_title", default: "标准翻译") }
    var maxTextLength: Int { int("text_translation_max_length", default: 5000) }
    var translationTimeout: TimeInterval { TimeInterval(int("timeout_duration_for_translations", default: 30)) }
    var contextualInfoTimeout: TimeInterval { TimeInterval(int("timeout_duration_for_contextual_info", default: 15)) }

    var suggestionsCount: Int { max(1, int("ai_suggestions_count", default: 3)) }
    var suggestionsLanguage: String { string("ai_suggestions_language", default: "target") }
    var suggestionsTranslated: Bool { bool("ai_suggestions_translated", default: true) }
    var suggestionsDisplayPolicy: String { string("ai_suggestions_display_policy", default: "untilFirstTranslation") }

    var aiModel: String { string("ai_model", default: "local-fluent") }
    var contextualInfoModel: String { string("contextual_info_model", default: "local-context") }
    var contextualInfoPaidModel: String { string("contextual_info_paid_user_model", default: "local-context-pro") }
    var transliterationModel: String { string("ai_transliteration_model", default: "local-translit") }

    var aiTopP: Double { double("ai_default_top_p", default: 1.0) }
    var aiTemperature: Double { double("ai_default_temperature", default: 0.7) }
    var aiReasoningEffort: String { string("ai_default_reasoning_effort", default: "medium") }

    // MARK: 订阅与额度

    var hasEmbeddedPaywall: Bool { bool("aum_has_embedded_paywall", default: false) }
    var winbackShortcut: Bool { bool("winback_shortcut", default: false) }
    var featureFlagAIVoiceTranslation: Bool { bool("feature_flag_ai_voice_translation", default: false) }
    var featureFlagAIVoiceTranslationNonPro: Bool { bool("feature_flag_ai_voice_translation_non_pro", default: false) }
    var maxFreeAIVoicePreview: Int { int("max_free_ai_voices_preview", default: 1) }
    var aiVoice: String { string("ai_voice", default: "nova") }
    var shouldAddAIVoicePause: Bool { bool("should_add_ai_voice_pause", default: false) }

    var freeChatMessagesPerDay: Int { int("free_chat_messages_per_day", default: 5) }
    var freeAITranslationsPerDay: Int { int("free_ai_translations_per_day", default: 3) }
    var freeContextualInfoPerDay: Int { int("free_contextual_info_per_day", default: 3) }
    var freeWritingToolsPerDay: Int { int("free_writing_tools_per_day", default: 5) }
    var freeARUsesPerDay: Int { int("free_ar_uses_per_day", default: 5) }
    var freeConversationSessionsPerDay: Int { int("free_conversation_sessions_per_day", default: 10) }

    // MARK: 离线与网络

    var onDeviceFirst: Bool { bool("on_device_translation_first", default: true) }
    var downloadFailureMessage: String { string("download_failure_message", default: "下载失败，请稍后重试") }
    var noNetworkBannerDuration: TimeInterval { TimeInterval(int("no_network_banner_duration", default: 3)) }
    var powersyncEnabled: Bool { bool("powersync_is_enabled", default: false) }
    var clearLocalDataOnDisconnect: Bool { bool("powersync_clear_local_data_on_disconnect", default: false) }

    // MARK: 对话

    var conversationVolumeGain: Float { Float(double("conversation_volume_gain", default: 2.2)) }
    var conversationLowVolumeThreshold: Float { Float(double("conversation_min_volume_warning", default: 0.2)) }
    var conversationFeedbackMinEvents: Int { int("conversation_feedback_min_events", default: 1) }
    var conversationFeedbackFrequency: Int { int("conversation_feedback_frequency", default: 1) }
    var conversationHandsfreeInitialPercent: Int { int("conversation_handsfree_initial_percent", default: 100) }
    var conversationHandsfreePerSessionCost: Int { int("conversation_handsfree_session_cost", default: 20) }
    var conversationInactivityTimeout: TimeInterval { TimeInterval(int("conversation_inactivity_timeout", default: 60)) }
    var conversationVADThreshold: Float { Float(double("conversation_vad_threshold", default: 0.02)) }
    var conversationVADInterval: TimeInterval { TimeInterval(double("conversation_vad_interval", default: 0.5)) }

    // MARK: 新闻

    var newsPageSize: Int { int("news_page_size", default: 20) }
    var newsCacheSeconds: TimeInterval { TimeInterval(int("news_cache_seconds", default: 300)) }
    var newsThrottleSeconds: TimeInterval { TimeInterval(double("news_throttle_seconds", default: 3)) }

    // MARK: 评分

    var reviewPromptEnabled: Bool { bool("review_prompt_enabled", default: true) }
}

// MARK: - 语境信息分类

enum ContextualInfoCategory: String, CaseIterable, Identifiable, Codable {
    case meaning
    case dictionary
    case synonyms
    case examples
    case tone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meaning: return "含义"
        case .dictionary: return "词典"
        case .synonyms: return "同义词 / 反义词"
        case .examples: return "例句"
        case .tone: return "语气"
        }
    }

    var systemImage: String {
        switch self {
        case .meaning: return "text.quote"
        case .dictionary: return "book.closed.fill"
        case .synonyms: return "arrow.left.arrow.right"
        case .examples: return "list.bullet.rectangle"
        case .tone: return "theatermasks.fill"
        }
    }
}

// MARK: - 设置存储

@MainActor
final class SettingsStore: ObservableObject {
    enum Key {
        static let sourceLanguage = "sourceLanguageCode"
        static let targetLanguage = "targetLanguageCode"
        static let translationModel = "translationModel"
        static let aiContextualization = "isAiContextualizationEnabled"
        static let aiTransliteration = "isAiTransliterationEnabled"
        static let aiVoices = "isAiVoicesEnabled"
        static let aiTranslations = "isAiTranslationsEnabled"
        static let transliteration = "transliteration"
        static let soundEffects = "soundEffects"
        static let notifications = "pushNotificationsEnabled"
        static let showRecents = "isShowRecentsEnabled"
        static let onDevice = "isOnDeviceTranslationEnabled"
        static let suggestions = "shouldShowSuggestions"
        static let onboarding = "hasCompletedOnboarding"
        static let conversationMode = "AirVoiceTrasnlation.voiceSelectedMode"
        static let feedbackAppeared = "AirVoiceTrasnlation.feedbackAppeared"
        static let privacyAnalytics = "privacy.shareAnalytics"
        static let privacyAds = "privacy.personalizedAds"
        static let privacyPerformance = "privacy.sharePerformance"
        static let appIcon = "selectedAlternateAppIcon"
        static let keyboardAccess = "keyboardAccessGiven"
        static let aiVoicePreviewed = "aiVoicesPreviewedNumber"
        static let lastForcedModel = "lastForcedModel"
        static let facetimeUsername = "facetimeUsername"
        static let downloadingLanguages = "downloadingLanguageCodes"
        static let downloadedLanguages = "downloadedOfflineLanguageCodes"
        static let hasSeenConversationMode = "hasSeenConversationModePicker"
        static let handledDeepLink = "pendingDeepLink"
        static let reviewRequestedVersion = "reviewRequestedVersion"
    }

    private let defaults = UserDefaults.standard

    @Published var sourceLanguageCode: String { didSet { defaults.set(sourceLanguageCode, forKey: Key.sourceLanguage) } }
    @Published var targetLanguageCode: String { didSet { defaults.set(targetLanguageCode, forKey: Key.targetLanguage) } }
    @Published var translationModelID: String { didSet { defaults.set(translationModelID, forKey: Key.translationModel) } }
    @Published var isAiContextualizationEnabled: Bool { didSet { defaults.set(isAiContextualizationEnabled, forKey: Key.aiContextualization) } }
    @Published var isAiTransliterationEnabled: Bool { didSet { defaults.set(isAiTransliterationEnabled, forKey: Key.aiTransliteration) } }
    @Published var isAiVoicesEnabled: Bool { didSet { defaults.set(isAiVoicesEnabled, forKey: Key.aiVoices) } }
    @Published var isAiTranslationsEnabled: Bool { didSet { defaults.set(isAiTranslationsEnabled, forKey: Key.aiTranslations) } }
    @Published var transliteration: Bool { didSet { defaults.set(transliteration, forKey: Key.transliteration) } }
    @Published var soundEffects: Bool { didSet { defaults.set(soundEffects, forKey: Key.soundEffects) } }
    @Published var notificationsEnabled: Bool { didSet { defaults.set(notificationsEnabled, forKey: Key.notifications) } }
    @Published var showRecents: Bool { didSet { defaults.set(showRecents, forKey: Key.showRecents) } }
    @Published var onDeviceTranslation: Bool { didSet { defaults.set(onDeviceTranslation, forKey: Key.onDevice) } }
    @Published var showSuggestions: Bool { didSet { defaults.set(showSuggestions, forKey: Key.suggestions) } }
    @Published var hasCompletedOnboarding: Bool { didSet { defaults.set(hasCompletedOnboarding, forKey: Key.onboarding) } }
    @Published var conversationModeRaw: String { didSet { defaults.set(conversationModeRaw, forKey: Key.conversationMode) } }
    @Published var feedbackAppeared: Bool { didSet { defaults.set(feedbackAppeared, forKey: Key.feedbackAppeared) } }
    @Published var shareAnalytics: Bool { didSet { defaults.set(shareAnalytics, forKey: Key.privacyAnalytics) } }
    @Published var personalizedAds: Bool { didSet { defaults.set(personalizedAds, forKey: Key.privacyAds) } }
    @Published var sharePerformance: Bool { didSet { defaults.set(sharePerformance, forKey: Key.privacyPerformance) } }
    @Published var keyboardAccessGiven: Bool { didSet { defaults.set(keyboardAccessGiven, forKey: Key.keyboardAccess) } }
    @Published var downloadedOfflineLanguageCodes: Set<String> {
        didSet { defaults.set(Array(downloadedOfflineLanguageCodes), forKey: Key.downloadedLanguages) }
    }
    @Published var hasSeenConversationModePicker: Bool { didSet { defaults.set(hasSeenConversationModePicker, forKey: Key.hasSeenConversationMode) } }

    @Published var toast: String?

    init() {
        defaults.register(defaults: [
            Key.sourceLanguage: "en",
            Key.targetLanguage: "zh-Hans",
            Key.translationModel: "standard",
            Key.aiContextualization: true,
            Key.aiTransliteration: true,
            Key.aiVoices: true,
            Key.aiTranslations: true,
            Key.transliteration: false,
            Key.soundEffects: true,
            Key.notifications: false,
            Key.showRecents: true,
            Key.onDevice: true,
            Key.suggestions: true,
            Key.onboarding: false,
            Key.conversationMode: "handsfree",
            Key.feedbackAppeared: false,
            Key.privacyAnalytics: true,
            Key.privacyAds: false,
            Key.privacyPerformance: true,
            Key.keyboardAccess: false,
            Key.hasSeenConversationMode: false
        ])
        sourceLanguageCode = defaults.string(forKey: Key.sourceLanguage) ?? "en"
        targetLanguageCode = defaults.string(forKey: Key.targetLanguage) ?? "zh-Hans"
        translationModelID = defaults.string(forKey: Key.translationModel) ?? "standard"
        isAiContextualizationEnabled = defaults.bool(forKey: Key.aiContextualization)
        isAiTransliterationEnabled = defaults.bool(forKey: Key.aiTransliteration)
        isAiVoicesEnabled = defaults.bool(forKey: Key.aiVoices)
        isAiTranslationsEnabled = defaults.bool(forKey: Key.aiTranslations)
        transliteration = defaults.bool(forKey: Key.transliteration)
        soundEffects = defaults.bool(forKey: Key.soundEffects)
        notificationsEnabled = defaults.bool(forKey: Key.notifications)
        showRecents = defaults.bool(forKey: Key.showRecents)
        onDeviceTranslation = defaults.bool(forKey: Key.onDevice)
        showSuggestions = defaults.bool(forKey: Key.suggestions)
        hasCompletedOnboarding = defaults.bool(forKey: Key.onboarding)
        conversationModeRaw = defaults.string(forKey: Key.conversationMode) ?? "handsfree"
        feedbackAppeared = defaults.bool(forKey: Key.feedbackAppeared)
        shareAnalytics = defaults.bool(forKey: Key.privacyAnalytics)
        personalizedAds = defaults.bool(forKey: Key.privacyAds)
        sharePerformance = defaults.bool(forKey: Key.privacyPerformance)
        keyboardAccessGiven = defaults.bool(forKey: Key.keyboardAccess)
        hasSeenConversationModePicker = defaults.bool(forKey: Key.hasSeenConversationMode)
        let downloaded = defaults.array(forKey: Key.downloadedLanguages) as? [String] ?? []
        downloadedOfflineLanguageCodes = Set(downloaded)
    }

    // MARK: 语言

    var sourceLanguage: AirLanguage {
        get { AirLanguage.language(for: sourceLanguageCode) ?? AirLanguage.language(for: "en")! }
        set { sourceLanguageCode = newValue.code }
    }

    var targetLanguage: AirLanguage {
        get { AirLanguage.language(for: targetLanguageCode) ?? AirLanguage.language(for: "zh-Hans")! }
        set { targetLanguageCode = newValue.code }
    }

    func swapLanguages() {
        let source = sourceLanguageCode
        sourceLanguageCode = targetLanguageCode
        targetLanguageCode = source == AirLanguage.autoCode ? "en" : source
    }

    // MARK: 开关耦合

    func setTransliteration(_ value: Bool) {
        transliteration = value
        if !value && isAiTransliterationEnabled {
            isAiTransliterationEnabled = false
        }
    }

    func setAiTransliteration(_ value: Bool) {
        isAiTransliterationEnabled = value
        if value && !transliteration {
            transliteration = true
        }
    }

    func setConversationMode(_ mode: ConversationMode) {
        conversationModeRaw = mode.rawValue
    }

    var conversationMode: ConversationMode {
        ConversationMode(rawValue: conversationModeRaw) ?? .handsfree
    }

    // MARK: 隐私

    func updatePrivacy(analytics: Bool? = nil, ads: Bool? = nil, performance: Bool? = nil) {
        if let analytics { shareAnalytics = analytics }
        if let ads { personalizedAds = ads }
        if let performance { sharePerformance = performance }
    }
}

enum ConversationMode: String, CaseIterable, Identifiable {
    case handsfree
    case defaultMode

    var id: String { rawValue }

    var title: String {
        switch self {
        case .handsfree: return "免手持模式"
        case .defaultMode: return "手动模式"
        }
    }

    var subtitle: String {
        switch self {
        case .handsfree: return "无需点击或按住设备即可翻译"
        case .defaultMode: return "通过简单的手动操作掌控对话节奏"
        }
    }

    var systemImage: String {
        switch self {
        case .handsfree: return "wave.3.right.circle.fill"
        case .defaultMode: return "hand.tap.fill"
        }
    }
}
