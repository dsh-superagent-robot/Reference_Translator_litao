// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import UIKit
import StoreKit

struct RTSettingsScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @State private var rtShowClearHistory = false
    @State private var rtShowRestoreAlert = false
    @State private var rtShareItem: RTShareItem?
    @State private var rtRestoreMessage: String?
    @State private var rtShowIconSheet = false

    private var rtPreferences: RTPreferences { rtEnvironment.rtPreferences.rtPreferences }

    var body: some View {
        List {
            rtMembershipSection
            rtTranslationSection
            rtAISection
            rtAudioSection
            rtDataSection
            rtAppearanceSection
            rtSupportSection
            rtFooterSection
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("清空全部历史？", isPresented: $rtShowClearHistory, titleVisibility: .visible) {
            Button("清空", role: .destructive) { rtEnvironment.rtClearHistory() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("此操作不可撤销，收藏记录也会一并删除。")
        }
        .alert("恢复购买", isPresented: $rtShowRestoreAlert) {
            Button("好") { rtRestoreMessage = nil }
        } message: {
            Text(rtRestoreMessage ?? "")
        }
        .sheet(item: $rtShareItem) { rtItem in
            RTShareSheet(rtItems: rtItem.rtURL.map { [$0] } ?? [rtItem.rtText])
        }
        .sheet(isPresented: $rtShowIconSheet) {
            RTAppIconSheet()
                .presentationDetents([.medium])
        }
        .task {
            await rtEnvironment.rtStore.rtRefreshEntitlement()
        }
    }

    private var rtMembershipSection: some View {
        Section {
            Button {
                rtEnvironment.rtPresentPaywall()
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.rtHex("#FFD98A"), Color.rtHex("#F5A623")],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                            )
                        Image(systemName: "crown.fill")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 42, height: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rtEnvironment.rtIsPremium ? "Pro 会员" : "升级 Pro 会员")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(rtTheme.rtPrimaryText)
                        Text(rtEnvironment.rtIsPremium ? "已解锁全部高级能力" : "无限 AI 对话、AI 写作与高级模型")
                            .font(.system(size: 11))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                    }
                    Spacer()
                    Text(rtEnvironment.rtIsPremium ? "已订阅" : "查看")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(rtEnvironment.rtIsPremium ? Color.rtHex("#00A88E") : Color.rtHex("#F5A623"))
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.membership")
            Button {
                Task {
                    await rtEnvironment.rtStore.rtRestore()
                    rtRestoreMessage = rtEnvironment.rtStore.rtIsPremium ? "已恢复有效订阅。" : (rtEnvironment.rtStore.rtErrorMessage ?? "未找到可恢复的订阅。")
                    rtShowRestoreAlert = true
                }
            } label: {
                HStack {
                    Text("恢复购买")
                        .foregroundStyle(rtTheme.rtPrimaryText)
                    Spacer()
                    if rtEnvironment.rtStore.rtIsLoading {
                        ProgressView().scaleEffect(0.8)
                    }
                }
                .contentShape(Rectangle())
            }
        }
    }

    private var rtTranslationSection: some View {
        Section("翻译") {
            NavigationLink(value: RTRoute.rtLanguages) {
                RTSettingRow(rtIcon: "globe", rtTitle: "翻译语言", rtDetail: "\(RTLanguageCatalog.rtName(rtCode: rtPreferences.rtSourceLanguage)) → \(RTLanguageCatalog.rtName(rtCode: rtPreferences.rtTargetLanguage))")
            }
            NavigationLink(value: RTRoute.rtModels) {
                RTSettingRow(rtIcon: "cpu", rtTitle: "翻译模型", rtDetail: rtPreferences.rtTranslationModel.rtTitle)
            }
            Toggle(isOn: Binding(
                get: { rtPreferences.rtOnDeviceTranslation },
                set: { rtEnvironment.rtPreferences.rtSetOnDeviceTranslation($0) }
            )) {
                RTSettingRow(rtIcon: "iphone.gen3", rtTitle: "离线翻译", rtDetail: rtPreferences.rtOnDeviceTranslation ? "优先使用端侧语言包" : "使用在线翻译")
            }
            .tint(rtTheme.rtColor(.rtAction))
            NavigationLink(value: RTRoute.rtOfflinePacks) {
                RTSettingRow(rtIcon: "arrow.down.circle", rtTitle: "离线语言包", rtDetail: "下载后可断网翻译")
            }
        }
    }

    private var rtAISection: some View {
        Section("AI 设置") {
            Toggle(isOn: Binding(
                get: { rtPreferences.rtAI.rtContextualization },
                set: { rtEnvironment.rtPreferences.rtSetContextualization($0) }
            )) {
                RTSettingRow(rtIcon: "text.magnifyingglass", rtTitle: "AI 语境化", rtDetail: "展示含义、词典、同义词与例句")
            }
            .tint(rtTheme.rtColor(.rtAction))
            Toggle(isOn: Binding(
                get: { rtPreferences.rtAI.rtTransliteration },
                set: { rtEnvironment.rtPreferences.rtSetAITransliteration($0) }
            )) {
                RTSettingRow(rtIcon: "character.phonetic", rtTitle: "AI 音译", rtDetail: "为译文生成读音")
            }
            .tint(rtTheme.rtColor(.rtAction))
            Toggle(isOn: Binding(
                get: { rtPreferences.rtAI.rtAITranslations },
                set: { rtEnvironment.rtPreferences.rtSetAITranslations($0) }
            )) {
                RTSettingRow(rtIcon: "sparkles", rtTitle: "AI 翻译与建议", rtDetail: "启用替代译文与写作工具")
            }
            .tint(rtTheme.rtColor(.rtAction))
        }
    }

    private var rtAudioSection: some View {
        Section("声音") {
            Toggle(isOn: Binding(
                get: { rtPreferences.rtSoundEffects },
                set: { rtEnvironment.rtPreferences.rtSetSoundEffects($0) }
            )) {
                RTSettingRow(rtIcon: "speaker.wave.2", rtTitle: "音效", rtDetail: "翻译完成时播放提示音")
            }
            .tint(rtTheme.rtColor(.rtAction))
        }
    }

    private var rtDataSection: some View {
        Section("历史与数据") {
            Button {
                rtShowClearHistory = true
            } label: {
                RTSettingRow(rtIcon: "trash", rtTitle: "清空历史", rtDetail: nil, rtDestructive: true)
                    .contentShape(Rectangle())
            }
            Button {
                if let rtURL = RTPDFExporter.rtMakePDF(
                    rtRecords: rtEnvironment.rtSnapshot.rtRecords,
                    rtLanguagePairTitle: "翻译历史"
                ) {
                    rtShareItem = RTShareItem(rtText: rtURL.absoluteString, rtURL: rtURL)
                } else {
                    rtEnvironment.rtShowToast("暂无可导出的翻译记录")
                }
            } label: {
                RTSettingRow(rtIcon: "doc.richtext", rtTitle: "导出全部", rtDetail: "导出为 PDF")
                    .contentShape(Rectangle())
            }
        }
    }

    private var rtAppearanceSection: some View {
        Section("外观") {
            NavigationLink(value: RTRoute.rtTheme) {
                RTSettingRow(rtIcon: "paintpalette", rtTitle: "更换主题", rtDetail: rtPreferences.rtThemeID.rtTitle)
            }
            Button {
                rtShowIconSheet = true
            } label: {
                RTSettingRow(rtIcon: "app.badge", rtTitle: "更换 App 图标", rtDetail: UIApplication.shared.supportsAlternateIcons ? "选择喜欢的图标" : "当前环境不支持")
                    .contentShape(Rectangle())
            }
            .disabled(!UIApplication.shared.supportsAlternateIcons)
            .accessibilityIdentifier("settings.appicon")
        }
    }

    private var rtSupportSection: some View {
        Section("支持与关于") {
            Button {
                let rtText = "我正在使用「翻译软件」，推荐给你：https://apps.apple.com/app/id\(RTServiceConfiguration.rtAppStoreID)"
                rtShareItem = RTShareItem(rtText: rtText)
            } label: {
                RTSettingRow(rtIcon: "square.and.arrow.up", rtTitle: "分享 App", rtDetail: nil)
                    .contentShape(Rectangle())
            }
            Button {
                if let rtScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                    Task { await AppStore.requestReview(in: rtScene) }
                }
            } label: {
                RTSettingRow(rtIcon: "star", rtTitle: "评分", rtDetail: nil)
                    .contentShape(Rectangle())
            }
            NavigationLink(value: RTRoute.rtAbout) {
                RTSettingRow(rtIcon: "info.circle", rtTitle: "关于", rtDetail: "版本 1.0.0")
            }
            NavigationLink(value: RTRoute.rtPrivacy) {
                RTSettingRow(rtIcon: "hand.raised", rtTitle: "隐私与条款", rtDetail: nil)
            }
            Link(destination: URL(string: "mailto:\(RTServiceConfiguration.rtCustomerEmail)")!) {
                RTSettingRow(rtIcon: "envelope", rtTitle: "联系我们", rtDetail: RTServiceConfiguration.rtCustomerEmail)
            }
        }
    }

    private var rtFooterSection: some View {
        Section {
            VStack(spacing: 4) {
                Text("翻译软件")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                Text("版本 1.0.0 (1)")
                    .font(.system(size: 10))
                    .foregroundStyle(rtTheme.rtSecondaryText.opacity(0.7))
                Text("本应用不提供账号登录，所有翻译记录保存在本机。")
                    .font(.system(size: 10))
                    .foregroundStyle(rtTheme.rtSecondaryText.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
    }
}

private struct RTSettingRow: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtIcon: String
    let rtTitle: String
    let rtDetail: String?
    var rtDestructive = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: rtIcon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(rtDestructive ? Color.rtHex("#FF3B30") : rtTheme.rtColor(.rtAction))
                .frame(width: 26)
            Text(rtTitle)
                .font(.system(size: 15))
                .foregroundStyle(rtDestructive ? Color.rtHex("#FF3B30") : rtTheme.rtPrimaryText)
            Spacer()
            if let rtDetail {
                Text(rtDetail)
                    .font(.system(size: 12))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                    .lineLimit(1)
            }
        }
        .frame(minHeight: 40)
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTLanguageSelectionScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @State private var rtIsSource = true
    @State private var rtSearch = ""

    private var rtLanguages: [RTLanguage] {
        var rtValues = RTLanguageCatalog.rtAll
        if rtIsSource { rtValues.insert(RTLanguageCatalog.rtAuto, at: 0) }
        let rtQuery = rtSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtQuery.isEmpty else { return rtValues }
        return rtValues.filter {
            $0.rtName.localizedCaseInsensitiveContains(rtQuery) || $0.rtEnglishName.localizedCaseInsensitiveContains(rtQuery)
        }
    }

    var body: some View {
        List {
            Section {
                Picker("语言类型", selection: $rtIsSource) {
                    Text("源语言").tag(true)
                    Text("目标语言").tag(false)
                }
                .pickerStyle(.segmented)
            }
            Section {
                ForEach(rtLanguages) { rtLanguage in
                    Button {
                        if rtIsSource {
                            rtEnvironment.rtPreferences.rtSetSourceLanguage(rtLanguage.rtCode)
                        } else {
                            rtEnvironment.rtPreferences.rtSetTargetLanguage(rtLanguage.rtCode)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Text(rtLanguage.rtFlag)
                            Text(rtLanguage.rtName)
                                .font(.system(size: 15))
                                .foregroundStyle(rtTheme.rtPrimaryText)
                            Spacer()
                            if (rtIsSource ? rtEnvironment.rtPreferences.rtPreferences.rtSourceLanguage : rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage) == rtLanguage.rtCode {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(rtTheme.rtColor(.rtAction))
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text(rtIsSource ? "选择自动检测后，会识别输入语言并自动翻译。" : "目标语言使用火山引擎文本翻译的 36 种语言。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
        .searchable(text: $rtSearch, prompt: "搜索语言")
        .navigationTitle("翻译语言")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTThemeSelectionScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.colorScheme) private var rtColorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(RTThemeID.allCases, id: \.self) { rtThemeID in
                    Button {
                        rtEnvironment.rtPreferences.rtSetTheme(rtThemeID)
                    } label: {
                        let rtPreview = RTTheme(rtThemeID: rtThemeID, rtColorScheme: rtColorScheme)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(rtThemeID.rtTitle)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(rtPreview.rtPrimaryText)
                                Spacer()
                                if rtEnvironment.rtPreferences.rtPreferences.rtThemeID == rtThemeID {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(rtPreview.rtColor(.rtAction))
                                }
                            }
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(rtPreview.rtColor(.rtAction))
                                    .frame(height: 48)
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(rtPreview.rtColor(.rtBackgroundSecondary))
                                    .frame(height: 48)
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(rtPreview.rtColor(.rtBgStop1))
                                    .frame(height: 48)
                            }
                            Text("品牌色 \(rtThemeID == .rtDefault ? "海洋蓝" : "蜜橘橙")，跟随系统浅色 / 深色外观。")
                                .font(.system(size: 11))
                                .foregroundStyle(rtPreview.rtSecondaryText)
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(rtPreview.rtCard)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .strokeBorder(
                                            rtEnvironment.rtPreferences.rtPreferences.rtThemeID == rtThemeID ? rtPreview.rtColor(.rtAction) : rtPreview.rtSeparator.opacity(0.5),
                                            lineWidth: rtEnvironment.rtPreferences.rtPreferences.rtThemeID == rtThemeID ? 1.6 : 0.5
                                        )
                                )
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(18)
        }
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
        .navigationTitle("更换主题")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTOfflinePacksScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @State private var rtStatuses: [String: RTOfflineModelStatus] = [:]
    @State private var rtBusyCodes: Set<String> = []
    @State private var rtError: String?
    @State private var rtPollTask: Task<Void, Never>?

    private var rtLanguages: [RTLanguage] { RTLanguageCatalog.rtAll }

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "wifi.slash")
                        .foregroundStyle(rtTheme.rtColor(.rtAction))
                    Text("下载语言包后，可在无网络时使用 Google ML Kit 端侧翻译。英语为内置模型，无需下载。")
                        .font(.system(size: 12))
                        .foregroundStyle(rtTheme.rtSecondaryText)
                }
                .padding(.vertical, 4)
            }
            Section("语言包") {
                ForEach(rtLanguages) { rtLanguage in
                    HStack(spacing: 10) {
                        Text(rtLanguage.rtFlag)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rtLanguage.rtName)
                                .font(.system(size: 15))
                                .foregroundStyle(rtTheme.rtPrimaryText)
                            Text(rtLanguage.rtEnglishName)
                                .font(.system(size: 10))
                                .foregroundStyle(rtTheme.rtSecondaryText)
                        }
                        Spacer()
                        let rtStatus = rtStatuses[rtLanguage.rtCode] ?? .rtNotDownloaded
                        switch rtStatus {
                        case .rtDownloaded where rtLanguage.rtCode == "en":
                            Text("内置")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Color.rtHex("#00A88E"))
                        case .rtDownloaded:
                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.rtHex("#00A88E"))
                                Button("删除") {
                                    rtDelete(rtLanguage)
                                }
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(rtTheme.rtColor(.rtStatusError))
                            }
                        case .rtDownloading:
                            HStack(spacing: 6) {
                                ProgressView().scaleEffect(0.7)
                                Text("下载中")
                                    .font(.system(size: 11))
                                    .foregroundStyle(rtTheme.rtSecondaryText)
                            }
                        case .rtNotDownloaded:
                            Button("下载") { rtDownload(rtLanguage) }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(rtTheme.rtColor(.rtAction))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(rtTheme.rtColor(.rtAction).opacity(0.1)))
                        case .rtUnsupported:
                            Text("不支持离线")
                                .font(.system(size: 11))
                                .foregroundStyle(rtTheme.rtSecondaryText)
                        }
                    }
                    .padding(.vertical, 3)
                }
            }
            if let rtError {
                Section {
                    Text(rtError)
                        .font(.system(size: 12))
                        .foregroundStyle(rtTheme.rtColor(.rtStatusError))
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
        .navigationTitle("离线语言包")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await rtRefreshStatuses()
            rtPollTask = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    await rtRefreshStatuses()
                }
            }
        }
        .onDisappear { rtPollTask?.cancel() }
    }

    private func rtRefreshStatuses() async {
        let rtCodes = rtLanguages.map(\.rtCode)
        let rtResult = await RTOfflineTranslationService.rtShared.rtAllStatuses(rtCodes: rtCodes)
        await MainActor.run { rtStatuses = rtResult }
    }

    private func rtDownload(_ rtLanguage: RTLanguage) {
        guard !rtBusyCodes.contains(rtLanguage.rtCode) else { return }
        rtBusyCodes.insert(rtLanguage.rtCode)
        rtError = nil
        Task {
            do {
                try await RTOfflineTranslationService.rtShared.rtDownload(rtLanguageCode: rtLanguage.rtCode)
                await rtRefreshStatuses()
            } catch {
                await MainActor.run { rtError = "\(rtLanguage.rtName)语言包下载失败：\(error.localizedDescription)" }
            }
            await MainActor.run { _ = rtBusyCodes.remove(rtLanguage.rtCode) }
        }
    }

    private func rtDelete(_ rtLanguage: RTLanguage) {
        Task {
            do {
                try await RTOfflineTranslationService.rtShared.rtDelete(rtLanguageCode: rtLanguage.rtCode)
                await rtRefreshStatuses()
            } catch {
                await MainActor.run { rtError = "删除失败：\(error.localizedDescription)" }
            }
        }
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTAboutScreen: View {
    @Environment(\.rtTheme) private var rtTheme
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "character.bubble.fill")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 96, height: 96)
                    .background(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [rtTheme.rtColor(.rtAction), rtTheme.rtColor(.rtAction).opacity(0.6)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                            )
                    )
                Text("翻译软件")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                Text("版本 1.0.0 (1)")
                    .font(.system(size: 12))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                VStack(alignment: .leading, spacing: 12) {
                    Text("多模态翻译应用")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(rtTheme.rtPrimaryText)
                    Text("支持文本、图片、语音与对话翻译，并集成 AI 对话、写作润色与语境信息。默认在线翻译由火山引擎提供，离线翻译由 Google ML Kit 提供。")
                        .font(.system(size: 13))
                        .foregroundStyle(rtTheme.rtSecondaryText)
                        .lineSpacing(4)
                    Divider().overlay(rtTheme.rtSeparator)
                    HStack {
                        Text("开发者")
                        Spacer()
                        Text("litao")
                    }
                    HStack {
                        Text("客服邮箱")
                        Spacer()
                        Text(RTServiceConfiguration.rtCustomerEmail)
                    }
                    HStack {
                        Text("隐私政策")
                        Spacer()
                        Link("查看", destination: RTServiceConfiguration.rtPrivacyURL)
                    }
                }
                .font(.system(size: 13))
                .foregroundStyle(rtTheme.rtPrimaryText)
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(rtTheme.rtCard))
                Text("翻译结果仅供学习与交流参考，请勿用于正式法律或医疗用途。")
                    .font(.system(size: 11))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(20)
        }
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTPrivacyScreen: View {
    @Environment(\.rtTheme) private var rtTheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("隐私与条款")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                Text("我们致力于保护你的隐私。")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                rtParagraph("1. 翻译内容", "你输入的文本、拍摄的图片与语音仅用于提供翻译服务。在线翻译请求会发送至火山引擎、百度图片翻译与 AI 服务；离线翻译在设备本地完成。")
                rtParagraph("2. 本地数据", "翻译历史与收藏保存在本机应用沙盒内，不提供应用账号，也不会跨设备同步。你可以随时在设置中清空历史。")
                rtParagraph("3. 权限", "相机用于拍摄需要翻译的文字；麦克风与语音识别用于语音翻译；相册用于选择图片。你可以在系统设置中随时关闭这些权限。")
                rtParagraph("4. 订阅", "订阅由 App Store 处理，我们不会获取你的支付信息。你可以随时在系统设置中管理或取消订阅。")
                HStack(spacing: 14) {
                    Link("完整隐私政策", destination: RTServiceConfiguration.rtPrivacyURL)
                    Link("使用条款", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/") ?? RTServiceConfiguration.rtPrivacyURL)
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(rtTheme.rtColor(.rtAction))
            }
            .padding(20)
        }
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
        .navigationTitle("隐私与条款")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func rtParagraph(_ rtTitle: String, _ rtBody: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(rtTitle)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(rtTheme.rtPrimaryText)
            Text(rtBody)
                .font(.system(size: 13))
                .foregroundStyle(rtTheme.rtSecondaryText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTModelSelectionScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme

    var body: some View {
        List {
            Section {
                ForEach(RTTranslationModel.allCases, id: \.self) { rtModel in
                    Button {
                        if rtModel.rtIsPremium && !rtEnvironment.rtIsPremium {
                            rtEnvironment.rtRequestPremium {
                                rtEnvironment.rtPreferences.rtSetModel(rtModel)
                            }
                        } else {
                            rtEnvironment.rtPreferences.rtSetModel(rtModel)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: rtModel == .rtVolcano ? "flame.fill" : "sparkles")
                                .foregroundStyle(rtModel == .rtVolcano ? Color.rtHex("#FF6B35") : Color.rtHex("#7C4DFF"))
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(rtModel.rtTitle)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(rtTheme.rtPrimaryText)
                                    if rtModel.rtIsPremium {
                                        Text("PRO")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(Color.rtHex("#F5A623")))
                                    }
                                }
                                Text(rtModel.rtSubtitle)
                                    .font(.caption)
                                    .foregroundStyle(rtTheme.rtSecondaryText)
                            }
                            Spacer()
                            if rtEnvironment.rtPreferences.rtPreferences.rtTranslationModel == rtModel {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(rtTheme.rtColor(.rtAction))
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("model.\(rtModel.rawValue)")
                    .accessibilityValue(rtEnvironment.rtPreferences.rtPreferences.rtTranslationModel == rtModel ? "已选择" : "未选择")
                }
            } footer: {
                Text("默认在线翻译使用火山引擎文本翻译；DeepSeek 与豆包为 AI 翻译模型，需要有效订阅。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
        .navigationTitle("翻译模型")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTAppIconSheet: View {
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    @State private var rtError: String?

    private struct RTIconOption: Identifiable {
        let id: String
        let rtName: String?
        let rtTitle: String
        let rtPreview: String
    }

    private let rtOptions: [RTIconOption] = [
        .init(id: "default", rtName: nil, rtTitle: "默认", rtPreview: "IconPreviewDefault"),
        .init(id: "blue", rtName: "AppIcon-AlternateBlue", rtTitle: "深海蓝", rtPreview: "IconPreviewBlue"),
        .init(id: "sunset", rtName: "AppIcon-AlternateSunset", rtTitle: "日落橙", rtPreview: "IconPreviewSunset")
    ]

    var body: some View {
        VStack(spacing: 18) {
            Capsule().fill(rtTheme.rtSeparator).frame(width: 38, height: 5)
                .padding(.top, 10)
            Text("应用图标")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(rtTheme.rtPrimaryText)
            Text("选择后由系统确认并切换，可随时恢复默认图标。")
                .font(.system(size: 12))
                .foregroundStyle(rtTheme.rtSecondaryText)
                .multilineTextAlignment(.center)
            HStack(spacing: 16) {
                ForEach(rtOptions) { rtOption in
                    Button {
                        rtSelect(rtOption)
                    } label: {
                        VStack(spacing: 8) {
                            Image(rtOption.rtPreview)
                                .resizable()
                                .frame(width: 72, height: 72)
                                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                                        .strokeBorder(rtCurrent(rtOption) ? rtTheme.rtColor(.rtAction) : Color.clear, lineWidth: 2.4)
                                )
                            Text(rtOption.rtTitle)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(rtTheme.rtPrimaryText)
                            if rtCurrent(rtOption) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 15))
                                    .foregroundStyle(rtTheme.rtColor(.rtAction))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("icon.\(rtOption.id)")
                    .accessibilityValue(rtCurrent(rtOption) ? "已选择" : "未选择")
                }
            }
            .padding(.horizontal, 16)
            if let rtError {
                Text(rtError)
                    .font(.system(size: 12))
                    .foregroundStyle(rtTheme.rtColor(.rtStatusError))
            }
            Spacer()
        }
        .padding(.horizontal, 18)
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
    }

    private func rtCurrent(_ rtOption: RTIconOption) -> Bool {
        UIApplication.shared.alternateIconName == rtOption.rtName
    }

    private func rtSelect(_ rtOption: RTIconOption) {
        guard UIApplication.shared.supportsAlternateIcons else {
            rtError = "当前环境不支持切换应用图标"
            return
        }
        guard !rtCurrent(rtOption) else { return }
        UIApplication.shared.setAlternateIconName(rtOption.rtName) { rtChangeError in
            Task { @MainActor in
                if let rtChangeError {
                    rtError = "图标切换失败：\(rtChangeError.localizedDescription)"
                } else {
                    rtDismiss()
                }
            }
        }
    }
}
