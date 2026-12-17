// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI

struct RTBootstrapScreen: View {
    @State private var rtEnvironment: RTAppEnvironment?
    @State private var rtError: String?

    var body: some View {
        Group {
            if let rtEnvironment {
                RTMessageWorkspace()
                    .environmentObject(rtEnvironment)
            } else if let rtError {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.orange)
                    Text(rtError)
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            } else {
                ZStack {
                    LinearGradient(
                        colors: [Color.rtHex("#EAF3FF"), Color.rtHex("#F7FAFF")],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ).ignoresSafeArea()
                    VStack(spacing: 18) {
                        Image(systemName: "character.bubble.fill")
                            .font(.system(size: 52, weight: .semibold))
                            .foregroundStyle(Color.rtHex("#007AFF"))
                        ProgressView()
                        Text("正在准备翻译环境")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .task {
            guard rtEnvironment == nil else { return }
            do {
                let rtURL = try RTAssembly.rtSupportURL()
                let rtMade = RTAssembly.rtMake(rtURL: rtURL)
                rtEnvironment = rtMade
                await rtMade.rtBootstrap()
            } catch {
                rtError = "初始化失败：\(error.localizedDescription)"
            }
        }
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTMessageWorkspace: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.colorScheme) private var rtColorScheme
    @State private var rtSidebarOpen = false

    private var rtTheme: RTTheme {
        RTTheme(rtThemeID: rtEnvironment.rtPreferences.rtPreferences.rtThemeID, rtColorScheme: rtColorScheme)
    }

    var body: some View {
        ZStack(alignment: .leading) {
            NavigationStack(path: $rtEnvironment.rtPath) {
                RTHomeScreen(rtOpenSidebar: { withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) { rtSidebarOpen = true } })
                    .navigationTitle("首页")
                    .navigationBarHidden(true)
                    .navigationDestination(for: RTRoute.self) { rtRoute in
                        rtDestination(rtRoute)
                    }
            }
            .tint(rtTheme.rtColor(.rtAction))

            if rtSidebarOpen {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { rtSidebarOpen = false } }
                    .transition(.opacity)
                RTSidebarView(rtClose: { withAnimation(.easeOut(duration: 0.2)) { rtSidebarOpen = false } })
                    .environmentObject(rtEnvironment)
                    .transition(.move(edge: .leading))
                    .zIndex(2)
            }

            if let rtToast = rtEnvironment.rtToast {
                VStack {
                    Spacer()
                    Text(rtToast)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.black.opacity(0.78)))
                        .padding(.bottom, 28)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .allowsHitTesting(false)
                .zIndex(5)
            }
        }
        .environment(\.rtTheme, rtTheme)
        .tint(rtTheme.rtColor(.rtAction))
        .fullScreenCover(item: $rtEnvironment.rtFullScreen) { rtScreen in
            switch rtScreen {
            case .rtOnboarding:
                RTOnboardingView()
                    .environmentObject(rtEnvironment)
            case .rtPaywall:
                RTPaywallView(rtMode: .rtMembership)
                    .environmentObject(rtEnvironment)
            }
        }
        .onOpenURL { rtURL in
            rtEnvironment.rtHandleDeepLink(rtURL)
        }
        .onReceive(NotificationCenter.default.publisher(for: .rtOpenDeepLink)) { rtNotification in
            if let rtURL = rtNotification.object as? URL {
                rtEnvironment.rtHandleDeepLink(rtURL)
            }
        }
    }

