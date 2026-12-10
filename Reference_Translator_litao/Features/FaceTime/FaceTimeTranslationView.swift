import SwiftUI
import AVFoundation
import GroupActivities

// MARK: - SharePlay 活动

struct FaceTimeTranslationActivity: GroupActivity {
    static let activityIdentifier = "com.random.applications.unique.facetime"

    var metadata: GroupActivityMetadata {
        var metadata = GroupActivityMetadata()
        metadata.title = "通话翻译"
        metadata.subtitle = "在通话中实时翻译双方语音"
        metadata.type = .generic
        return metadata
    }
}

// MARK: - 通话翻译

struct FaceTimeTranslationView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var synthesizer: SpeechSynthesizer
    @EnvironmentObject private var network: NetworkMonitor

    @State private var leftLanguage: AirLanguage = AirLanguage.language(for: "en") ?? .auto
    @State private var rightLanguage: AirLanguage = AirLanguage.language(for: "zh-Hans") ?? .auto
    @State private var messages: [FaceTimeMessage] = []
    @State private var input = ""
    @State private var isTranslating = false
    @State private var isSessionActive = false
    @State private var isEligible = false
    @State private var showLeftPicker = false
    @State private var showRightPicker = false
    @State private var showEndDialog = false
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var toast: String?
    @State private var showLanguageAlert = false

    private var conversationID: String { "facetime-demo-1" }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                SettingsSubHeader(title: "通话翻译", subtitle: "FaceTime / SharePlay") { dismiss() }
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        availabilityCard
                        languageCard
                        if isSessionActive {
                            conversationCard
                            inputCard
                        } else {
                            startCard
                        }
                    }
                    .padding(20)
                }
            }
        }
        .airToast($toast)
        .onAppear {
            load()
            isEligible = UIApplication.shared.canOpenURL(URL(string: "facetime://")!)
            AnalyticsService.shared.log("FaceTime_Translation_Open")
        }
        .sheet(isPresented: $showLeftPicker) {
            LanguageSelectionSheet(title: "左侧语言", selection: $leftLanguage, allowsAuto: false)
        }
        .sheet(isPresented: $showRightPicker) {
            LanguageSelectionSheet(title: "右侧语言", selection: $rightLanguage, allowsAuto: false)
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .confirmationDialog("结束通话翻译", isPresented: $showEndDialog, titleVisibility: .visible) {
            Button("为所有人结束", role: .destructive) { endSession() }
            Button("仅自己离开", role: .destructive) { endSession() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("离开后你将会丢失当前会话。")
        }
        .alert("语言不可用", isPresented: $showLanguageAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("两种语言不能相同，请重新选择。")
        }
    }

    private var availabilityCard: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(theme.brand.opacity(0.12)).frame(width: 46, height: 46)
                Image(systemName: "shareplay")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(theme.brand)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(isEligible ? "SharePlay 可用" : "SharePlay 暂不可用")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                Text(isEligible
                     ? "可在支持的通话中邀请对方加入翻译会话。"
                     : "当前环境未启用 SharePlay，可先使用演练模式体验完整流程。")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentSecondary)
                    .lineSpacing(2)
            }
            Spacer()
            Circle()
                .fill(isEligible ? theme.success : theme.warning)
                .frame(width: 7, height: 7)
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var languageCard: some View {
        HStack(spacing: 10) {
            Button { showLeftPicker = true } label: {
                languagePill(leftLanguage)
            }
            .buttonStyle(.plain)
            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.brand)
            Button { showRightPicker = true } label: {
                languagePill(rightLanguage)
            }
            .buttonStyle(.plain)
            Spacer()
            if !network.isConnected {
                HStack(spacing: 4) {
                    Image(systemName: "wifi.slash").font(.system(size: 10))
                    Text("无网络").font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(theme.warning)
            }
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func languagePill(_ language: AirLanguage) -> some View {
        HStack(spacing: 4) {
            Text(language.flag).font(.system(size: 13))
            Text(language.displayName).font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.contentLabel)
            Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).foregroundStyle(theme.contentTertiary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(theme.inputFill, in: Capsule())
    }

    private var startCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(theme.brand.opacity(0.10)).frame(width: 96, height: 96)
                Image(systemName: "person.2.wave.2.fill")
                    .font(.system(size: 38, weight: .medium))
                    .foregroundStyle(theme.brand)
            }
            Text("在通话中翻译")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(theme.contentLabel)
            Text("将翻译会话加入 FaceTime 或 SharePlay，双方说话时会自动显示并朗读译文。\n真实 SharePlay 需要系统权限；这里提供同流程的本地演练。")
                .font(.system(size: 12))
                .foregroundStyle(theme.contentSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
            AirPrimaryButton(title: "开始演练", systemImage: "shareplay") {
                startSession()
            }
            Text("麦克风与语音识别的用途说明已在系统权限中提供。")
                .font(.system(size: 9))
                .foregroundStyle(theme.contentTertiary)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var conversationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle().fill(theme.success).frame(width: 7, height: 7)
                Text("会话进行中 · \(leftLanguage.displayName) ↔ \(rightLanguage.displayName)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(theme.contentSecondary)
                Spacer()
                Button("分享") {
                    shareItems = [messages.map { "\($0.sourceText)\n\($0.translation)" }.joined(separator: "\n\n")]
                    showShare = true
                    AnalyticsService.shared.log("FaceTimeTranslation_Share")
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.brand)
            }

            if messages.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "ellipsis.bubble")
                        .font(.system(size: 30))
                        .foregroundStyle(theme.contentTertiary)
                    Text("正在等待其他人加入…")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.contentSecondary)
                    Text("先发一句话，模拟对方加入后开始双向翻译。")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.contentTertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                ForEach(messages) { message in
                    faceTimeMessage(message)
                }
            }

            Button("结束会话") { showEndDialog = true }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(theme.danger)
                .padding(.top, 4)
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func faceTimeMessage(_ message: FaceTimeMessage) -> some View {
        HStack(alignment: .top, spacing: 8) {
            if message.type == .sender {
                Spacer(minLength: 30)
            }
            VStack(alignment: message.type == .sender ? .trailing : .leading, spacing: 4) {
                Text(message.username)
                    .font(.system(size: 9))
                    .foregroundStyle(theme.contentTertiary)
                if message.type == .joined || message.type == .left {
                    Text(message.text)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.contentSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.inputFill, in: Capsule())
                } else {
                    Text(message.sourceText)
                        .font(.system(size: 11))
                        .foregroundStyle(theme.contentSecondary)
                    Text(message.translation)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.contentLabel)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(message.type == .sender ? theme.brand.opacity(0.14) : theme.inputFill)
                        )
                }
            }
            if message.type != .sender {
                Spacer(minLength: 30)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var inputCard: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("输入\(leftLanguage.displayName)或\(rightLanguage.displayName)文字…", text: $input, axis: .vertical)
                    .font(.system(size: 14))
                    .foregroundStyle(theme.contentLabel)
                    .lineLimit(1...3)
                Button {
                    translateInput()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(theme.brandGradient, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(input.trimmed.isEmpty || isTranslating)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(theme.inputFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text("演练模式：输入文字即可模拟通话中的语音翻译。")
                .font(.system(size: 9))
                .foregroundStyle(theme.contentTertiary)
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: 行为

    private func startSession() {
        guard leftLanguage.code != rightLanguage.code else {
            showLanguageAlert = true
            return
        }
        isSessionActive = true
        messages = [
            FaceTimeMessage(type: .joined, username: "系统", text: "你已加入通话翻译", sourceText: "", translation: ""),
            FaceTimeMessage(type: .joined, username: "对方", text: "对方已加入会话", sourceText: "", translation: "")
        ]
        AnalyticsService.shared.log("FaceTime_Session_Start", ["left": leftLanguage.code, "right": rightLanguage.code])
        save()
    }

    private func endSession() {
        messages.append(FaceTimeMessage(type: .left, username: "系统", text: "你已离开会话", sourceText: "", translation: ""))
        isSessionActive = false
        save()
        AnalyticsService.shared.log("FaceTime_Session_End")
        toast = "会话已结束"
    }

    private func translateInput() {
        let text = input.trimmed
        guard !text.isEmpty else { return }
        if !network.isConnected {
            toast = "无网络连接，请检查网络后重试"
            return
        }
        isTranslating = true
        let detected = AirLanguage.detect(text) ?? leftLanguage
        let target = detected.code == leftLanguage.code ? rightLanguage : leftLanguage
        let speakerSide: FaceTimeMessageType = detected.code == leftLanguage.code ? .sender : .receiver
        Task {
            do {
                let output = try await TranslationEngine.shared.translate(text: text,
                                                                          source: detected,
                                                                          target: target,
                                                                          model: .all[0])
                await MainActor.run {
                    messages.append(FaceTimeMessage(type: speakerSide,
                                                    username: speakerSide == .sender ? "你" : "对方",
                                                    text: "",
                                                    sourceText: output.sourceText,
                                                    translation: output.targetText))
                    input = ""
                    isTranslating = false
                    save()
                    synthesizer.speak(text: output.targetText, language: target)
                    analyticsTranslate()
                }
            } catch {
                await MainActor.run {
                    isTranslating = false
                    toast = (error as? LocalizedError)?.errorDescription ?? "翻译失败，请重试"
                }
            }
        }
    }

    private func analyticsTranslate() {
        AnalyticsService.shared.log("FaceTime_Translate_Success")
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: "facetime.demo.messages"),
              let decoded = try? JSONDecoder().decode([FaceTimeMessage].self, from: data) else { return }
        messages = decoded
        isSessionActive = !messages.isEmpty
    }

    private func save() {
        if let data = try? JSONEncoder().encode(messages) {
            UserDefaults.standard.set(data, forKey: "facetime.demo.messages")
        }
    }
}

// MARK: - 消息模型

enum FaceTimeMessageType: String, Codable {
    case sender
    case receiver
    case joined
    case left
}

struct FaceTimeMessage: Identifiable, Codable {
    var id: String = UUID().uuidString
    let type: FaceTimeMessageType
    let username: String
    let text: String
    let sourceText: String
    let translation: String
    let time: Date = Date()
}
