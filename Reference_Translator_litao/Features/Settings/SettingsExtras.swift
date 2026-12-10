import SwiftUI
import UIKit

// MARK: - 条款与隐私

struct TermsAndPrivacyView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager

    private let privacyURL = URL(string: "https://oneridelt.xyz/fanyiruanjian/privacy.html")!
    private let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "条款与隐私", subtitle: "最后更新：2026 年 12 月") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        card(icon: "doc.text.fill", title: "使用条款") {
                            Text("欢迎使用翻译软件。使用本应用即表示你同意本条款。\n\n应用提供文本、拍照、语音、AR 与对话翻译等能力。部分高级功能需要订阅会员。订阅由 App Store 处理，会自动续订，你可以随时在系统订阅管理中取消。\n\n请勿使用本应用处理违法内容，或在法律禁止的场景中依赖自动翻译结果。重要信息请人工复核。")
                        }
                        card(icon: "hand.raised.fill", title: "隐私政策") {
                            Text("本应用无需注册或登录。翻译记录默认只保存在本机，你可以随时在设置中清除。\n\n使用相机、相册、麦克风与语音识别时，系统会先征得你的许可。我们仅在完成对应功能所需的范围内使用这些权限。\n\n当前版本的翻译与 AI 演示能力在设备端完成，不会把你的文本上传到第三方服务。正式服务接入后，隐私政策会更新并再次征得同意。")
                        }
                        card(icon: "slider.horizontal.3", title: "隐私设置") {
                            NavigationLink { PrivacySettingsView() } label: {
                                HStack {
                                    Text("管理分析、广告与性能数据")
                                        .font(.system(size: 12))
                                        .foregroundStyle(theme.contentLabel)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(theme.contentTertiary)
                                }
                                .padding(.top, 4)
                            }
                            .buttonStyle(.plain)
                        }
                        VStack(spacing: 12) {
                            Link("查看完整隐私政策", destination: privacyURL)
                            Link("Apple 标准最终用户许可协议", destination: termsURL)
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.brand)
                        Text("本应用不提供账号登录、注册或退出登录。所有功能无需应用账号即可使用。")
                            .font(.system(size: 10))
                            .foregroundStyle(theme.contentTertiary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(20)
                }
            }
        }
    }

    private func card<Content: View>(icon: String, title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundStyle(theme.brand)
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.contentLabel)
            }
            content()
                .font(.system(size: 12))
                .foregroundStyle(theme.contentSecondary)
                .lineSpacing(4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - 设备详情

struct DeviceDetailsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var settings: SettingsStore

    private var rows: [(String, String)] {
        [
            ("设备型号", UIDevice.current.model),
            ("系统版本", "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"),
            ("应用版本", AppInfo.version),
            ("应用标识", AppInfo.bundleID),
            ("会员状态", store.isPro ? "已开通" : "免费版"),
            ("订阅到期", store.expiryDate.map { DateFormatters.day.string(from: $0) } ?? "—"),
            ("界面语言", "简体中文"),
            ("翻译引擎", "端上离线引擎"),
            ("数据存储", "仅本机"),
            ("账号", "无需登录")
        ]
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "设备详情", subtitle: "诊断信息") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            HStack {
                                Text(row.0)
                                    .font(.system(size: 13))
                                    .foregroundStyle(theme.contentSecondary)
                                Spacer()
                                Text(row.1)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(theme.contentLabel)
                                    .multilineTextAlignment(.trailing)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 13)
                            if index < rows.count - 1 { AirDivider(inset: 16) }
                        }
                    }
                    .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(20)
                }
            }
        }
    }
}

// MARK: - Siri 快捷指令

