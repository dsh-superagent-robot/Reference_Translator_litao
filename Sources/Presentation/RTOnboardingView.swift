// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI

struct RTOnboardingView: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @State private var rtPage = 0

    private let rtPages = ["文本翻译", "拍照与语音", "订阅引导"]

    var body: some View {
        ZStack {
            rtTheme.rtBackgroundGradient.ignoresSafeArea()
            TabView(selection: $rtPage) {
                RTOnboardingFeaturePage(
                    rtBadge: "即时翻译",
                    rtTitle: "一句话，翻遍世界",
                    rtDetail: "支持 36 种语言的文本翻译，自动检测源语言；译文可朗读、收藏、导出 PDF，并自动保存到历史。",
                    rtIcon: "text.bubble.fill",
                    rtColors: ["#007AFF", "#5AC8FA"],
                    rtArtwork: .rtText
                )
                .tag(0)

                RTOnboardingFeaturePage(
                    rtBadge: "多模态输入",
                    rtTitle: "拍下来，说出来",
                    rtDetail: "拍摄或导入图片即可识别并翻译文字；也可以直接说话，让语音变成译文，面对面交流更自然。",
                    rtIcon: "camera.viewfinder",
                    rtColors: ["#FF8D28", "#FF5E7A"],
                    rtArtwork: .rtCamera
                )
                .tag(1)

                VStack(spacing: 0) {
                    RTPaywallContent(rtMode: .rtOnboarding, rtClose: {
                        rtEnvironment.rtCompleteOnboarding()
                    })
                }
                .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea(edges: .bottom)

            if rtPage < 2 {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        ForEach(0..<3, id: \.self) { rtIndex in
                            Capsule()
                                .fill(rtIndex == rtPage ? rtTheme.rtColor(.rtAction) : rtTheme.rtColor(.rtAction).opacity(0.2))
                                .frame(width: rtIndex == rtPage ? 22 : 7, height: 7)
                                .animation(.easeOut(duration: 0.2), value: rtPage)
                        }
                    }
                    .padding(.bottom, 18)

                    Button {
                        withAnimation(.easeInOut(duration: 0.3)) { rtPage = min(rtPage + 1, 2) }
                    } label: {
                        Text("继续")
                    }
                    .buttonStyle(RTPrimaryButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.bottom, 10)
                    .accessibilityIdentifier("onboarding.continue")
                }
            } else {
                VStack {
                    HStack {
                        Spacer()
                        HStack(spacing: 8) {
                            ForEach(0..<3, id: \.self) { rtIndex in
                                Capsule()
                                    .fill(rtIndex == rtPage ? Color.white.opacity(0.95) : Color.white.opacity(0.32))
                                    .frame(width: rtIndex == rtPage ? 22 : 7, height: 7)
                            }
                        }
                        Spacer()
                    }
                    .padding(.top, 10)
                    Spacer()
                }
                .allowsHitTesting(false)
            }
        }
        .interactiveDismissDisabled()
    }
}

private enum RTOnboardingArtwork {
    case rtText
    case rtCamera
}

private struct RTOnboardingFeaturePage: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtBadge: String
    let rtTitle: String
    let rtDetail: String
    let rtIcon: String
    let rtColors: [String]
    let rtArtwork: RTOnboardingArtwork

    var body: some View {
        GeometryReader { rtProxy in
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("翻译软件")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(rtTheme.rtSecondaryText)
                    Spacer()
                    Text(rtBadge)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.rtHex(rtColors[0]))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.rtHex(rtColors[0]).opacity(0.12)))
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)

                Spacer(minLength: 10)

                ZStack {
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.rtHex(rtColors[0]).opacity(0.16), Color.rtHex(rtColors[1]).opacity(0.06)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 34, style: .continuous)
                                .strokeBorder(Color.rtHex(rtColors[0]).opacity(0.16), lineWidth: 1)
                        )
                    RTOnboardingArtworkView(rtArtwork: rtArtwork, rtIcon: rtIcon, rtColors: rtColors)
                }
                .frame(height: min(rtProxy.size.height * 0.42, 360))
                .padding(.horizontal, 24)

                Spacer(minLength: 18)

                VStack(alignment: .leading, spacing: 12) {
                    Text(rtTitle)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(rtTheme.rtPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(rtDetail)
                        .font(.system(size: 15))
                        .foregroundStyle(rtTheme.rtSecondaryText)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)

                Spacer(minLength: 110)
            }
            .frame(width: rtProxy.size.width, height: rtProxy.size.height, alignment: .top)
        }
    }
}

