import SwiftUI

struct AppShell: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var network: NetworkMonitor
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var store: StoreKitService

    var body: some View {
        ZStack(alignment: .leading) {
            AirBackgroundView()

            NavigationStack(path: $appState.path) {
                HomeView()
                    .navigationDestination(for: AppRoute.self) { route in
                        routeView(route)
                    }
            }
            .tint(theme.brand)
            .toolbar(.hidden, for: .navigationBar)

            if appState.isSideMenuOpen {
                SideMenuView()
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .overlay(alignment: .top) {
            if !network.isConnected {
                AirBannerView(title: "无网络连接", message: "部分在线能力不可用，离线翻译仍可使用。", icon: "wifi.exclamationmark")
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(30)
            }
        }
        .animation(.easeInOut(duration: 0.24), value: network.isConnected)
        .airToast($appState.toast)
    }

    @ViewBuilder
    private func routeView(_ route: AppRoute) -> some View {
        switch route {
        case .translate:
            TextTranslationView()
        case .translateSpeaking:
            TextTranslationView(speakingMode: true)
        case .camera:
            CameraTranslationView()
        case .ar:
            ARTranslationView()
        case .conversation:
            ConversationTranslationView()
        case .chat:
            ChatView()
        case .history:
            HistoryFavoritesView(initialTab: .history)
        case .favorites:
            HistoryFavoritesView(initialTab: .favorites)
        case .news:
            NewsFeedView()
        case .newsArticle(let id):
            NewsArticleView(articleID: id)
        case .readingMode(let id):
            ReadingModeView(recordID: id)
        case .expandedTranslation(let id):
            ExpandedTranslationView(recordID: id)
        case .membership:
            MembershipView()
        case .settings:
            SettingsView()
        case .keyboardGuide:
            KeyboardGuideView()
        case .faceTime:
            FaceTimeTranslationView()
        case .theme:
            ThemeSettingsView()
        case .appIcons:
            AppIconSettingsView()
        }
    }
}

// MARK: - 侧边栏

struct SideMenuView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var store: StoreKitService

    private struct Item: Identifiable {
        let id: String
        let title: String
        let icon: String
        let route: AppRoute?
    }

    private var sections: [(String, [Item])] {
        [
            ("主要功能", [
                Item(id: "home", title: "首页", icon: "house.fill", route: nil),
                Item(id: "translate", title: "文本翻译", icon: "character.bubble.fill", route: .translate),
                Item(id: "camera", title: "相机翻译", icon: "camera.fill", route: .camera),
                Item(id: "ar", title: "AR 实时翻译", icon: "arkit", route: .ar),
                Item(id: "voice", title: "语音与对话", icon: "waveform", route: .conversation),
                Item(id: "chat", title: "AI 对话", icon: "sparkles", route: .chat)
            ]),
            ("内容", [
                Item(id: "history", title: "历史记录", icon: "clock.arrow.circlepath", route: .history),
                Item(id: "favorites", title: "收藏", icon: "star.fill", route: .favorites),
                Item(id: "news", title: "新闻阅读", icon: "newspaper.fill", route: .news)
            ]),
            ("更多", [
                Item(id: "membership", title: "会员中心", icon: "crown.fill", route: .membership),
                Item(id: "settings", title: "设置", icon: "gearshape.fill", route: .settings)
            ])
        ]
    }

    private var selectedID: String? {
        guard let first = appState.path.first else { return "home" }
        switch first {
        case .translate, .translateSpeaking: return "translate"
        case .camera: return "camera"
        case .ar: return "ar"
        case .conversation: return "voice"
        case .chat: return "chat"
        case .history, .readingMode, .expandedTranslation: return "history"
        case .favorites: return "favorites"
        case .news, .newsArticle: return "news"
        case .membership: return "membership"
        case .settings, .keyboardGuide, .faceTime, .theme, .appIcons: return "settings"
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let panelWidth = min(340, proxy.size.width * 0.84)
            ZStack(alignment: .leading) {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture { close() }

                VStack(alignment: .leading, spacing: 0) {
                    header
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 20) {
                            ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(section.0)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(theme.contentSecondary)
                                        .padding(.horizontal, 22)
                                    ForEach(section.1) { item in
                                        Button {
                                            select(item)
                                        } label: {
                                            HStack(spacing: 12) {
                                                Image(systemName: item.icon)
                                                    .font(.system(size: 16, weight: .semibold))
                                                    .foregroundStyle(selectedID == item.id ? .white : theme.brand)
                                                    .frame(width: 34, height: 34)
                                                    .background(
                                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                            .fill(selectedID == item.id ? AnyShapeStyle(theme.brandGradient) : AnyShapeStyle(theme.brand.opacity(0.10)))
                                                    )
                                                Text(item.title)
                                                    .font(.system(size: 16, weight: selectedID == item.id ? .semibold : .regular))
                                                    .foregroundStyle(theme.contentLabel)
                                                Spacer()
                                                if item.id == "membership" && !store.isPro {
                                                    Text("会员")
                                                        .font(.system(size: 10, weight: .bold))
                                                        .foregroundStyle(.white)
                                                        .padding(.horizontal, 7)
                                                        .padding(.vertical, 3)
                                                        .background(theme.brand, in: Capsule())
                                                }
                                                if selectedID == item.id {
                                                    Image(systemName: "checkmark")
                                                        .font(.system(size: 12, weight: .bold))
                                                        .foregroundStyle(theme.brand)
                                                }
                                            }
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 9)
                                            .background(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .fill(selectedID == item.id ? (theme.isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.05)) : Color.clear)
                                            )
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("menu.\(item.title)")
                                        .padding(.horizontal, 10)
                                    }
                                }
                            }
                        }
                        .padding(.bottom, 24)
                    }

                    footer
                }
                .frame(width: panelWidth)
                .frame(maxHeight: .infinity)
                .background(
                    ZStack {
                        Rectangle().fill(.ultraThinMaterial)
                        theme.backgroundGradient.opacity(theme.isDark ? 0.68 : 0.86)
                    }
                    .ignoresSafeArea()
                )
                .overlay(alignment: .trailing) {
                    Rectangle().fill(theme.separator.opacity(0.5)).frame(width: 0.5).ignoresSafeArea()
                }
                .padding(.top, proxy.safeAreaInsets.top)
                .padding(.bottom, proxy.safeAreaInsets.bottom)
                .transition(.move(edge: .leading))
            }
        }
        .ignoresSafeArea()
        .onAppear {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(theme.brandGradient)
                        .frame(width: 52, height: 52)
                    Text("译")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("翻译软件")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.contentLabel)
                    Text(store.isPro ? "会员 · 不限次数" : "无需登录 · 离线可用")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.contentSecondary)
                }
                Spacer()
                Button {
                    close()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.contentSecondary)
                        .frame(width: 30, height: 30)
                        .background(theme.inputFill, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭菜单")
            }
            .padding(.horizontal, 20)

            Button {
                close()
                if store.isPro { appState.open(.membership) } else { appState.showPaywall(PaywallContext(source: .membership)) }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: store.isPro ? "crown.fill" : "sparkles")
                        .foregroundStyle(theme.brand)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.isPro ? "会员权益已解锁" : "解锁全部高级能力")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.contentLabel)
                        Text(store.isPro ? "感谢你的支持" : "AI 翻译、写作工具与无限对话")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.contentSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(theme.contentTertiary)
                }
                .padding(12)
                .background(theme.brand.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Divider().opacity(0.4)
            HStack {
                Text("版本 \(AppInfo.version)")
                Spacer()
                Text("简体中文")
            }
            .font(.system(size: 11))
            .foregroundStyle(theme.contentTertiary)
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }

    private func select(_ item: Item) {
        #if DEBUG
        NSLog("MENU_SELECT %@", item.title)
        #endif
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        close()
        if let route = item.route {
            appState.open(route, reset: true)
        } else {
            appState.goHome()
        }
    }

    private func close() {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            appState.isSideMenuOpen = false
        }
    }
}
