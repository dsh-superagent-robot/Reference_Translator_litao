// Architecture: ModelViewUpdate
// Layer: Application
import AppIntents
import UIKit
import Foundation

enum RTIntentDeepLink {
    @MainActor
    static func rtOpen(_ rtPath: String) {
        guard let rtURL = URL(string: "translatelitao://\(rtPath)") else { return }
        NotificationCenter.default.post(name: .rtOpenDeepLink, object: rtURL)
    }
}

struct RTTextIntent: AppIntent {
    static let title: LocalizedStringResource = "文本翻译"
    static let description = IntentDescription("打开文本翻译页面。")
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await RTIntentDeepLink.rtOpen("translate")
        return .result()
    }
}

struct RTCameraIntent: AppIntent {
    static let title: LocalizedStringResource = "拍照翻译"
    static let description = IntentDescription("打开相机拍照翻译。")
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await RTIntentDeepLink.rtOpen("camera")
        return .result()
    }
}

struct RTConversationIntent: AppIntent {
    static let title: LocalizedStringResource = "对话翻译"
    static let description = IntentDescription("打开对话翻译页面。")
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await RTIntentDeepLink.rtOpen("conversation")
        return .result()
    }
}

struct RTHistoryIntent: AppIntent {
    static let title: LocalizedStringResource = "翻译历史"
    static let description = IntentDescription("查看翻译历史。")
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await RTIntentDeepLink.rtOpen("translation")
        return .result()
    }
}

struct RTAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: RTTextIntent(),
            phrases: ["用 \(.applicationName) 翻译文字", "在 \(.applicationName) 中开始翻译"],
            shortTitle: "文本翻译",
            systemImageName: "text.bubble.fill"
        )
        AppShortcut(
            intent: RTCameraIntent(),
            phrases: ["用 \(.applicationName) 拍照翻译"],
            shortTitle: "拍照翻译",
            systemImageName: "camera.fill"
        )
        AppShortcut(
            intent: RTConversationIntent(),
            phrases: ["用 \(.applicationName) 开始对话翻译"],
            shortTitle: "对话翻译",
            systemImageName: "person.2.wave.2.fill"
        )
        AppShortcut(
            intent: RTHistoryIntent(),
            phrases: ["查看 \(.applicationName) 的翻译历史"],
            shortTitle: "翻译历史",
            systemImageName: "clock.arrow.circlepath"
        )
    }
}
