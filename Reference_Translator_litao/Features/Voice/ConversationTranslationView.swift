import SwiftUI
import AVFoundation

struct ConversationEntry: Identifiable {
    let id = UUID()
    let side: ConversationSide
    let sourceText: String
    let targetText: String
    let sourceLanguage: AirLanguage
    let targetLanguage: AirLanguage
    let time: Date
}

enum ConversationSide {
    case left
    case right

    var opposite: ConversationSide { self == .left ? .right : .left }
}

enum ConversationSessionState: String {
    case idle
    case connecting
    case loading
    case connected
    case userDisconnected
    case languageNotSupported

    var title: String {
        switch self {
        case .idle: return "准备就绪"
        case .connecting: return "正在连接…"
        case .loading: return "正在翻译…"
        case .connected: return "对话进行中"
        case .userDisconnected: return "会话已结束"
        case .languageNotSupported: return "语言暂不支持"
        }
    }
}

struct ConversationTranslationView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var speech: SpeechRecognizer
    @EnvironmentObject private var synthesizer: SpeechSynthesizer
    @EnvironmentObject private var quota: QuotaManager
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var network: NetworkMonitor

    @State private var leftLanguage: AirLanguage = AirLanguage.language(for: "en") ?? .auto
    @State private var rightLanguage: AirLanguage = AirLanguage.language(for: "zh-Hans") ?? .auto
    @State private var activeSide: ConversationSide = .left
    @State private var entries: [ConversationEntry] = []
    @State private var isProcessing = false
    @State private var sessionState: ConversationSessionState = .idle
    @State private var showModePicker = false
    @State private var showLeftPicker = false
    @State private var showRightPicker = false
    @State private var showTextEntry = false
    @State private var showFeedback = false
    @State private var showQuota = false
    @State private var toast: String?
    @State private var lowVolume = false
    @State private var handsfreePercent = RemoteConfig.shared.conversationHandsfreeInitialPercent
    @State private var feedbackPositive: Bool?
    @State private var hasConsumedSession = false
    @State private var conversationEndedCount = 0
    @State private var liveText = ""
    @State private var inactivityTask: Task<Void, Never>?

    private var mode: ConversationMode { settings.conversationMode }
    private var activeLanguage: AirLanguage { activeSide == .left ? leftLanguage : rightLanguage }
    private var otherLanguage: AirLanguage { activeSide == .left ? rightLanguage : leftLanguage }

    private var latestLeftText: String {
        if activeSide == .left, !liveText.isBlank { return liveText }
        return entries.last(where: { $0.side == .left })?.sourceText ??
        entries.last(where: { $0.side == .right })?.targetText ?? "点击麦克风开始说话"
    }

    private var latestRightText: String {
        if activeSide == .right, !liveText.isBlank { return liveText }
        return entries.last(where: { $0.side == .right })?.sourceText ??
        entries.last(where: { $0.side == .left })?.targetText ?? "译文会显示在这里"
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "061A2E"), Color(hex: "0A2D4D"), Color(hex: "07131F")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            RadialGradient(colors: [theme.brand.opacity(0.22), .clear],
                           center: .topTrailing, startRadius: 20, endRadius: 420)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                languagePanels
                statusBar
                transcript
                if entries.isEmpty { quickPhrases }
                bottomControls
            }
        }
        .preferredColorScheme(.dark)
        .airToast($toast)
        .onAppear(perform: prepare)
        .onDisappear {
            speech.stop()
            synthesizer.stop()
            inactivityTask?.cancel()
        }
        .onChange(of: speech.state) { state in
            if state == .idle, speech.isRecording == false, !isProcessing, let transcript = pendingFinalTranscript() {
                liveText = ""
                process(transcript, side: activeSide)
            }
        }
        .onChange(of: speech.partialTranscript) { value in
            if speech.isRecording { liveText = value }
        }
        .sheet(isPresented: $showModePicker) {
            ConversationModeSheet(selection: mode) { selected in
                settings.setConversationMode(selected)
                settings.hasSeenConversationModePicker = true
                showModePicker = false
            }
        }
        .sheet(isPresented: $showLeftPicker) {
            LanguageSelectionSheet(title: "左侧语言", selection: $leftLanguage, allowsAuto: false)
        }
        .sheet(isPresented: $showRightPicker) {
            LanguageSelectionSheet(title: "右侧语言", selection: $rightLanguage, allowsAuto: false)
        }
        .sheet(isPresented: $showTextEntry) {
            ConversationTextEntrySheet(language: activeLanguage) { value in
                showTextEntry = false
                process(value, side: activeSide)
            }
        }
        .sheet(isPresented: $showFeedback) {
            ConversationFeedbackSheet(leftLanguage: leftLanguage,
                                      rightLanguage: rightLanguage,
                                      positive: $feedbackPositive) { positive in
                settings.feedbackAppeared = true
                showFeedback = false
                AnalyticsService.shared.log(positive ? "v2v_feedback_positive" : "v2v_feedback_negative")
                finishClose()
            }
        }
        .sheet(isPresented: $showQuota) {
            ConversationQuotaSheet {
                showQuota = false
                appState.showPaywall(PaywallContext(source: .quota, featureTitle: "对话翻译"))
            }
        }
        .onAppear {
            if !settings.hasSeenConversationModePicker { showModePicker = true }
            checkVolume()
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button { requestClose() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.13), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")

            VStack(alignment: .leading, spacing: 1) {
                Text("对话翻译")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)
                Text(mode == .handsfree ? "免手持模式" : "手动模式")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
            Button {
                showModePicker = true
            } label: {
                Text(handsfreePercent > 0 && mode == .handsfree ? "免手持 \(handsfreePercent)%" : "切换模式")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
            Button {
                if entries.isEmpty { dismiss() } else { requestClose() }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.13), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("更多")
            .confirmationDialog("对话选项", isPresented: $showMoreActions, titleVisibility: .visible) {
                Button("结束会话", role: .destructive) { requestClose() }
                Button("清除记录", role: .destructive) {
                    entries.removeAll()
                    conversationEndedCount = 0
                }
                Button("取消", role: .cancel) {}
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }

    @State private var showMoreActions = false

    private var languagePanels: some View {
        HStack(spacing: 10) {
            languagePanel(side: .left, language: leftLanguage, text: latestLeftText)
            languagePanel(side: .right, language: rightLanguage, text: latestRightText)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    private func languagePanel(side: ConversationSide, language: AirLanguage, text: String) -> some View {
        let active = activeSide == side
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                if side == .left { showLeftPicker = true } else { showRightPicker = true }
            } label: {
                HStack(spacing: 5) {
                    Text(language.flag).font(.system(size: 14))
                    Text(language.displayName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).foregroundStyle(.white.opacity(0.5))
                    Spacer()
                }
            }
            .buttonStyle(.plain)

            Text(text)
                .font(.system(size: 13, weight: active ? .medium : .regular))
                .foregroundStyle(.white.opacity(text == "译文会显示在这里" || text == "点击麦克风开始说话" ? 0.4 : 0.9))
                .lineLimit(3)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)

            if active {
                HStack(spacing: 4) {
                    Circle().fill(theme.brand).frame(width: 5, height: 5)
                    Text(speech.isRecording ? "正在聆听" : "当前发言方")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(active ? 0.13 : 0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(active ? theme.brand.opacity(0.5) : Color.white.opacity(0.06), lineWidth: 1)
        )
        .onTapGesture {
            activeSide = side
            Haptics.selection()
        }
    }

    private var statusBar: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(sessionState == .connected ? theme.success : (sessionState == .loading || sessionState == .connecting ? theme.warning : Color.white.opacity(0.4)))
                .frame(width: 5, height: 5)
            Text(sessionState.title)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.6))
            if lowVolume {
                Text("· 请调高音量")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(theme.warning)
            }
            if !network.isConnected {
                Text("· 无网络，使用离线引擎")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(theme.warning)
            }
            Spacer()
            if !store.isPro {
                Text("今日剩余 \(quota.remaining(.conversation)) 次")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 12) {
                    if entries.isEmpty {
                        VStack(spacing: 10) {
                            ZStack {
                                Circle().fill(theme.brand.opacity(0.18)).frame(width: 78, height: 78)
                                Image(systemName: "bubble.left.and.bubble.right.fill")
                                    .font(.system(size: 28))
                                    .foregroundStyle(theme.brand)
                            }
                            Text("开始一段对话")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("点击下方麦克风，或输入文字开始。\n译文会自动朗读，方便面对面交流。")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.5))
                                .multilineTextAlignment(.center)
                                .lineSpacing(3)
                        }
                        .padding(.top, 26)
                    }
                    ForEach(entries) { entry in
                        entryView(entry)
                            .id(entry.id)
                    }
                    if isProcessing {
                        HStack(spacing: 6) {
                            ProgressView().tint(.white).scaleEffect(0.7)
                            Text("正在翻译…").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    Color.clear.frame(height: 6).id("bottom")
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 8)
            }
            .onChange(of: entries.count) { _ in
                withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func entryView(_ entry: ConversationEntry) -> some View {
        HStack(alignment: .bottom, spacing: 6) {
            if entry.side == .right { Spacer(minLength: 40) }
            VStack(alignment: entry.side == .left ? .leading : .trailing, spacing: 5) {
                HStack(spacing: 5) {
                    Text(entry.sourceLanguage.flag).font(.system(size: 11))
                    Text(entry.sourceText)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Text(entry.targetText)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Text(entry.targetLanguage.flag).font(.system(size: 10))
                    Text(entry.targetLanguage.displayName)
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.45))
                    Text(DateFormatters.list.string(from: entry.time))
                        .font(.system(size: 8))
                        .foregroundStyle(.white.opacity(0.3))
                    Button {
                        synthesizer.speak(text: entry.targetText, language: entry.targetLanguage)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(theme.brand)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(entry.side == .left ? Color.white.opacity(0.10) : theme.brand.opacity(0.28))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.06), lineWidth: 1)
            )
            if entry.side == .left { Spacer(minLength: 40) }
        }
    }

    private var quickPhrases: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                Text("快速开始")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.4))
                ForEach(["你好", "谢谢你", "这个多少钱？", "我需要帮助"], id: \.self) { phrase in
                    Button {
                        process(phrase, side: activeSide)
                    } label: {
                        Text(phrase)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.10), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
        }
        .padding(.bottom, 8)
    }

    private var bottomControls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 18) {
                Button {
                    activeSide = .left
                    showTextEntry = true
                } label: {
                    bottomControl(icon: "keyboard", title: "输入")
                }
                .buttonStyle(.plain)

                Button {
                    if showModePicker { return }
                    showModePicker = true
                } label: {
                    bottomControl(icon: mode.systemImage, title: "模式")
                }
                .buttonStyle(.plain)

                micButton

                Button {
                    activeSide = activeSide.opposite
                    Haptics.selection()
                } label: {
                    bottomControl(icon: "arrow.left.arrow.right", title: "换边")
                }
                .buttonStyle(.plain)

                Button {
                    if synthesizer.isSpeaking { synthesizer.stop() }
                    else if let last = entries.last { synthesizer.speak(text: last.targetText, language: last.targetLanguage) }
                } label: {
                    bottomControl(icon: synthesizer.isSpeaking ? "stop.fill" : "speaker.wave.2.fill", title: "朗读")
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 2)

            HStack(spacing: 6) {
                Image(systemName: "hand.tap.fill").font(.system(size: 9))
                Text(activeSide == .left ? "\(leftLanguage.displayName) → \(rightLanguage.displayName)" : "\(rightLanguage.displayName) → \(leftLanguage.displayName)")
                    .font(.system(size: 10, weight: .medium))
                Text("· 点击麦克风开始或停止")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .foregroundStyle(.white.opacity(0.6))
        }
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.black.opacity(0.0), Color.black.opacity(0.35)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }

    private func bottomControl(icon: String, title: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold))
            Text(title).font(.system(size: 9))
        }
        .foregroundStyle(.white.opacity(0.75))
        .frame(width: 44)
    }

    private var micButton: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let pulse = speech.isRecording ? 1 + 0.10 * (0.5 + 0.5 * sin(t * 4)) : 1
            ZStack {
                Circle()
                    .fill(theme.brand.opacity(speech.isRecording ? 0.20 : 0.10))
                    .frame(width: 78, height: 78)
                    .scaleEffect(pulse)
                Circle()
                    .fill(theme.brand.opacity(0.28))
                    .frame(width: 62, height: 62)
                Circle()
                    .fill(theme.brandGradient)
                    .frame(width: 54, height: 54)
                    .shadow(color: theme.brand.opacity(0.4), radius: 14, y: 6)
                Image(systemName: speech.isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .onTapGesture { toggleRecording() }
            .accessibilityLabel(speech.isRecording ? "停止录音" : "开始录音")
        }
        .frame(width: 80, height: 80)
    }

    // MARK: 行为

    private func prepare() {
        handsfreePercent = RemoteConfig.shared.conversationHandsfreeInitialPercent
        if !settings.hasSeenConversationModePicker { showModePicker = true }
        checkVolume()
        if let left = AirLanguage.language(for: settings.sourceLanguageCode), !left.isAuto { leftLanguage = left }
        if let right = AirLanguage.language(for: settings.targetLanguageCode), !right.isAuto { rightLanguage = right }
        activeSide = .left
    }

    private func checkVolume() {
        let volume = AVAudioSession.sharedInstance().outputVolume
        lowVolume = volume > 0 && volume < RemoteConfig.shared.conversationLowVolumeThreshold
    }

    private func pendingFinalTranscript() -> String? {
        let text = speech.transcript.trimmed
        return text.isEmpty ? nil : text
    }

    private func toggleRecording() {
        if speech.isRecording {
            isProcessing = true
            let transcript = speech.transcript.trimmed
            speech.stop()
            if transcript.isEmpty {
                isProcessing = false
                toast = "没有听到语音，请再试一次"
            } else {
                process(transcript, side: activeSide)
            }
        } else {
            guard consumeSessionIfNeeded() else { return }
            sessionState = .connecting
            isProcessing = false
            Task {
                do {
                    try await speech.start(language: activeLanguage)
                    sessionState = .connected
                    liveText = ""
                } catch {
                    sessionState = .idle
                    toast = (error as? LocalizedError)?.errorDescription ?? "无法开始语音识别"
                }
            }
        }
    }

    private func consumeSessionIfNeeded() -> Bool {
        if hasConsumedSession { return true }
        if !store.isPro {
            guard quota.isAvailable(.conversation) else {
                showQuota = true
                return false
            }
            quota.consume(.conversation)
        }
        hasConsumedSession = true
        if mode == .handsfree {
            handsfreePercent = max(0, handsfreePercent - RemoteConfig.shared.conversationHandsfreePerSessionCost)
            if handsfreePercent <= 0 {
                settings.setConversationMode(.defaultMode)
                toast = "免手持额度已用完，已切换到手动模式"
            }
        }
        return true
    }

    private func process(_ text: String, side: ConversationSide) {
        let original = text.trimmed
        guard !original.isEmpty else { return }
        let source = side == .left ? leftLanguage : rightLanguage
        let target = side == .left ? rightLanguage : leftLanguage
        guard source.code != target.code else {
            toast = "两侧语言相同，请选择不同语言"
            return
        }
        isProcessing = true
        sessionState = .loading
        activeSide = side
        liveText = original
        AnalyticsService.shared.log("Conversation_Translate_Start", ["from": source.code, "to": target.code])

        Task {
            do {
                let output = try await TranslationEngine.shared.translate(text: original,
                                                                          source: source,
                                                                          target: target,
                                                                          model: .all[0])
                await MainActor.run {
                    let entry = ConversationEntry(side: side,
                                                  sourceText: original,
                                                  targetText: output.targetText,
                                                  sourceLanguage: source,
                                                  targetLanguage: target,
                                                  time: Date())
                    entries.append(entry)
                    isProcessing = false
                    sessionState = .connected
                    liveText = ""
                    Haptics.success()
                    synthesizer.speak(text: output.targetText, language: target)
                    scheduleInactivity()
                }
            } catch {
                await MainActor.run {
                    isProcessing = false
                    sessionState = .idle
                    toast = (error as? LocalizedError)?.errorDescription ?? "翻译失败，请重试"
                }
            }
        }
    }

    private func scheduleInactivity() {
        inactivityTask?.cancel()
        inactivityTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(RemoteConfig.shared.conversationInactivityTimeout * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                sessionState = .idle
                toast = "对话已暂停，点击麦克风继续"
            }
        }
    }

    private func requestClose() {
        if entries.isEmpty {
            finishClose()
        } else if !settings.feedbackAppeared {
            feedbackPositive = nil
            AnalyticsService.shared.log("v2v_feedback_displayed")
            showFeedback = true
        } else {
            finishClose()
        }
    }

    private func finishClose() {
        conversationEndedCount += 1
        speech.stop()
        synthesizer.stop()
        settings.sourceLanguageCode = leftLanguage.code
        settings.targetLanguageCode = rightLanguage.code
        dismiss()
    }
}