    @ViewBuilder
    private func rtDestination(_ rtRoute: RTRoute) -> some View {
        switch rtRoute {
        case .rtTranslate:
            RTTranslateScreen()
                .environmentObject(rtEnvironment)
        case .rtCamera:
            RTCameraScreen()
                .environmentObject(rtEnvironment)
        case .rtAR:
            RTARTranslationScreen()
                .environmentObject(rtEnvironment)
        case .rtChat:
            RTChatScreen()
                .environmentObject(rtEnvironment)
        case .rtConversation:
            RTConversationScreen()
                .environmentObject(rtEnvironment)
        case .rtHistory:
            RTHistoryScreen(rtShowsFavoritesOnly: false)
                .environmentObject(rtEnvironment)
        case .rtFavorites:
            RTHistoryScreen(rtShowsFavoritesOnly: true)
                .environmentObject(rtEnvironment)
        case .rtSettings:
            RTSettingsScreen()
                .environmentObject(rtEnvironment)
        case .rtLanguages:
            RTLanguageSelectionScreen()
                .environmentObject(rtEnvironment)
        case .rtModels:
            RTModelSelectionScreen()
                .environmentObject(rtEnvironment)
        case .rtTheme:
            RTThemeSelectionScreen()
                .environmentObject(rtEnvironment)
        case .rtOfflinePacks:
            RTOfflinePacksScreen()
                .environmentObject(rtEnvironment)
        case .rtAbout:
            RTAboutScreen()
                .environmentObject(rtEnvironment)
        case .rtPrivacy:
            RTPrivacyScreen()
                .environmentObject(rtEnvironment)
        case .rtReading(let rtID):
            RTReadingScreen(rtRecordID: rtID)
                .environmentObject(rtEnvironment)
        }
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTHomeScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    let rtOpenSidebar: () -> Void

    private var rtRecent: [RTRecord] {
        Array(rtEnvironment.rtSnapshot.rtRecords.sorted { $0.rtCreatedAt > $1.rtCreatedAt }.prefix(3))
    }

    private var rtFeatureCards: [RTFeatureCard] {
        [
            RTFeatureCard(rtTitle: "文本翻译", rtSubtitle: "输入、粘贴或朗读", rtIcon: "text.bubble.fill", rtTint: "#007AFF", rtRoute: .rtTranslate, rtAccessibilityID: "home.text"),
            RTFeatureCard(rtTitle: "拍照翻译", rtSubtitle: "拍摄或选择图片", rtIcon: "camera.fill", rtTint: "#FF8D28", rtRoute: .rtCamera, rtAccessibilityID: "home.camera"),
            RTFeatureCard(rtTitle: "AI 对话", rtSubtitle: "提问、写作与解释", rtIcon: "sparkles", rtTint: "#7C4DFF", rtRoute: .rtChat, rtAccessibilityID: "home.chat"),
            RTFeatureCard(rtTitle: "对话翻译", rtSubtitle: "面对面双向交流", rtIcon: "person.2.wave.2.fill", rtTint: "#00A88E", rtRoute: .rtConversation, rtAccessibilityID: "home.conversation"),
            RTFeatureCard(rtTitle: "语音翻译", rtSubtitle: "说完即翻译", rtIcon: "mic.fill", rtTint: "#FF4D6A", rtRoute: .rtTranslate, rtAccessibilityID: "home.voice"),
            RTFeatureCard(rtTitle: "实时 AR", rtSubtitle: "译文贴合真实场景", rtIcon: "arkit", rtTint: "#00B8D9", rtRoute: .rtAR, rtAccessibilityID: "home.ar"),
            RTFeatureCard(rtTitle: "历史记录", rtSubtitle: "收藏与再次使用", rtIcon: "clock.arrow.circlepath", rtTint: "#5C7CFA", rtRoute: .rtHistory, rtAccessibilityID: "home.history"),
            RTFeatureCard(rtTitle: "离线语言包", rtSubtitle: "下载后断网可用", rtIcon: "arrow.down.circle", rtTint: "#34C759", rtRoute: .rtOfflinePacks, rtAccessibilityID: "home.offline")
        ]
    }

    var body: some View {
        ZStack {
            rtTheme.rtBackgroundGradient.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    rtHeader
                    rtHero
                    rtFeatureGrid
                    if !rtRecent.isEmpty { rtRecentSection }
                    rtTip
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 36)
            }
        }
    }

    private var rtHeader: some View {
        HStack(spacing: 12) {
            Button {
                rtOpenSidebar()
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(rtTheme.rtCard))
                    .contentShape(Circle())
            }
            .accessibilityLabel("打开菜单")
            VStack(alignment: .leading, spacing: 2) {
                Text("翻译软件")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                Text("让每一次表达都没有边界")
                    .font(.caption)
                    .foregroundStyle(rtTheme.rtSecondaryText)
            }
            Spacer()
            Button {
                rtEnvironment.rtPath = [.rtSettings]
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(rtTheme.rtCard))
                    .contentShape(Circle())
            }
            .accessibilityLabel("设置")
            .accessibilityIdentifier("home.settings")
        }
    }

    private var rtHero: some View {
        Button {
            rtEnvironment.rtPath = [.rtTranslate]
        } label: {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [rtTheme.rtColor(.rtAction), rtTheme.rtColor(.rtAction).opacity(0.72)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                Circle()
                    .fill(.white.opacity(0.15))
                    .frame(width: 190, height: 190)
                    .offset(x: 210, y: -58)
                Circle()
                    .fill(.white.opacity(0.1))
                    .frame(width: 120, height: 120)
                    .offset(x: 250, y: 66)
                VStack(alignment: .leading, spacing: 10) {
                    Text("输入一句话")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white)
                    Text("即时翻译成 \(RTLanguageCatalog.rtName(rtCode: rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage))")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.86))
                    HStack(spacing: 6) {
                        Image(systemName: "character.cursor.ibeam")
                        Text("立即开始翻译")
                            .fontWeight(.semibold)
                    }
                    .font(.footnote)
                    .foregroundStyle(rtTheme.rtColor(.rtAction))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(.white))
                    .padding(.top, 4)
                }
                .padding(22)
                .padding(.bottom, 6)
                Image(systemName: "character.book.closed.fill")
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.26))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(24)
            }
            .frame(height: 196)
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("开始文本翻译")
    }

    private var rtFeatureGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(rtFeatureCards) { rtCard in
                Button {
                    rtEnvironment.rtPath = [rtCard.rtRoute]
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: rtCard.rtIcon)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Color.rtHex(rtCard.rtTint))
                            .frame(width: 42, height: 42)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(Color.rtHex(rtCard.rtTint).opacity(0.13))
                            )
                        Text(rtCard.rtTitle)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(rtTheme.rtPrimaryText)
                        Text(rtCard.rtSubtitle)
                            .font(.caption)
                            .foregroundStyle(rtTheme.rtSecondaryText)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(15)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(rtTheme.rtCard)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(rtTheme.rtSeparator.opacity(0.45), lineWidth: 0.5)
                            )
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(rtCard.rtAccessibilityID)
            }
        }
    }

    private var rtRecentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("最近翻译")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                Spacer()
                Button("全部") { rtEnvironment.rtPath = [.rtHistory] }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(rtTheme.rtColor(.rtAction))
            }
            VStack(spacing: 10) {
                ForEach(rtRecent) { rtRecord in
                    Button {
                        rtEnvironment.rtPath = [.rtReading(rtRecord.id)]
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rtRecord.rtSourceText)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(rtTheme.rtPrimaryText)
                                    .lineLimit(1)
                                Text(rtRecord.rtTargetText)
                                    .font(.system(size: 14))
                                    .foregroundStyle(rtTheme.rtSecondaryText)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text("\(RTLanguageCatalog.rtName(rtCode: rtRecord.rtSourceLanguage)) → \(RTLanguageCatalog.rtName(rtCode: rtRecord.rtTargetLanguage))")
                                .font(.system(size: 10))
                                .foregroundStyle(rtTheme.rtSecondaryText)
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(rtTheme.rtSecondaryText)
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(rtTheme.rtCard)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var rtTip: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 14))
                .foregroundStyle(Color.rtHex("#FFB300"))
            Text("在设置中切换「离线翻译」后，下载语言包即可在无网络时继续翻译。")
                .font(.caption)
                .foregroundStyle(rtTheme.rtSecondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 2)
    }
}

