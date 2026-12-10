import SwiftUI

// MARK: - 订阅页（全屏）

struct PaywallView: View {
    let context: PaywallContext
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var store: StoreKitService

    var body: some View {
        ZStack {
            AirBackgroundView()
            SubscriptionPaywallContent(context: context,
                                       isOnboarding: context.source == .onboarding || context.source == .welcome,
                                       onClose: {
                appState.dismissPaywall()
            }, onPurchased: {
                appState.dismissPaywall()
            })
        }
        .preferredColorScheme(.light)
    }
}

// MARK: - 订阅内容（引导页与会员中心共用）

struct SubscriptionPaywallContent: View {
    let context: PaywallContext
    var isOnboarding: Bool = false
    var onClose: () -> Void
    var onPurchased: (() -> Void)? = nil
    var onBack: (() -> Void)? = nil

    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var settings: SettingsStore

    @State private var selectedPlan: SubscriptionPlan = .yearly
    @State private var showSimulatorAlert = false
    @State private var showRestoreAlert = false
    @State private var showTerms = false

    private var benefits: [(String, String, String)] {
        [
            ("infinity", "无限翻译与对话", "不再受每日免费次数限制"),
            ("sparkles", "AI 译文与语境信息", "更自然的表达、词典、例句与语气建议"),
            ("character.book.closed.fill", "离线语言包", "下载语言包后，没有网络也能翻译"),
            ("waveform", "AI 语音与朗读", "更自然的发音与更长的朗读内容"),
            ("square.and.arrow.up", "PDF 导出与整理", "把翻译整理成可分享的文档")
        ]
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                topBar
                hero
                benefitsCard
                planCard
                purchaseButton
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(Color.clear)
        .onAppear {
            AnalyticsService.shared.log("PayWall_Appeared",
                                        ["source": context.source.rawValue,
                                         "isOnboarding": isOnboarding])
            if let recommended = SubscriptionPlan.all.first(where: \.isRecommended) {
                selectedPlan = recommended
            }
        }
        .onChange(of: store.alertMessage) { value in
            if value != nil { showRestoreAlert = true }
        }
        .onChange(of: store.restoreMessage) { value in
            if value != nil { showRestoreAlert = true }
        }
        .sheet(isPresented: $showTerms) {
            NavigationStack {
                TermsAndPrivacyView()
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("关闭") { showTerms = false }
                        }
                    }
            }
        }
        .alert("提示", isPresented: $showRestoreAlert) {
            Button("知道了", role: .cancel) {
                store.alertMessage = nil
                store.restoreMessage = nil
            }
        } message: {
            Text(store.alertMessage ?? store.restoreMessage ?? "")
        }
        .alert("演示环境", isPresented: $showSimulatorAlert) {
            Button("取消", role: .cancel) {}
            Button("本地演示解锁") {
                if store.enableSimulatorDemoUnlock() {
                    settings.toast = "已解锁本地演示会员，未产生真实扣费。"
                    onPurchased?()
                }
            }
        } message: {
            Text("当前模拟器未连接 App Store 商品。可以使用本地演示解锁来体验会员功能，不会产生任何扣费。")
        }
    }

    private var topBar: some View {
        HStack {
            if isOnboarding {
                Button {
                    if let onBack { onBack() } else { onClose() }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.contentLabel)
                        .frame(width: 38, height: 38)
                        .background(theme.inputFill, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("返回")
            }
            Spacer()
            Button {
                AnalyticsService.shared.log("PayWall_Dismissed", ["source": context.source.rawValue])
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 38, height: 38)
                    .background(theme.inputFill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
        }
    }

    private var hero: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(theme.brand.opacity(0.13))
                    .frame(width: 88, height: 88)
                Circle()
                    .fill(theme.brandGradient)
                    .frame(width: 64, height: 64)
                    .shadow(color: theme.brand.opacity(0.35), radius: 16, y: 8)
                Image(systemName: store.isPro ? "checkmark.seal.fill" : "crown.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
            }
            Text(store.isPro ? "会员权益已解锁" : context.headline)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(theme.contentLabel)
                .multilineTextAlignment(.center)
            Text(store.isPro
                 ? "感谢你的支持，全部高级能力已可使用。"
                 : "前 3 天免费体验，之后按所选方案自动续订。")
                .font(AirFont.callout)
                .foregroundStyle(theme.contentSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 4)
    }

    private var benefitsCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(benefits.enumerated()), id: \.offset) { index, benefit in
                HStack(spacing: 12) {
                    Image(systemName: benefit.0)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(theme.brand)
                        .frame(width: 34, height: 34)
                        .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(benefit.1)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.contentLabel)
                        Text(benefit.2)
                            .font(.system(size: 12))
                            .foregroundStyle(theme.contentSecondary)
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(theme.success)
                }
                .padding(.vertical, 11)
                if index < benefits.count - 1 { AirDivider(inset: 46) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(theme.cardBackground)
                .shadow(color: .black.opacity(theme.isDark ? 0.25 : 0.05), radius: 18, y: 8)
        )
    }

    private var planCard: some View {
        VStack(spacing: 10) {
            ForEach(SubscriptionPlan.all) { plan in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                        selectedPlan = plan
                    }
                    Haptics.selection()
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .strokeBorder(selectedPlan.id == plan.id ? theme.brand : theme.separator, lineWidth: 2)
                                .frame(width: 22, height: 22)
                            if selectedPlan.id == plan.id {
                                Circle().fill(theme.brand).frame(width: 12, height: 12)
                            }
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(plan.title)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(theme.contentLabel)
                                if let badge = plan.badge {
                                    Text(badge)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(theme.brand, in: Capsule())
                                }
                            }
                            Text(plan.subtitle)
                                .font(.system(size: 12))
                                .foregroundStyle(theme.contentSecondary)
                            if plan.period == .week {
                                Text("前 3 天免费")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(theme.success)
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(store.displayPrice(for: plan))
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(theme.contentLabel)
                            Text("/ \(plan.period.title)")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.contentSecondary)
                        }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(selectedPlan.id == plan.id ? theme.brand.opacity(0.07) : theme.inputFill.opacity(0.55))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(selectedPlan.id == plan.id ? theme.brand.opacity(0.65) : Color.clear, lineWidth: 1.5)
                    )
                }
                .buttonStyle(.plain)
            }
            if store.isLoadingProducts {
                ProgressView().padding(.top, 4)
            }
        }
    }

    private var purchaseButton: some View {
        VStack(spacing: 10) {
            if store.isPro {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                    Text("会员权益已生效")
                }
                .font(AirFont.button)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(theme.success, in: RoundedRectangle(cornerRadius: AirRadius.primary, style: .continuous))
            } else {
                AirPrimaryButton(title: purchaseTitle,
                                 systemImage: "crown.fill",
                                 isLoading: store.isPurchasing) {
                    Task { await purchase() }
                }
            }
            Button {
                Task { await restore() }
            } label: {
                Text(store.isPurchasing ? "恢复中…" : "恢复购买")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.brand)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            .disabled(store.isPurchasing)
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Text("订阅会自动续订，可随时在 App Store 的订阅管理中取消。购买即表示你同意下方条款。")
                .font(.system(size: 11))
                .foregroundStyle(theme.contentTertiary)
                .multilineTextAlignment(.center)
            HStack(spacing: 16) {
                Button {
                    showTerms = true
                } label: {
                    Text("条款与隐私").font(.system(size: 12, weight: .medium))
                }
                Button {
                    store.manageSubscriptions()
                } label: {
                    Text("管理订阅").font(.system(size: 12, weight: .medium))
                }
            }
            .foregroundStyle(theme.brand)
            if !isOnboarding {
                Button("以后再说") { onClose() }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.contentSecondary)
                    .padding(.top, 2)
            }
        }
    }

    private var purchaseTitle: String {
        "开始 3 天免费试用"
    }

    private func purchase() async {
        if store.product(for: selectedPlan) == nil {
            if store.isSimulator {
                showSimulatorAlert = true
            } else {
                store.alertMessage = "暂时无法连接 App Store，请稍后重试。"
            }
            return
        }
        let success = await store.purchase(selectedPlan)
        if success {
            settings.toast = "会员已开通，感谢你的支持。"
            onPurchased?()
        }
    }

    private func restore() async {
        await store.restorePurchases()
        if store.isPro {
            settings.toast = "会员权益已恢复。"
            onPurchased?()
        }
    }
}