private struct RTOnboardingArtworkView: View {
    let rtArtwork: RTOnboardingArtwork
    let rtIcon: String
    let rtColors: [String]

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.rtHex(rtColors[0]).opacity(0.14))
                .frame(width: 220, height: 220)
            Circle()
                .fill(Color.rtHex(rtColors[1]).opacity(0.18))
                .frame(width: 146, height: 146)
                .offset(x: 62, y: -54)
            switch rtArtwork {
            case .rtText:
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        RTArtworkChip(rtText: "你好", rtFilled: true, rtColor: rtColors[0])
                        Image(systemName: "arrow.right")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color.rtHex(rtColors[0]))
                        RTArtworkChip(rtText: "Hello", rtFilled: false, rtColor: rtColors[0])
                    }
                    HStack(spacing: 10) {
                        RTArtworkChip(rtText: "谢谢", rtFilled: true, rtColor: rtColors[0])
                        Image(systemName: "arrow.right")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color.rtHex(rtColors[0]))
                        RTArtworkChip(rtText: "Thank you", rtFilled: false, rtColor: rtColors[0])
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "speaker.wave.2.fill")
                        Text("自动检测 · 朗读 · 收藏")
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.rtHex(rtColors[0]))
                    .padding(.top, 6)
                }
            case .rtCamera:
                VStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(.white.opacity(0.82))
                            .frame(width: 196, height: 126)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Color.rtHex(rtColors[0]).opacity(0.3), lineWidth: 1)
                            )
                        VStack(alignment: .leading, spacing: 8) {
                            Text("把文字拍下来")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.rtHex("#1C1C1E"))
                            Text("识别 · 翻译 · 朗读")
                                .font(.caption)
                                .foregroundStyle(Color.rtHex("#3C3C43").opacity(0.6))
                        }
                        Image(systemName: "viewfinder")
                            .font(.system(size: 38, weight: .light))
                            .foregroundStyle(Color.rtHex(rtColors[0]).opacity(0.5))
                            .offset(x: 64, y: -22)
                    }
                    HStack(spacing: 16) {
                        Image(systemName: "mic.fill")
                        Image(systemName: "camera.fill")
                        Image(systemName: "photo.fill")
                    }
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(Color.rtHex(rtColors[0])))
                }
            }
        }
        .padding(18)
    }
}

private struct RTArtworkChip: View {
    let rtText: String
    let rtFilled: Bool
    let rtColor: String

    var body: some View {
        Text(rtText)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(rtFilled ? .white : Color.rtHex(rtColor))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule().fill(rtFilled ? Color.rtHex(rtColor) : Color.white.opacity(0.82))
            )
            .overlay(
                Capsule().strokeBorder(Color.rtHex(rtColor).opacity(rtFilled ? 0 : 0.24), lineWidth: 1)
            )
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
enum RTPaywallMode {
    case rtMembership
    case rtOnboarding
}

struct RTPaywallView: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    let rtMode: RTPaywallMode

    var body: some View {
        RTPaywallContent(rtMode: rtMode, rtClose: {
            switch rtMode {
            case .rtMembership:
                rtEnvironment.rtClosePaywall()
            case .rtOnboarding:
                rtEnvironment.rtCompleteOnboarding()
            }
        })
        .interactiveDismissDisabled()
    }
}

