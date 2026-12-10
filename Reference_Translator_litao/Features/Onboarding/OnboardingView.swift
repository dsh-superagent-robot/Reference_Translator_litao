import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @State private var page = 0

    init() {
        var initialPage = 0
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-uiTestOnboardingPaywall") {
            initialPage = 1
        }
        #endif
        _page = State(initialValue: initialPage)
    }

    var body: some View {
        ZStack {
            AirBackgroundView()

            VStack(spacing: 0) {
                topBar
                TabView(selection: $page) {
                    welcomePage.tag(0)
                    subscriptionPage.tag(1)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                pageIndicator
                    .padding(.bottom, 14)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: page)
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(theme.brandGradient)
                        .frame(width: 34, height: 34)
                    Text("译").font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                }
                Text("翻译软件")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
            }
            Spacer()
            Button {
                complete()
            } label: {
                Text("跳过")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.contentSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(theme.inputFill, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var welcomePage: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                Spacer(minLength: 20)
                ZStack {
                    Circle().fill(theme.brand.opacity(0.10)).frame(width: 190, height: 190)
                    Circle().fill(theme.brand.opacity(0.08)).frame(width: 145, height: 145)
                    Circle().fill(theme.brandGradient).frame(width: 100, height: 100)
                        .shadow(color: theme.brand.opacity(0.35), radius: 22, y: 10)
                    Image(systemName: "character.bubble.fill")
                        .font(.system(size: 46, weight: .medium))
                        .foregroundStyle(.white)
                }
                .overlay(alignment: .topTrailing) {
                    floatingBadge(icon: "camera.fill", text: "拍照翻译")
                        .offset(x: 34, y: 16)
                }
                .overlay(alignment: .bottomLeading) {
                    floatingBadge(icon: "waveform", text: "语音对话")
                        .offset(x: -20, y: 10)
                }

                VStack(spacing: 10) {
                    Text("把世界，说给你听")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(theme.contentLabel)
                        .multilineTextAlignment(.center)
                    Text("文本、拍照、语音与实时对话，\n一款应用就够了。")
                        .font(AirFont.body)
                        .foregroundStyle(theme.contentSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }

                VStack(spacing: 12) {
                    featureRow(icon: "text.bubble.fill", title: "文本翻译", subtitle: "自动识别语言，支持长文本与音译")
                    featureRow(icon: "camera.viewfinder", title: "相机与 AR", subtitle: "拍下菜单、路牌，秒看译文")
                    featureRow(icon: "waveform.circle.fill", title: "语音与对话", subtitle: "面对面交流，免手持也能翻译")
                }
                .padding(.horizontal, 4)

                AirPrimaryButton(title: "开始体验", systemImage: "arrow.right") {
                    withAnimation { page = 1 }
                }
                .padding(.top, 6)

                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill").font(.system(size: 12))
                    Text("无需登录，翻译记录只保存在本机")
                        .font(.system(size: 12))
                }
                .foregroundStyle(theme.contentTertiary)
                .padding(.bottom, 8)
            }
            .padding(.horizontal, 24)
        }
    }

    private var subscriptionPage: some View {
        SubscriptionPaywallContent(context: PaywallContext(source: .onboarding),
                                   isOnboarding: true,
                                   onClose: complete,
                                   onPurchased: complete,
                                   onBack: { withAnimation { page = 0 } })
    }

    private var pageIndicator: some View {
        HStack(spacing: 6) {
            ForEach(0..<2, id: \.self) { index in
                Capsule()
                    .fill(index == page ? theme.brand : theme.contentTertiary.opacity(0.4))
                    .frame(width: index == page ? 22 : 6, height: 6)
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: page)
            }
        }
    }

    private func featureRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.brand)
                .frame(width: 44, height: 44)
                .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Text(subtitle).font(.system(size: 12)).foregroundStyle(theme.contentSecondary)
            }
            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.cardBackground.opacity(theme.isDark ? 0.5 : 0.72))
        )
    }

    private func floatingBadge(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold))
            Text(text).font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(theme.contentLabel)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(theme.separator.opacity(0.4)))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
    }

    private func complete() {
        AnalyticsService.shared.log("Onboarding_Completed", ["page": page])
        withAnimation {
            settings.hasCompletedOnboarding = true
        }
    }
}