// MARK: - 模式选择

struct ConversationModeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    let selection: ConversationMode
    var onSelect: (ConversationMode) -> Void

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 18) {
                HStack {
                    Text("选择对话模式")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.contentLabel)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                            .foregroundStyle(theme.contentSecondary)
                            .frame(width: 32, height: 32)
                            .background(theme.inputFill, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                Text("两种模式都可以随时切换。")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.contentSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ForEach(ConversationMode.allCases) { mode in
                    Button {
                        onSelect(mode)
                        dismiss()
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(theme.brand)
                                .frame(width: 48, height: 48)
                                .background(theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(mode.title)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(theme.contentLabel)
                                Text(mode.subtitle)
                                    .font(.system(size: 12))
                                    .foregroundStyle(theme.contentSecondary)
                            }
                            Spacer()
                            if mode == selection {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.brand)
                            }
                        }
                        .padding(14)
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Text("免手持模式会消耗额外额度，用尽后自动切换到手动模式。")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentTertiary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 24)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - 文本输入

struct ConversationTextEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    let language: AirLanguage
    var onSubmit: (String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("输入\(language.displayName)文字")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(theme.contentLabel)
                    Spacer()
                    Button("取消") { dismiss() }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.contentSecondary)
                }
                TextEditor(text: $text)
                    .font(.system(size: 16))
                    .foregroundStyle(theme.contentLabel)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .frame(height: 140)
                    .background(theme.inputFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .focused($focused)
                AirPrimaryButton(title: "翻译并继续", systemImage: "arrow.right", enabled: !text.trimmed.isEmpty) {
                    onSubmit(text)
                    dismiss()
                }
            }
            .padding(20)
        }
        .presentationDetents([.medium])
        .onAppear { focused = true }
    }
}

