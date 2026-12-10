import SwiftUI
import StoreKit

// MARK: - 路由

enum AppRoute: Hashable {
    case translate
    case translateSpeaking
    case camera
    case ar
    case conversation
    case chat
    case history
    case favorites
    case news
    case newsArticle(String)
    case readingMode(String)
    case expandedTranslation(String)
    case membership
    case settings
    case keyboardGuide
    case faceTime
    case theme
    case appIcons
}

// MARK: - 付费墙上下文

struct PaywallContext: Identifiable, Equatable {
    enum Source: String {
        case onboarding
        case membership
        case chatLimit
        case feature
        case quota
        case keyboard
        case welcome
    }

    let id = UUID()
    var source: Source = .feature
    var featureTitle: String?

    var headline: String {
        switch source {
        case .onboarding, .welcome: return "欢迎使用翻译软件"
        case .membership: return "升级会员，畅享全部能力"
        case .chatLimit: return "今日免费对话次数已用完"
        case .quota: return "\(featureTitle ?? "免费额度")已用完"
        case .keyboard: return "解锁键盘高级能力"
        case .feature: return "解锁\(featureTitle ?? "高级功能")"
        }
    }
}

// MARK: - 全局状态

@MainActor
final class AppState: ObservableObject {
    @Published var path: [AppRoute] = []
    @Published var isSideMenuOpen = false
    @Published var paywall: PaywallContext?
    @Published var toast: String?
    @Published var translationPrefill: String?
    @Published var showOfflineBanner = false

    init() {
        #if DEBUG
        // 仅用于自动化验证：通过启动参数直接打开指定页面。
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-uiTestRoute"), index + 1 < args.count {
            let route = args[index + 1]
            switch route {
            case "translate": path = [.translate]
            case "translateSpeaking": path = [.translateSpeaking]
            case "camera": path = [.camera]
            case "ar": path = [.ar]
            case "conversation": path = [.conversation]
            case "chat": path = [.chat]
            case "history": path = [.history]
            case "favorites": path = [.favorites]
            case "news": path = [.news]
            case "membership": path = [.membership]
            case "settings": path = [.settings]
            case "keyboard": path = [.keyboardGuide]
            case "faceTime": path = [.faceTime]
            case "theme": path = [.theme]
            case "appIcons": path = [.appIcons]
            default: break
            }
        }
        if let index = args.firstIndex(of: "-uiTestPaywall"), index + 1 < args.count {
            let source = args[index + 1]
            paywall = PaywallContext(source: source == "membership" ? .membership : .feature,
                                     featureTitle: "AI 译文")
        }
        if let index = args.firstIndex(of: "-uiTestPrefill"), index + 1 < args.count {
            translationPrefill = args[index + 1]
        }
        #endif
    }

    func open(_ route: AppRoute, reset: Bool = false) {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #if DEBUG
        NSLog("OPEN_ROUTE %@ reset=%d", String(describing: route), reset ? 1 : 0)
        #endif
        if reset {
            path = [route]
        } else if path.last != route {
            path.append(route)
        }
        isSideMenuOpen = false
    }

    func goHome() {
        path.removeAll()
        isSideMenuOpen = false
    }

    func popToRoot() {
        path.removeAll()
    }

    func showPaywall(_ context: PaywallContext) {
        AnalyticsService.shared.log("PayWall_Appeared", ["source": context.source.rawValue])
        paywall = context
    }

    func dismissPaywall() {
        AnalyticsService.shared.log("PayWall_Dismissed", ["source": paywall?.source.rawValue ?? "unknown"])
        paywall = nil
    }

    func requestReview() {
        if let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) {
            SKStoreReviewController.requestReview(in: scene)
        }
    }

    func handle(url: URL, settings: SettingsStore) {
        if DeepLinkManager.isLegacyScheme(url) {
            toast = "该链接属于旧版应用，暂不支持。"
            return
        }
        guard let destination = DeepLinkManager.destination(for: url) else { return }
        AnalyticsService.shared.log("DeepLink_Open", ["destination": "\(destination)"])
        switch destination {
        case .home:
            goHome()
        case .translate:
            open(.translate, reset: true)
        case .translation:
            open(.history, reset: true)
        case .camera:
            open(.camera, reset: true)
        case .speech:
            open(.translateSpeaking, reset: true)
        case .favorites:
            open(.favorites, reset: true)
        case .chat:
            open(.chat, reset: true)
        case .membership, .keyboardPaywall:
            if settings.hasCompletedOnboarding {
                showPaywall(PaywallContext(source: .keyboard))
            } else {
                settings.hasCompletedOnboarding = true
                showPaywall(PaywallContext(source: .keyboard))
            }
        case .history:
            open(.history, reset: true)
        case .news:
            open(.news, reset: true)
        case .openRateApp:
            requestReview()
        case .keyboardFullAccess:
            open(.keyboardGuide, reset: true)
        case .unsupported:
            toast = "暂不支持该链接。"
        }
    }
}
