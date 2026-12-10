import SwiftUI
import UIKit

// MARK: - 会员中心

struct MembershipView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore
    @State private var showRestoreAlert = false

    private var expiryText: String {
        guard let expiry = store.expiryDate else { return "自动续订，可随时取消" }
        return "有效期至 \(DateFormatters.day.string(from: expiry))"
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    SettingsSubHeader(title: "会员中心", subtitle: "无需登录，订阅由 App Store 管理") { dismiss() }
                    hero
                    benefits
                    comparison
                    purchaseActions
                    legal
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 36)
            }
        }
        .alert("提示", isPresented: $showRestoreAlert) {
            Button("知道了", role: .cancel) {
                store.restoreMessage = nil
            }
        } message: {
            Text(store.restoreMessage ?? "没有找到可恢复的订阅。")
        }
        .onAppear {
            AnalyticsService.shared.log("Membership_Open")
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                ZStack {
                    Circle().fill(.white.opacity(0.20)).frame(width: 52, height: 52)
                    Image(systemName: "crown.fill")
                        .font(.system(size: 23, weight: .semibold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("翻译软件会员")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                    Text(store.isPro ? "会员权益已生效" : "解锁全部高级能力")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.8))
                }
                Spacer()
                Text(store.isPro ? "会员版" : "免费版")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(store.isPro ? theme.brand : .white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(store.isPro ? Color.white : Color.white.opacity(0.2), in: Capsule())
            }
            Text(expiryText)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.75))
            HStack(spacing: 8) {
                featureTag("无限翻译")
                featureTag("AI 能力")
                featureTag("离线语言包")
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [theme.color(.airAction), theme.color(.airActionPurple), theme.color(.airActionIndigo)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: theme.brand.opacity(0.28), radius: 22, y: 10)
    }

    private func featureTag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(.white.opacity(0.18), in: Capsule())
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("会员权益").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.contentSecondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                benefit("infinity", "无限翻译", "不受每日次数限制")
                benefit("sparkles", "AI 译文与语境", "更自然的表达与解释")
                benefit("character.book.closed.fill", "离线语言包", "无网络也能翻译")
                benefit("waveform", "AI 语音", "更自然的朗读")
                benefit("square.and.arrow.up", "PDF 导出", "整理与分享译文")
                benefit("bolt.fill", "优先生成", "更快的响应体验")
            }
        }
    }

    private func benefit(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.brand)
                .frame(width: 36, height: 36)
                .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Text(subtitle).font(.system(size: 9)).foregroundStyle(theme.contentSecondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var comparison: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("功能对比").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.contentSecondary)
                Spacer()
                Text("免费").font(.system(size: 10)).foregroundStyle(theme.contentTertiary).frame(width: 50)
                Text("会员").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.brand).frame(width: 50)
            }
            ForEach(["每日翻译次数", "AI 译文变体", "语境信息", "写作工具", "AR 与对话额度"], id: \.self) { item in
                HStack {
                    Text(item).font(.system(size: 12)).foregroundStyle(theme.contentLabel)
                    Spacer()
                    Text("有限").font(.system(size: 10)).foregroundStyle(theme.contentTertiary).frame(width: 50)
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(theme.brand).frame(width: 50)
                }
                .padding(.vertical, 7)
                if item != "AR 与对话额度" { AirDivider(inset: 0) }
            }
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var purchaseActions: some View {
        VStack(spacing: 10) {
            if store.isPro {
                AirPrimaryButton(title: "管理订阅", systemImage: "creditcard.fill") {
                    store.manageSubscriptions()
                }
                AirSecondaryButton(title: "恢复购买", systemImage: "arrow.clockwise") {
                    Task {
                        await store.restorePurchases()
                        showRestoreAlert = true
                    }
                }
            } else {
                AirPrimaryButton(title: "查看订阅方案", systemImage: "crown.fill") {
                    appState.showPaywall(PaywallContext(source: .membership))
                }
                AirSecondaryButton(title: "恢复购买", systemImage: "arrow.clockwise") {
                    Task {
                        await store.restorePurchases()
                        showRestoreAlert = true
                    }
                }
            }
        }
    }

    private var legal: some View {
        VStack(spacing: 6) {
            Text("订阅会自动续订，可在 App Store 的订阅管理中随时取消。")
            Text("无需登录应用账号；Apple 账户验证由系统商店处理。")
        }
        .font(.system(size: 9))
        .foregroundStyle(theme.contentTertiary)
        .multilineTextAlignment(.center)
    }
}

// MARK: - 主题

