import Foundation
import Network

@MainActor
final class NetworkMonitor: ObservableObject {
    enum Connection {
        case wifi
        case cellular
        case wired
        case other
        case offline

        var title: String {
            switch self {
            case .wifi: return "无线局域网"
            case .cellular: return "蜂窝网络"
            case .wired: return "有线网络"
            case .other: return "网络已连接"
            case .offline: return "无网络连接"
            }
        }
    }

    @Published private(set) var connection: Connection = .other
    @Published private(set) var isConnected = true

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.referencetranslator.network")

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                guard let self else { return }
                self.isConnected = path.status == .satisfied
                if path.status != .satisfied {
                    self.connection = .offline
                } else if path.usesInterfaceType(.wifi) {
                    self.connection = .wifi
                } else if path.usesInterfaceType(.cellular) {
                    self.connection = .cellular
                } else if path.usesInterfaceType(.wiredEthernet) {
                    self.connection = .wired
                } else {
                    self.connection = .other
                }
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}

// MARK: - 额度

enum QuotaFeature: String, CaseIterable, Identifiable {
    case aiTranslation
    case contextualInfo
    case writing
    case chat
    case ar
    case conversation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aiTranslation: return "AI 译文变体"
        case .contextualInfo: return "语境信息"
        case .writing: return "写作工具"
        case .chat: return "AI 对话"
        case .ar: return "AR 翻译"
        case .conversation: return "对话翻译"
        }
    }

    var unit: String {
        switch self {
        case .chat: return "条"
        case .conversation: return "次"
        default: return "次"
        }
    }
}

@MainActor
final class QuotaManager: ObservableObject {
    @Published private(set) var revision: Int = 0

    private let defaults = UserDefaults.standard
    private let isProKey = "isProEntitlement"

    init() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uiTestResetQuota") {
            for feature in QuotaFeature.allCases {
                defaults.removeObject(forKey: "quota.\(feature.rawValue).\(dayKey)")
            }
        }
        #endif
    }

    private var dayKey: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    var isPro: Bool { defaults.bool(forKey: isProKey) }

    func limit(for feature: QuotaFeature) -> Int {
        switch feature {
        case .aiTranslation: return RemoteConfig.shared.freeAITranslationsPerDay
        case .contextualInfo: return RemoteConfig.shared.freeContextualInfoPerDay
        case .writing: return RemoteConfig.shared.freeWritingToolsPerDay
        case .chat: return RemoteConfig.shared.freeChatMessagesPerDay
        case .ar: return RemoteConfig.shared.freeARUsesPerDay
        case .conversation: return RemoteConfig.shared.freeConversationSessionsPerDay
        }
    }

    private func storageKey(_ feature: QuotaFeature) -> String {
        "quota.\(feature.rawValue).\(dayKey)"
    }

    func used(_ feature: QuotaFeature) -> Int {
        defaults.integer(forKey: storageKey(feature))
    }

    func remaining(_ feature: QuotaFeature) -> Int {
        if isPro { return Int.max }
        return max(0, limit(for: feature) - used(feature))
    }

    func isAvailable(_ feature: QuotaFeature) -> Bool {
        isPro || remaining(feature) > 0
    }

    @discardableResult
    func consume(_ feature: QuotaFeature) -> Bool {
        guard isAvailable(feature) else { return false }
        if !isPro {
            defaults.set(used(feature) + 1, forKey: storageKey(feature))
        }
        revision += 1
        return true
    }

    func statusText(for feature: QuotaFeature) -> String {
        if isPro { return "会员不限次数" }
        return "今日剩余 \(remaining(feature)) \(feature.unit)"
    }

    func resetAll() {
        for feature in QuotaFeature.allCases {
            defaults.removeObject(forKey: storageKey(feature))
        }
        revision += 1
    }
}

// MARK: - 埋点

final class AnalyticsService {
    static let shared = AnalyticsService()
    private init() {}

    private(set) var events: [String] = []

    func log(_ name: String, _ properties: [String: Any] = [:]) {
        let suffix = properties.isEmpty ? "" : " \(properties)"
        let line = "[\(DateFormatters.list.string(from: Date()))] \(name)\(suffix)"
        events.append(line)
        if events.count > 300 { events.removeFirst(events.count - 300) }
        #if DEBUG
        print("埋点：\(line)")
        #endif
    }
}