struct RTPaywallContent: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dynamicTypeSize) private var rtDynamicType
    @State private var rtSelectedProductID = RTStoreManager.rtWeeklyID
    @State private var rtIsPurchasing = false
    @State private var rtLocalError: String?

    let rtMode: RTPaywallMode
    let rtClose: () -> Void

    private var rtPlans: [RTSubscriptionPlan] {
        rtEnvironment.rtStore.rtPlans
    }

    private var rtNeedsScroll: Bool {
        rtDynamicType.isAccessibilitySize
    }

    var body: some View {
        GeometryReader { rtProxy in
            ZStack {
                LinearGradient(
                    colors: [Color.rtHex("#0B1B33"), Color.rtHex("#12335C"), Color.rtHex("#0A1424")],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                Circle()
                    .fill(Color.rtHex("#2F80ED").opacity(0.34))
                    .frame(width: 300, height: 300)
                    .blur(radius: 70)
                    .offset(x: 130, y: -260)
                Circle()
                    .fill(Color.rtHex("#00C2A8").opacity(0.22))
                    .frame(width: 260, height: 260)
                    .blur(radius: 80)
                    .offset(x: -150, y: 300)

                if rtNeedsScroll {
                    ScrollView(showsIndicators: false) {
                        rtContent(rtHeight: nil)
                            .padding(.horizontal, 22)
                            .padding(.top, 54)
                            .padding(.bottom, 20)
                    }
                } else {
                    rtContent(rtHeight: rtProxy.size.height)
                        .padding(.horizontal, 22)
                        .padding(.top, 38)
                }

                VStack {
                    HStack {
                        Spacer()
                        Button {
                            rtClose()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white.opacity(0.92))
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(.white.opacity(0.14)))
                                .contentShape(Circle())
                        }
                        .accessibilityLabel("关闭订阅页")
                        .accessibilityIdentifier("paywall.close")
                        .padding(.trailing, 18)
                        .padding(.top, 8)
                    }
                    Spacer()
                }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-RTVerifyPurchase") {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                rtStartPurchase()
            }
            #endif
        }
        .onChange(of: rtEnvironment.rtStore.rtPurchaseSucceeded) { rtSucceeded in
            if rtSucceeded {
                rtIsPurchasing = false
                rtEnvironment.rtUnlockSucceeded()
            }
        }
        .onChange(of: rtEnvironment.rtStore.rtErrorMessage) { rtMessage in
            if let rtMessage { rtLocalError = rtMessage }
            rtIsPurchasing = false
        }
    }

    @ViewBuilder
    private func rtContent(rtHeight: CGFloat?) -> some View {
        VStack(spacing: (rtHeight ?? 900) < 760 ? 8 : 12) {
            RTPaywallHero(rtCompact: (rtHeight ?? 900) < 760)
                .frame(height: (rtHeight ?? 900) < 760 ? 118 : min(max((rtHeight ?? 800) * 0.21, 150), 186))

            VStack(spacing: 8) {
                Text("解锁全部翻译能力")
                    .font(.system(size: (rtHeight ?? 900) < 760 ? 22 : 25, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                Text("AI 对话、写作润色、高级模型与完整语音能力，一次订阅全部开放。")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.66))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: (rtHeight ?? 900) < 760 ? 6 : 8) {
                RTPaywallBenefit(rtIcon: "sparkles", rtTitle: "无限 AI 对话", rtDetail: (rtHeight ?? 900) < 760 ? nil : "随时提问、解释与头脑风暴")
                RTPaywallBenefit(rtIcon: "wand.and.stars", rtTitle: "AI 写作与润色", rtDetail: (rtHeight ?? 900) < 760 ? nil : "语法纠错、语气与长度调整")
                RTPaywallBenefit(rtIcon: "text.bubble.fill", rtTitle: "高级翻译模型", rtDetail: (rtHeight ?? 900) < 760 ? nil : "DeepSeek 与豆包模型可选")
            }

            HStack(spacing: 10) {
                ForEach(rtPlans) { rtPlan in
                    RTPaywallPlanCard(
                        rtPlan: rtPlan,
                        rtSelected: rtSelectedProductID == rtPlan.rtProductID
                    ) {
                        rtSelectedProductID = rtPlan.rtProductID
                    }
                }
            }

            if let rtMessage = rtLocalError {
                Text(rtMessage)
                    .font(.caption)
                    .foregroundStyle(Color.rtHex("#FFB4AB"))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                rtStartPurchase()
            } label: {
                HStack(spacing: 8) {
                    if rtIsPurchasing || rtEnvironment.rtStore.rtIsLoading {
                        ProgressView().tint(.white)
                    }
                    Text(rtEnvironment.rtIsPremium ? "已订阅" : "立即解锁")
                }
            }
            .buttonStyle(RTPaywallButtonStyle())
            .disabled(rtIsPurchasing || rtEnvironment.rtIsPremium)
            .accessibilityIdentifier("paywall.cta")

            Button {
                Task {
                    rtIsPurchasing = true
                    await rtEnvironment.rtStore.rtRestore()
                    if !rtEnvironment.rtStore.rtIsPremium { rtIsPurchasing = false }
                }
            } label: {
                Text("恢复购买")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.78))
                    .frame(height: 30)
                    .contentShape(Rectangle())
            }
            .disabled(rtIsPurchasing)
            .accessibilityIdentifier("paywall.restore")

            VStack(spacing: 5) {
                Text(rtSubscriptionFootnote)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.48))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    Link("使用条款", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/") ?? RTServiceConfiguration.rtPrivacyURL)
                    Link("隐私政策", destination: RTServiceConfiguration.rtPrivacyURL)
                }
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.58))
            }
            .padding(.bottom, (rtHeight ?? 900) < 760 ? 8 : 16)
        }
    }

    private var rtSubscriptionFootnote: String {
        let rtPlan = rtPlans.first(where: { $0.rtProductID == rtSelectedProductID }) ?? rtPlans[0]
        return "\(rtPlan.rtTitle) \(rtPlan.rtPrice)/\(rtPlan.rtPeriod == "每周" ? "周" : "年")，自动续订，可随时在系统设置中取消。"
    }

    private func rtStartPurchase() {
        guard let rtPlan = rtPlans.first(where: { $0.rtProductID == rtSelectedProductID }) else { return }
        rtIsPurchasing = true
        rtLocalError = nil
        Task {
            await rtEnvironment.rtStore.rtPurchase(rtPlan)
            if !rtEnvironment.rtStore.rtIsPremium { rtIsPurchasing = false }
        }
    }
}