struct SiriShortcutsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @State private var toast: String?

    private let items: [(String, String, String)] = [
        ("character.bubble.fill", "文本翻译", "输入一段文字并翻译"),
        ("camera.fill", "相机翻译", "拍照识别并翻译"),
        ("bubble.left.and.bubble.right.fill", "对话翻译", "开始面对面双向翻译"),
        ("clock.arrow.circlepath", "翻译历史", "查看保存的翻译记录")
    ]

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "Siri 快捷指令", subtitle: "用语音快速开始翻译") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(spacing: 0) {
                            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                                HStack(spacing: 12) {
                                    Image(systemName: item.0)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(theme.brand)
                                        .frame(width: 36, height: 36)
                                        .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.1).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.contentLabel)
                                        Text(item.2).font(.system(size: 10)).foregroundStyle(theme.contentSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: "waveform")
                                        .font(.system(size: 12))
                                        .foregroundStyle(theme.contentTertiary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                if index < items.count - 1 { AirDivider(inset: 52) }
                            }
                        }
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("如何添加").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.contentSecondary)
                            Text("1. 打开「快捷指令」应用。\n2. 搜索翻译软件，或对 Siri 说「用翻译软件翻译文本」。\n3. 将常用动作添加到主屏幕或锁定屏幕。")
                                .font(.system(size: 12))
                                .foregroundStyle(theme.contentSecondary)
                                .lineSpacing(4)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        Button {
                            if let url = URL(string: "shortcuts://"), UIApplication.shared.canOpenURL(url) {
                                UIApplication.shared.open(url)
                            } else {
                                toast = "未安装「快捷指令」应用"
                            }
                        } label: {
                            HStack {
                                Image(systemName: "square.2.layers.3d")
                                Text("打开快捷指令")
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.brand)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(20)
                }
            }
        }
        .airToast($toast)
    }
}

// MARK: - Apple Watch

struct WatchInfoView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "Apple Watch", subtitle: "手腕上的翻译") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        VStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 30, style: .continuous)
                                    .fill(LinearGradient(colors: [theme.brand, theme.color(.airActionPurple)],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 130, height: 156)
                                    .rotationEffect(.degrees(-8))
                                    .shadow(color: theme.brand.opacity(0.3), radius: 18, y: 10)
                                VStack(spacing: 4) {
                                    Image(systemName: "waveform")
                                        .font(.system(size: 30, weight: .semibold))
                                        .foregroundStyle(.white)
                                    Text("你好")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.white)
                                    Text("Hello")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.white.opacity(0.65))
                                }
                            }
                            Text("用语音在手表上翻译")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(theme.contentLabel)
                            Text("在配对的 Apple Watch 上点击麦克风说话，译文会显示在手腕上并自动朗读。")
                                .font(.system(size: 12))
                                .foregroundStyle(theme.contentSecondary)
                                .multilineTextAlignment(.center)
                                .lineSpacing(3)
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity)
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                        infoRow(icon: "mic.fill", title: "语音输入", text: "手表端仅使用语音输入，自动识别源语言。")
                        infoRow(icon: "character.bubble.fill", title: "双语显示", text: "原文与译文同屏显示，支持朗读。")
                        infoRow(icon: "lock.shield.fill", title: "数据留在设备", text: "手表端不上传翻译历史，也不共享离线包。")
                        infoRow(icon: "applewatch", title: "如何开始", text: "在 iPhone 的 Watch 应用中安装翻译软件，然后在手表上打开并允许麦克风。")
                    }
                    .padding(20)
                }
            }
        }
    }

    private func infoRow(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.brand)
                .frame(width: 34, height: 34)
                .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Text(text).font(.system(size: 11)).foregroundStyle(theme.contentSecondary).lineSpacing(2)
            }
            Spacer()
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - 扩展说明