// MARK: - 反馈

struct ConversationFeedbackSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    let leftLanguage: AirLanguage
    let rightLanguage: AirLanguage
    @Binding var positive: Bool?
    var onFinish: (Bool) -> Void

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 16) {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                            .foregroundStyle(theme.contentSecondary)
                            .frame(width: 32, height: 32)
                            .background(theme.inputFill, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                ZStack {
                    Circle().fill(theme.brand.opacity(0.12)).frame(width: 80, height: 80)
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(theme.brand)
                }
                VStack(spacing: 4) {
                    Text("你喜欢这次对话吗？")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.contentLabel)
                    Text("\(leftLanguage.displayName) ↔ \(rightLanguage.displayName)")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.brand)
                    Text("请花一点时间评价你的体验")
                        .font(.system(size: 12))
                        .foregroundStyle(theme.contentSecondary)
                }
                HStack(spacing: 14) {
                    feedbackButton(icon: "hand.thumbsdown", selected: positive == false) {
                        positive = false
                        Haptics.light()
                    }
                    feedbackButton(icon: "hand.thumbsup", selected: positive == true) {
                        positive = true
                        Haptics.light()
                    }
                }
                AirPrimaryButton(title: "完成", enabled: positive != nil) {
                    onFinish(positive ?? false)
                }
                Button("跳过") { onFinish(false) }
                    .font(.system(size: 12))
                    .foregroundStyle(theme.contentSecondary)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
        }
        .presentationDetents([.medium])
    }

    private func feedbackButton(icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: selected ? "\(icon).fill" : icon)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(selected ? theme.brand : theme.contentSecondary)
                .frame(width: 70, height: 60)
                .background(selected ? theme.brand.opacity(0.12) : theme.inputFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 额度

struct ConversationQuotaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    var onUpgrade: () -> Void

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 16) {
                Image(systemName: "waveform.circle.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(theme.brand)
                Text("今日免费对话次数已用完")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text("升级会员即可继续面对面交流，明天 0 点也会恢复免费额度。")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.contentSecondary)
                    .multilineTextAlignment(.center)
                AirPrimaryButton(title: "立即升级", systemImage: "crown.fill") {
                    dismiss()
                    onUpgrade()
                }
                Button("明天再来") { dismiss() }
                    .font(.system(size: 12))
                    .foregroundStyle(theme.contentSecondary)
            }
            .padding(24)
        }
        .presentationDetents([.fraction(0.55)])
    }
}
