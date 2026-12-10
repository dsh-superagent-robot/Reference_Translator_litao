import Foundation
import UIKit

// MARK: - App 图标

struct AppIconOption: Identifiable, Hashable {
    let id: String?
    let title: String
    let colors: [String]

    static let all: [AppIconOption] = [
        AppIconOption(id: nil, title: "经典图标", colors: ["007AFF", "5AC8FA"]),
        AppIconOption(id: "Amber", title: "琥珀", colors: ["FFB300", "FF8D28"]),
        AppIconOption(id: "CoralPink", title: "珊瑚粉", colors: ["FF6F91", "FF9671"]),
        AppIconOption(id: "Cyan", title: "青色", colors: ["00C7BE", "32ADE6"]),
        AppIconOption(id: "DarkGray", title: "深灰", colors: ["3A3A3C", "636366"]),
        AppIconOption(id: "Emerald", title: "翡翠", colors: ["00A86B", "34C759"]),
        AppIconOption(id: "Gold", title: "金色", colors: ["D4AF37", "FFCC00"]),
        AppIconOption(id: "Indigo", title: "靛蓝", colors: ["5856D6", "5E5CE6"]),
        AppIconOption(id: "Lavender", title: "薰衣草", colors: ["B57BFF", "CFA8FF"]),
        AppIconOption(id: "LightGreen", title: "浅绿", colors: ["A8E063", "56AB2F"]),
        AppIconOption(id: "Lime", title: "青柠", colors: ["C6FF00", "AEEA00"]),
        AppIconOption(id: "Midnight", title: "午夜", colors: ["0D2034", "1C3D5A"]),
        AppIconOption(id: "Pink", title: "粉色", colors: ["FF2D55", "FF6482"]),
        AppIconOption(id: "Pride", title: "彩虹", colors: ["FF3B30", "FFCC00"]),
        AppIconOption(id: "Purple", title: "紫色", colors: ["AF52DE", "CB30E0"]),
        AppIconOption(id: "Ruby", title: "宝石红", colors: ["C41E3A", "FF3B30"]),
        AppIconOption(id: "Sunset", title: "日落", colors: ["FF8D28", "FF2D55"]),
        AppIconOption(id: "Tangerine", title: "蜜橙", colors: ["FF8D28", "FF9500"]),
        AppIconOption(id: "Trans", title: "跨性别", colors: ["5BCEFA", "F5A9B8"]),
        AppIconOption(id: "Turquoise", title: "绿松石", colors: ["40E0D0", "00C7BE"])
    ]
}

@MainActor
final class AppIconManager: ObservableObject {
    @Published var currentIconName: String?
    @Published var errorMessage: String?
    @Published var isChanging = false

    init() {
        currentIconName = UIApplication.shared.alternateIconName
    }

    var supportsAlternateIcons: Bool {
        UIApplication.shared.supportsAlternateIcons
    }

    func iconImage(for option: AppIconOption) -> UIImage? {
        guard let id = option.id else {
            for name in ["AppIcon60x60@3x", "AppIcon60x60@2x", "AppIcon"] {
                if let url = Bundle.main.url(forResource: name, withExtension: "png"),
                   let image = UIImage(contentsOfFile: url.path) {
                    return image
                }
            }
            return UIImage(named: "AppIcon")
        }
        let candidates = ["Alt-\(id)60x60@2x", "Alt-\(id)60x60@3x", "Alt-\(id)"]
        for name in candidates {
            if let url = Bundle.main.url(forResource: name, withExtension: "png"),
               let image = UIImage(contentsOfFile: url.path) {
                return image
            }
        }
        return nil
    }

    func apply(_ option: AppIconOption) {
        guard supportsAlternateIcons else {
            errorMessage = "此设备不支持更换应用图标。"
            return
        }
        guard !isChanging else { return }
        isChanging = true
        UIApplication.shared.setAlternateIconName(option.id) { [weak self] error in
            Task { @MainActor in
                guard let self else { return }
                self.isChanging = false
                if let error {
                    self.errorMessage = "更换应用图标失败：\(error.localizedDescription)"
                    #if DEBUG
                    NSLog("APP_ICON_FAILED %@ %@", option.id ?? "default", error.localizedDescription)
                    #endif
                } else {
                    self.currentIconName = option.id
                    #if DEBUG
                    NSLog("APP_ICON_OK %@", option.id ?? "default")
                    #endif
                }
            }
        }
    }
}

// MARK: - 深链

enum DeepLinkDestination: Equatable {
    case home
    case translate
    case translation
    case camera
    case speech
    case favorites
    case chat
    case membership
    case history
    case openRateApp
    case keyboardFullAccess
    case keyboardPaywall
    case news
    case unsupported
}

enum DeepLinkManager {
    static let scheme = "refstranslator"

    static func destination(for url: URL) -> DeepLinkDestination? {
        guard let scheme = url.scheme,
              scheme == "refstranslator" || scheme == "com.random.applications.unique" else {
            return nil
        }
        let host = (url.host ?? "").lowercased()
        let path = url.path.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let combined = path.isEmpty ? host : "\(host)/\(path)"

        switch combined {
        case "home", "": return .home
        case "translate": return .translate
        case "translation": return .translation
        case "camera": return .camera
        case "speech": return .speech
        case "favorites", "lswNoFavorites": return .favorites
        case "history", "lswNoHistory": return .history
        case "chat": return .chat
        case "membership", "keyboardPayWall", "keyboard/paywall": return .keyboardPaywall
        case "news": return .news
        case "openRateApp": return .openRateApp
        case "keyboard/settings/fullaccess": return .keyboardFullAccess
        case "lswTranslationDetails": return .unsupported
        default:
            return .unsupported
        }
    }

    /// 兼容旧品牌 scheme 的只读提示：新应用只识别自己的 scheme。
    static func isLegacyScheme(_ url: URL) -> Bool {
        ["wzptranslator", "co.airapps.translatenow", "solutions.wzp.translator"].contains(url.scheme ?? "")
    }
}
