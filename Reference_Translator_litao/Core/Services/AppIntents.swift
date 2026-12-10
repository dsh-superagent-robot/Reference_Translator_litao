import AppIntents
import UIKit

// MARK: - App Intents（Siri / 快捷指令）

struct TextTranslationIntent: AppIntent {
    static var title: LocalizedStringResource = "文本翻译"
    static var description = IntentDescription("打开翻译软件并输入文字进行翻译。")
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            if let url = URL(string: "refstranslator://translate") {
                UIApplication.shared.open(url)
            }
        }
        return .result()
    }
}

struct CameraTranslationIntent: AppIntent {
    static var title: LocalizedStringResource = "相机翻译"
    static var description = IntentDescription("打开相机，拍照识别并翻译。")
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            if let url = URL(string: "refstranslator://camera") {
                UIApplication.shared.open(url)
            }
        }
        return .result()
    }
}

struct ConversationTranslationIntent: AppIntent {
    static var title: LocalizedStringResource = "对话翻译"
    static var description = IntentDescription("开始面对面的对话翻译。")
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            if let url = URL(string: "refstranslator://speech") {
                UIApplication.shared.open(url)
            }
        }
        return .result()
    }
}

struct HistoryTranslationIntent: AppIntent {
    static var title: LocalizedStringResource = "翻译历史"
    static var description = IntentDescription("查看已保存的翻译历史。")
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            if let url = URL(string: "refstranslator://history") {
                UIApplication.shared.open(url)
            }
        }
        return .result()
    }
}

struct TranslationAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TextTranslationIntent(),
                    phrases: [
                        "用\(.applicationName)翻译文本",
                        "在\(.applicationName)里翻译一段文字"
                    ],
                    shortTitle: "文本翻译",
                    systemImageName: "character.bubble.fill")
        AppShortcut(intent: CameraTranslationIntent(),
                    phrases: [
                        "用\(.applicationName)拍照翻译",
                        "打开\(.applicationName)相机"
                    ],
                    shortTitle: "拍照翻译",
                    systemImageName: "camera.fill")
        AppShortcut(intent: ConversationTranslationIntent(),
                    phrases: [
                        "用\(.applicationName)开始对话翻译",
                        "在\(.applicationName)里开始对话"
                    ],
                    shortTitle: "对话翻译",
                    systemImageName: "bubble.left.and.bubble.right.fill")
        AppShortcut(intent: HistoryTranslationIntent(),
                    phrases: [
                        "用\(.applicationName)查看翻译历史",
                        "打开\(.applicationName)历史记录"
                    ],
                    shortTitle: "历史记录",
                    systemImageName: "clock.arrow.circlepath")
    }
}