struct ThemeSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "主题", subtitle: "选择应用的品牌色") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        ForEach(AirThemeID.allCases) { item in
                            themeCard(item)
                        }
                        HStack(spacing: 8) {
                            Image(systemName: "sun.max.fill")
                                .foregroundStyle(theme.warning)
                            Text("当前版本固定为浅色外观，主题色会即时应用到全部页面。")
                                .font(.system(size: 10))
                                .foregroundStyle(theme.contentSecondary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .padding(20)
                }
            }
        }
    }

    private func themeCard(_ item: AirThemeID) -> some View {
        let selected = theme.themeID == item
        return Button {
            withAnimation(.easeInOut(duration: 0.22)) {
                theme.themeID = item
            }
            Haptics.selection()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.system(size: 17, weight: .semibold)).foregroundStyle(theme.contentLabel)
                        Text(item.subtitle).font(.system(size: 11)).foregroundStyle(theme.contentSecondary)
                    }
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 21))
                        .foregroundStyle(selected ? theme.brand : theme.contentTertiary)
                }
                HStack(spacing: 8) {
                    ForEach(item.swatchHexes, id: \.self) { hex in
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color(hex: hex))
                            .frame(height: 48)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.25))
                            )
                    }
                }
                HStack(spacing: 8) {
                    Circle().fill(Color(hex: item.brandHex)).frame(width: 10, height: 10)
                    Text(selected ? "当前主题" : "轻点切换")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(selected ? theme.brand : theme.contentTertiary)
                    Spacer()
                }
            }
            .padding(16)
            .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(selected ? theme.brand.opacity(0.6) : theme.separator.opacity(0.2), lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 应用图标

struct AppIconSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var appIcon: AppIconManager
    @State private var toast: String?
    @State private var showError = false

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "应用图标", subtitle: "选择喜欢的图标样式") { dismiss() }
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(AppIconOption.all) { option in
                            Button {
                                appIcon.apply(option)
                                if let error = appIcon.errorMessage {
                                    toast = error
                                    showError = true
                                } else {
                                    toast = "已切换到「\(option.title)」"
                                }
                            } label: {
                                VStack(spacing: 8) {
                                    iconPreview(option)
                                        .frame(width: 66, height: 66)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .strokeBorder(isCurrent(option) ? theme.brand : Color.white.opacity(0.15), lineWidth: isCurrent(option) ? 2 : 1)
                                        )
                                        .overlay(alignment: .bottomTrailing) {
                                            if isCurrent(option) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.system(size: 16))
                                                    .foregroundStyle(theme.brand)
                                                    .background(Circle().fill(.white).padding(1))
                                                    .offset(x: 4, y: 4)
                                            }
                                        }
                                    Text(option.title)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(theme.contentSecondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(20)
                }
            }
        }
        .airToast($toast)
        .onAppear { appIcon.currentIconName = UIApplication.shared.alternateIconName }
    }

    private func iconPreview(_ option: AppIconOption) -> some View {
        Group {
            if let image = appIcon.iconImage(for: option) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(colors: option.colors.map { Color(hex: $0) },
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay(
                        Text("译").font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
                    )
            }
        }
    }

    private func isCurrent(_ option: AppIconOption) -> Bool {
        if let id = option.id {
            return appIcon.currentIconName == id
        }
        return appIcon.currentIconName == nil
    }
}

// MARK: - 隐私设置

struct PrivacySettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "隐私设置", subtitle: "由你控制数据的使用方式") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        VStack(spacing: 0) {
                            AirToggleRow(icon: "chart.bar.fill", title: "分享分析数据", subtitle: "帮助改进翻译体验", isOn: $settings.shareAnalytics)
                            AirDivider(inset: 52)
                            AirToggleRow(icon: "megaphone.fill", title: "个性化广告", subtitle: "根据使用偏好展示内容", isOn: $settings.personalizedAds)
                            AirDivider(inset: 52)
                            AirToggleRow(icon: "speedometer", title: "分享性能数据", subtitle: "崩溃与性能诊断", isOn: $settings.sharePerformance)
                        }
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                        VStack(alignment: .leading, spacing: 8) {
                            Text("数据说明").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.contentSecondary)
                            Text("翻译记录只保存在本机。当前版本不收集账号信息，也不需要登录。演示环境中的隐私设置保存在本地；接入正式服务后可由服务端配置同步。")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.contentSecondary)
                                .lineSpacing(3)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        NavigationLink { TermsAndPrivacyView() } label: {
                            HStack {
                                Image(systemName: "doc.text.fill").foregroundStyle(theme.brand)
                                Text("查看完整隐私政策").font(.system(size: 13, weight: .medium)).foregroundStyle(theme.contentLabel)
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(theme.contentTertiary)
                            }
                            .padding(14)
                            .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(20)
                }
            }
        }
    }
}