struct RTFeatureCard: Identifiable {
    let rtTitle: String
    let rtSubtitle: String
    let rtIcon: String
    let rtTint: String
    let rtRoute: RTRoute
    let rtAccessibilityID: String

    var id: String { rtTitle }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTSidebarView: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    let rtClose: () -> Void

    private struct RTSidebarItem: Identifiable {
        let rtTitle: String
        let rtIcon: String
        let rtRoute: RTRoute?
        let rtIsPaywall: Bool
        var id: String { rtTitle }
    }

    private var rtItems: [RTSidebarItem] {
        [
            .init(rtTitle: "首页", rtIcon: "house.fill", rtRoute: nil, rtIsPaywall: false),
            .init(rtTitle: "翻译", rtIcon: "text.bubble.fill", rtRoute: .rtTranslate, rtIsPaywall: false),
            .init(rtTitle: "相机", rtIcon: "camera.fill", rtRoute: .rtCamera, rtIsPaywall: false),
            .init(rtTitle: "实时 AR", rtIcon: "arkit", rtRoute: .rtAR, rtIsPaywall: false),
            .init(rtTitle: "AI 对话", rtIcon: "sparkles", rtRoute: .rtChat, rtIsPaywall: false),
            .init(rtTitle: "对话翻译", rtIcon: "person.2.wave.2.fill", rtRoute: .rtConversation, rtIsPaywall: false),
            .init(rtTitle: "历史", rtIcon: "clock.arrow.circlepath", rtRoute: .rtHistory, rtIsPaywall: false),
            .init(rtTitle: "收藏", rtIcon: "heart.fill", rtRoute: .rtFavorites, rtIsPaywall: false),
            .init(rtTitle: "会员中心", rtIcon: "crown.fill", rtRoute: nil, rtIsPaywall: true),
            .init(rtTitle: "设置", rtIcon: "gearshape.fill", rtRoute: .rtSettings, rtIsPaywall: false)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "character.bubble.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [rtTheme.rtColor(.rtAction), rtTheme.rtColor(.rtAction).opacity(0.66)],
                                        startPoint: .topLeading, endPoint: .bottomTrailing
                                    )
                                )
                        )
                    VStack(alignment: .leading, spacing: 3) {
                        Text("翻译软件")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(rtTheme.rtPrimaryText)
                        Text("多模态 AI 翻译")
                            .font(.caption)
                            .foregroundStyle(rtTheme.rtSecondaryText)
                    }
                }
                .padding(.top, 22)
                .padding(.horizontal, 20)
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(rtItems) { rtItem in
                        Button {
                            rtClose()
                            if rtItem.rtIsPaywall {
                                rtEnvironment.rtPresentPaywall()
                            } else if let rtRoute = rtItem.rtRoute {
                                rtEnvironment.rtPath = [rtRoute]
                            } else {
                                rtEnvironment.rtPath = []
                            }
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: rtItem.rtIcon)
                                    .font(.system(size: 17, weight: .medium))
                                    .frame(width: 26)
                                    .foregroundStyle(rtItem.rtIsPaywall ? Color.rtHex("#F5A623") : rtTheme.rtColor(.rtAction))
                                Text(rtItem.rtTitle)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(rtTheme.rtPrimaryText)
                                Spacer()
                                if rtItem.rtIsPaywall {
                                    Text(rtEnvironment.rtIsPremium ? "已订阅" : "了解")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color.rtHex("#F5A623"))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(Color.rtHex("#F5A623").opacity(0.12)))
                                }
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 50)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(rtItem.rtIsPaywall ? Color.rtHex("#F5A623").opacity(0.08) : Color.clear)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 18)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 6) {
                Text("版本 1.0.0")
                    .font(.caption2)
                    .foregroundStyle(rtTheme.rtSecondaryText)
                Text("翻译内容仅供学习与交流参考")
                    .font(.caption2)
                    .foregroundStyle(rtTheme.rtSecondaryText)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .frame(width: 288)
        .frame(maxHeight: .infinity)
        .background(
            rtTheme.rtCard
                .ignoresSafeArea()
                .shadow(color: .black.opacity(0.16), radius: 22, x: 8, y: 0)
        )
    }
}