struct ExtensionInfoView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "小组件与扩展", subtitle: "扩展能力说明") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        extensionRow(icon: "rectangle.3.group", title: "桌面小组件", text: "新闻、历史与收藏小组件依赖独立的 Widget Extension，本构建未包含。")
                        extensionRow(icon: "message.fill", title: "iMessage 贴纸", text: "贴纸依赖独立的 Sticker Extension，本构建未包含。")
                        extensionRow(icon: "keyboard", title: "第三方键盘", text: "键盘扩展本身不在本次构建内；主 App 提供设置引导与键盘会员入口。")
                        extensionRow(icon: "square.2.layers.3d", title: "Siri 快捷指令", text: "已提供文本、相机、对话与历史四个 App Intent。")
                        Button {
                            appState.open(.keyboardGuide)
                        } label: {
                            HStack {
                                Image(systemName: "keyboard")
                                Text("打开键盘设置引导")
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(theme.brand)
                            .padding(14)
                            .background(theme.brand.opacity(0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(20)
                }
            }
        }
    }

    private func extensionRow(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.brand)
                .frame(width: 34, height: 34)
                .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Text(text).font(.system(size: 11)).foregroundStyle(theme.contentSecondary).lineSpacing(2)
            }
            Spacer()
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - 键盘引导

struct KeyboardGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore

    @State private var step = 0

    private let steps: [(String, String, String, String)] = [
        ("keyboard", "添加键盘", "打开「设置 → 通用 → 键盘 → 键盘 → 添加新键盘」，选择「翻译软件」。", "在系统设置中添加"),
        ("checkmark.shield.fill", "允许完全访问", "在键盘列表中点击「翻译软件」，打开「允许完全访问」，以便使用剪贴板与网络能力。", "开启完全访问"),
        ("keyboard.badge.ellipsis", "切换到翻译键盘", "在任意输入框中长按地球键，选择「翻译软件」键盘。", "选择翻译键盘"),
        ("checkmark.circle.fill", "完成", "现在可以在任何应用里直接输入并翻译。主 App 的设置引导已完成。", "开始使用")
    ]

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.contentSecondary)
                            .frame(width: 36, height: 36)
                            .background(theme.inputFill, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭")
                    Spacer()
                    Text("键盘设置引导")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.contentLabel)
                    Spacer()
                    Color.clear.frame(width: 36, height: 36)
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)

                Spacer()
                VStack(spacing: 22) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(theme.brand.opacity(0.09))
                            .frame(height: 220)
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(theme.cardBackground)
                            .frame(width: 230, height: 150)
                            .shadow(color: .black.opacity(0.08), radius: 14, y: 6)
                            .overlay(
                                VStack(spacing: 10) {
                                    Image(systemName: steps[step].0)
                                        .font(.system(size: 44, weight: .light))
                                        .foregroundStyle(theme.brand)
                                    Text(steps[step].1)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(theme.contentLabel)
                                }
                            )
                    }
                    .padding(.horizontal, 28)

                    VStack(spacing: 8) {
                        Text("第 \(step + 1) 步 · \(steps[step].1)")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(theme.contentLabel)
                        Text(steps[step].2)
                            .font(.system(size: 13))
                            .foregroundStyle(theme.contentSecondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)
                            .padding(.horizontal, 30)
                    }

                    HStack(spacing: 6) {
                        ForEach(0..<steps.count, id: \.self) { index in
                            Capsule()
                                .fill(index == step ? theme.brand : theme.contentTertiary.opacity(0.3))
                                .frame(width: index == step ? 20 : 6, height: 6)
                        }
                    }
                }
                Spacer()

                VStack(spacing: 10) {
                    if step > 0 {
                        AirSecondaryButton(title: "上一步", systemImage: "chevron.left") {
                            withAnimation { step -= 1 }
                        }
                    }
                    AirPrimaryButton(title: step == steps.count - 1 ? "完成" : steps[step].3,
                                     systemImage: step == steps.count - 1 ? "checkmark" : "arrow.right") {
                        if step == steps.count - 1 {
                            settings.keyboardAccessGiven = true
                            dismiss()
                        } else {
                            withAnimation { step += 1 }
                        }
                    }
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Text("打开系统设置")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(theme.brand)
                    }
                    .buttonStyle(.plain)
                    Text("键盘扩展作为独立扩展发布；本页面为主 App 内的设置引导。")
                        .font(.system(size: 9))
                        .foregroundStyle(theme.contentTertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
        }
        .onAppear { AnalyticsService.shared.log("Keyboard_Guide_Open") }
    }
}