private struct RTPaywallButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.rtHex("#3D9BFF"), Color.rtHex("#2F6BFF")],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
                    .opacity(configuration.isPressed ? 0.82 : 1)
            )
            .shadow(color: Color.rtHex("#2F6BFF").opacity(0.5), radius: 16, y: 8)
    }
}

private struct RTPaywallBenefit: View {
    let rtIcon: String
    let rtTitle: String
    let rtDetail: String?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: rtIcon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.rtHex("#8CC8FF"))
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.rtHex("#2F80ED").opacity(0.25)))
            VStack(alignment: .leading, spacing: 1) {
                Text(rtTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                if let rtDetail {
                    Text(rtDetail)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.56))
                }
            }
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.rtHex("#7BE0C4"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.white.opacity(0.055))
        )
    }
}

private struct RTPaywallPlanCard: View {
    let rtPlan: RTSubscriptionPlan
    let rtSelected: Bool
    let rtAction: () -> Void

    var body: some View {
        Button(action: rtAction) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(rtPlan.rtTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: rtSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 15))
                        .foregroundStyle(rtSelected ? Color.rtHex("#7BE0C4") : .white.opacity(0.28))
                }
                Text(rtPlan.rtPrice)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                Text(rtPlan.rtPeriod)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.56))
                if let rtBadge = rtPlan.rtBadge {
                    Text(rtBadge)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(rtPlan.rtBadge == "最划算" ? Color.rtHex("#06251F") : .white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(rtPlan.rtBadge == "最划算" ? Color.rtHex("#7BE0C4") : .white.opacity(0.16)))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(rtSelected ? Color.rtHex("#2F80ED").opacity(0.28) : .white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(rtSelected ? Color.rtHex("#8CC8FF") : .white.opacity(0.12), lineWidth: 1.4)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct RTPaywallHero: View {
    let rtCompact: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.rtHex("#2F80ED").opacity(0.25))
                .frame(width: rtCompact ? 150 : 190, height: rtCompact ? 150 : 190)
                .blur(radius: 8)
            Circle()
                .fill(Color.rtHex("#7BE0C4").opacity(0.18))
                .frame(width: rtCompact ? 110 : 140, height: rtCompact ? 110 : 140)
                .offset(x: rtCompact ? 78 : 96, y: rtCompact ? -38 : -46)
            HStack(spacing: 12) {
                RTFloatingLanguage(rtText: "A", rtDelay: 0)
                    .offset(y: -24)
                RTFloatingLanguage(rtText: "文", rtDelay: 0.6)
                    .offset(y: 16)
                RTFloatingLanguage(rtText: "あ", rtDelay: 1.1)
                    .offset(y: -10)
            }
            Image(systemName: "globe.asia.australia.fill")
                .font(.system(size: rtCompact ? 72 : 88, weight: .light))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white.opacity(0.95), Color.rtHex("#8CC8FF")],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .shadow(color: Color.rtHex("#3D9BFF").opacity(0.55), radius: 22)
            VStack {
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                    Text("AI 驱动的翻译体验")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.82))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(.white.opacity(0.12)))
                .padding(.bottom, 2)
            }
        }
    }
}

private struct RTFloatingLanguage: View {
    let rtText: String
    let rtDelay: Double
    @State private var rtAnimate = false

    var body: some View {
        Text(rtText)
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(.white.opacity(0.16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                    )
            )
            .offset(y: rtAnimate ? -7 : 7)
            .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true).delay(rtDelay), value: rtAnimate)
            .onAppear { rtAnimate = true }
    }
}
