import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var appIcon: AppIconManager
    @EnvironmentObject private var speech: SpeechRecognizer
    @EnvironmentObject private var synthesizer: SpeechSynthesizer

    @State private var showModelPicker = false
    @State private var showClearHistory = false
    @State private var showRestoreAlert = false
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var toast: String?

    var body: some View {
        ZStack {
            AirBackgroundView()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    profileCard
                    translationSection
                    aiSection
                    dataSection
                    membershipSection
                    moreSection
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 36)
            }
        }
        .airToast($toast)
        .sheet(isPresented: $showModelPicker) { ModelSelectionSheet() }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .alert("清除历史记录", isPresented: $showClearHistory) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive) {
                history.deleteAll()
                toast = "历史记录已清除"
            }
        } message: {
            Text("这会删除全部翻译历史与收藏，无法撤销。")
        }
        .alert("提示", isPresented: $showRestoreAlert) {
            Button("知道了", role: .cancel) {
                store.restoreMessage = nil
                store.alertMessage = nil
            }
        } message: {
            Text(store.restoreMessage ?? store.alertMessage ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")
            VStack(alignment: .leading, spacing: 1) {
                Text("设置")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text("无需登录 · 偏好保存在本机")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentSecondary)
            }
            Spacer()
        }
        .padding(.top, 4)
    }

    private var profileCard: some View {
        Button {
            appState.open(.membership)
        } label: {
            HStack(spacing: 14) {
                Image(uiImage: appIcon.iconImage(for: AppIconOption.all[0]) ?? UIImage(named: "AppIcon") ?? UIImage())
                    .resizable()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(Color.white.opacity(0.25)))
                VStack(alignment: .leading, spacing: 3) {
                    Text("翻译软件")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                    Text(store.isPro ? "会员权益已生效" : "免费版 · 升级解锁全部能力")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.8))
                    Text("版本 \(AppInfo.version)")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
                Image(systemName: store.isPro ? "crown.fill" : "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(16)
            .background(
                LinearGradient(colors: [theme.color(.airAction), theme.color(.airActionPurple)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: theme.brand.opacity(0.25), radius: 18, y: 8)
        }
        .buttonStyle(.plain)
    }

    private var translationSection: some View {
        settingsSection(title: "翻译") {
            NavigationLink {
                TranslationLanguagesView()
            } label: {
                rowLabel(icon: "globe", title: "翻译语言", detail: "\(settings.sourceLanguage.displayName) → \(settings.targetLanguage.displayName)")
            }
            AirDivider(inset: 52)
            Button { showModelPicker = true } label: {
                rowLabel(icon: "cpu", title: "选择翻译模型", detail: TranslationAIModel.model(for: settings.translationModelID).name)
            }
            .buttonStyle(.plain)
            AirDivider(inset: 52)
            NavigationLink {
                OfflineLanguagesView()
            } label: {
                rowLabel(icon: "arrow.down.circle.fill", title: "离线语言包", detail: "\(settings.downloadedOfflineLanguageCodes.count) 种")
            }
            AirDivider(inset: 52)
            NavigationLink {
                ThemeSettingsView()
            } label: {
                rowLabel(icon: "paintpalette.fill", title: "主题", detail: theme.themeID.title)
            }
            AirDivider(inset: 52)
            NavigationLink {
                AppIconSettingsView()
            } label: {
                rowLabel(icon: "app.dashed", title: "应用图标", detail: "20 款")
            }
        }
    }

    private var aiSection: some View {
        settingsSection(title: "AI 设置") {
            AirToggleRow(icon: "text.magnifyingglass", title: "AI 语境信息", subtitle: "在结果中展示词典、例句与语气", isOn: $settings.isAiContextualizationEnabled)
            AirDivider(inset: 52)
            AirToggleRow(icon: "character.cursor.ibeam", title: "AI 音译", subtitle: "为译文生成发音提示", isOn: Binding(
                get: { settings.isAiTransliterationEnabled },
                set: { settings.setAiTransliteration($0) }
            ))
            AirDivider(inset: 52)
            AirToggleRow(icon: "textformat", title: "音译", subtitle: "普通音译（与 AI 音译联动）", isOn: Binding(
                get: { settings.transliteration },
                set: { settings.setTransliteration($0) }
            ))
            AirDivider(inset: 52)
            AirToggleRow(icon: "waveform", title: "AI 语音", subtitle: "使用更自然的语音朗读", isOn: $settings.isAiVoicesEnabled)
            AirDivider(inset: 52)
            AirToggleRow(icon: "sparkles", title: "AI 译文变体", subtitle: "展示另一种更贴合语境的表达", isOn: $settings.isAiTranslationsEnabled)
            AirDivider(inset: 52)
            AirToggleRow(icon: "clock", title: "显示最近翻译", subtitle: "在首页展示最近记录", isOn: $settings.showRecents)
        }
    }

    private var dataSection: some View {
        settingsSection(title: "数据与外观") {
            Button {
                showClearHistory = true
            } label: {
                rowLabel(icon: "trash", title: "清除历史记录", detail: "\(history.records.count) 条", tint: theme.danger)
            }
            .buttonStyle(.plain)
            AirDivider(inset: 52)
            Button {
                exportAll()
            } label: {
                rowLabel(icon: "square.and.arrow.up", title: "导出全部翻译", detail: "PDF")
            }
            .buttonStyle(.plain)
            AirDivider(inset: 52)
            AirToggleRow(icon: "speaker.wave.2.fill", title: "音效", subtitle: "操作时播放轻提示音", isOn: $settings.soundEffects)
            AirDivider(inset: 52)
            AirToggleRow(icon: "bell.fill", title: "通知", subtitle: "接收学习提醒与订阅提醒", isOn: $settings.notificationsEnabled)
            AirDivider(inset: 52)
            NavigationLink {
                PrivacySettingsView()
            } label: {
                rowLabel(icon: "hand.raised.fill", title: "隐私设置", detail: "3 项")
            }
        }
    }

    private var membershipSection: some View {
        settingsSection(title: "会员与订阅") {
            NavigationLink {
                MembershipView()
            } label: {
                rowLabel(icon: "crown.fill", title: "会员中心", detail: store.isPro ? "已开通" : "升级")
            }
            AirDivider(inset: 52)
            Button {
                Task {
                    await store.restorePurchases()
                    showRestoreAlert = true
                }
            } label: {
                rowLabel(icon: "arrow.clockwise", title: "恢复购买", detail: nil)
            }
            .buttonStyle(.plain)
            AirDivider(inset: 52)
            Button {
                store.manageSubscriptions()
            } label: {
                rowLabel(icon: "creditcard.fill", title: "管理订阅", detail: nil)
            }
            .buttonStyle(.plain)
        }
    }

    private var moreSection: some View {
        settingsSection(title: "更多") {
            NavigationLink { SiriShortcutsView() } label: {
                rowLabel(icon: "square.2.layers.3d", title: "Siri 快捷指令", detail: "4 个")
            }
            AirDivider(inset: 52)
            Button {
                appState.open(.keyboardGuide)
            } label: {
                rowLabel(icon: "keyboard", title: "键盘", detail: "设置引导")
            }
            .buttonStyle(.plain)
            AirDivider(inset: 52)
            NavigationLink { WatchInfoView() } label: {
                rowLabel(icon: "applewatch", title: "Apple Watch", detail: "配对后使用")
            }
            AirDivider(inset: 52)
            NavigationLink { FaceTimeTranslationView() } label: {
                rowLabel(icon: "person.badge.plus", title: "邀请加入 SharePlay", detail: "通话翻译")
            }
            AirDivider(inset: 52)
            NavigationLink { ExtensionInfoView() } label: {
                rowLabel(icon: "rectangle.3.group", title: "小组件与扩展", detail: "说明")
            }
            AirDivider(inset: 52)
            NavigationLink { TermsAndPrivacyView() } label: {
                rowLabel(icon: "doc.text.fill", title: "条款与隐私", detail: nil)
            }
            AirDivider(inset: 52)
            NavigationLink { DeviceDetailsView() } label: {
                rowLabel(icon: "iphone", title: "设备详情", detail: nil)
            }
            AirDivider(inset: 52)
            Button {
                shareItems = [AppInfo.appStoreURL]
                showShare = true
                AnalyticsService.shared.log("Settings_Share_App")
            } label: {
                rowLabel(icon: "square.and.arrow.up", title: "分享应用", detail: nil)
            }
            .buttonStyle(.plain)
            AirDivider(inset: 52)
            Button {
                appState.requestReview()
            } label: {
                rowLabel(icon: "star.bubble.fill", title: "为应用评分", detail: nil)
            }
            .buttonStyle(.plain)
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text("翻译软件 \(AppInfo.version)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(theme.contentSecondary)
            Text("离线翻译在设备端完成 · 无需登录")
                .font(.system(size: 10))
                .foregroundStyle(theme.contentTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.contentSecondary)
                .padding(.leading, 4)
            VStack(spacing: 0) { content() }
                .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.separator.opacity(0.18)))
        }
    }

    private func rowLabel(icon: String, title: String, detail: String?, tint: Color? = nil) -> some View {
        HStack(spacing: 12) {
            AirRowIcon(systemName: icon, color: tint)
            Text(title)
                .font(.system(size: 15))
                .foregroundStyle(tint ?? theme.contentLabel)
            Spacer()
            if let detail {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.contentSecondary)
                    .lineLimit(1)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.contentTertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func exportAll() {
        guard !history.records.isEmpty else {
            toast = "没有可导出的翻译记录"
            return
        }
        if let url = PDFExporter.export(records: history.records, title: "翻译记录") {
            shareItems = [url]
            showShare = true
            AnalyticsService.shared.log("Settings_Export_PDF")
        } else {
            toast = "导出失败，请重试"
        }
    }
}

// MARK: - 翻译语言

struct TranslationLanguagesView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore

    @State private var showSource = false
    @State private var showTarget = false

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "翻译语言", subtitle: "设置默认语言对") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        VStack(spacing: 0) {
                            Button { showSource = true } label: {
                                languageRow(flag: settings.sourceLanguage.flag,
                                            title: "源语言",
                                            value: settings.sourceLanguage.displayName)
                            }
                            .buttonStyle(.plain)
                            AirDivider(inset: 16)
                            HStack {
                                Spacer()
                                Button {
                                    settings.swapLanguages()
                                    Haptics.selection()
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "arrow.up.arrow.down")
                                        Text("交换语言")
                                    }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(theme.brand)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(theme.brand.opacity(0.09), in: Capsule())
                                }
                                .buttonStyle(.plain)
                                Spacer()
                            }
                            .padding(.vertical, 8)
                            AirDivider(inset: 16)
                            Button { showTarget = true } label: {
                                languageRow(flag: settings.targetLanguage.flag,
                                            title: "目标语言",
                                            value: settings.targetLanguage.displayName)
                            }
                            .buttonStyle(.plain)
                        }
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                        HStack(spacing: 10) {
                            Image(systemName: "waveform").foregroundStyle(theme.brand)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("AI 语音").font(.system(size: 14, weight: .medium)).foregroundStyle(theme.contentLabel)
                                Text("与设置页共享同一个开关").font(.system(size: 10)).foregroundStyle(theme.contentSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: $settings.isAiVoicesEnabled).labelsHidden().tint(theme.brand)
                        }
                        .padding(14)
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .padding(20)
                }
            }
        }
        .sheet(isPresented: $showSource) {
            LanguageSelectionSheet(title: "源语言", selection: Binding(get: { settings.sourceLanguage }, set: { settings.sourceLanguage = $0 }), allowsAuto: true)
        }
        .sheet(isPresented: $showTarget) {
            LanguageSelectionSheet(title: "目标语言", selection: Binding(get: { settings.targetLanguage }, set: { settings.targetLanguage = $0 }), allowsAuto: false)
        }
    }

    private func languageRow(flag: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(flag).font(.system(size: 22))
            Text(title).font(.system(size: 15)).foregroundStyle(theme.contentLabel)
            Spacer()
            Text(value).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.contentSecondary)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.contentTertiary)
        }
        .padding(16)
        .contentShape(Rectangle())
    }
}

// MARK: - 通用子页头

struct SettingsSubHeader: View {
    @EnvironmentObject private var theme: ThemeManager
    let title: String
    var subtitle: String?
    var onBack: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 20, weight: .bold)).foregroundStyle(theme.contentLabel)
                if let subtitle {
                    Text(subtitle).font(.system(size: 10)).foregroundStyle(theme.contentSecondary)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }
}
