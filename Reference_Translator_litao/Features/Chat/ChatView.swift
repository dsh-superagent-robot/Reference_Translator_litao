import SwiftUI
import UIKit

struct ChatMessage: Identifiable, Equatable {
    enum Role: String {
        case user
        case ai
    }

    let id: String
    let role: Role
    var text: String
    var isStreaming: Bool = false
    var isError: Bool = false
    var feedback: Int? = nil
    var isCollapsed: Bool = false
    let timestamp: Date

    init(role: Role, text: String, isStreaming: Bool = false, isError: Bool = false) {
        self.id = UUID().uuidString
        self.role = role
        self.text = text
        self.isStreaming = isStreaming
        self.isError = isError
        self.timestamp = Date()
    }
}

struct ChatView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var network: NetworkMonitor
    @EnvironmentObject private var quota: QuotaManager
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var synthesizer: SpeechSynthesizer

    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var isStreaming = false
    @State private var showResetAlert = false
    @State private var showQuotaSheet = false
    @State private var toast: String?
    @State private var followUps: [String] = []
    @State private var lastPrompt = ""
    @State private var streamingTask: Task<Void, Never>?
    @State private var aiAvatar = "🦊"
    @FocusState private var inputFocused: Bool

    private let avatars = ["🐱", "🐯", "🐭", "🦊", "🐼", "🐹", "🐨", "🦄", "🐶", "🦁", "🐰", "🐺", "🐻", "🐸", "🐵", "🐤", "🐧", "🦋", "🐴", "🐙", "🦉", "🐝", "🦇", "🍄", "🍃", "🐟", "🦈", "🐚", "🌵", "🐾", "🌻", "🍀"]

    private var suggestions: [AISuggestion] {
        AIService.shared.suggestions(targetLanguage: settings.targetLanguage, count: 4)
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                header
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        if messages.isEmpty {
                            emptyState
                        } else {
                            LazyVStack(alignment: .leading, spacing: 14) {
                                ForEach($messages) { $message in
                                    messageView($message)
                                        .id(message.id)
                                }
                                if !followUps.isEmpty && !isStreaming {
                                    followUpBar
                                }
                                Color.clear.frame(height: 8).id("bottom")
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 10)
                        }
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: messages.count) { _ in scrollToBottom(proxy) }
                    .onChange(of: messages.last?.text) { _ in scrollToBottom(proxy) }
                    .onChange(of: followUps) { _ in scrollToBottom(proxy) }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { inputBar }
        .airToast($toast)
        .onAppear {
            aiAvatar = avatars.randomElement() ?? "🦊"
            AnalyticsService.shared.log("Chat_Open")
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-uiTestChatDemo"), messages.isEmpty {
                messages = [
                    ChatMessage(role: .user, text: "把「今天天气很好」翻译成英文，并解释一下。"),
                    ChatMessage(role: .ai, text: "**翻译结果**\n\nThe weather is nice today.\n\n**关键词**\n\n- weather：天气\n- nice：宜人的、好的\n- today：今天\n\n如果你想更口语一点，也可以说 \"It's lovely out today.\"")
                ]
                followUps = AIService.shared.followUps(for: "weather")
            }
            #endif
        }
        .onDisappear {
            streamingTask?.cancel()
            synthesizer.stop()
        }
        .alert("重置对话", isPresented: $showResetAlert) {
            Button("取消", role: .cancel) {}
            Button("重置", role: .destructive) { resetChat() }
        } message: {
            Text("这会清空当前对话与输入内容，无法撤销。")
        }
        .sheet(isPresented: $showQuotaSheet) {
            ChatQuotaSheet {
                showQuotaSheet = false
                appState.showPaywall(PaywallContext(source: .chatLimit, featureTitle: "AI 对话"))
            }
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: [shareText]) }
    }

    // MARK: 头部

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

            HStack(spacing: 9) {
                Text(aiAvatar)
                    .font(.system(size: 21))
                    .frame(width: 36, height: 36)
                    .background(theme.brand.opacity(0.10), in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text("AI 对话")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(theme.contentLabel)
                    Text(network.isConnected ? "翻译、润色与语言练习" : "当前离线")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.contentSecondary)
                }
            }
            Spacer()
            Button {
                showQuotaSheet = true
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: store.isPro ? "infinity" : "bolt.fill")
                        .font(.system(size: 9, weight: .bold))
                    Text(store.isPro ? "不限" : "\(quota.remaining(.chat)) 条")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(theme.brand)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(theme.brand.opacity(0.10), in: Capsule())
            }
            .buttonStyle(.plain)
            Button {
                showResetAlert = true
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 38, height: 38)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("重置对话")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    // MARK: 空态

    private var emptyState: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 30)
            ZStack {
                Circle().fill(theme.brand.opacity(0.10)).frame(width: 120, height: 120)
                Circle().fill(theme.brand.opacity(0.16)).frame(width: 88, height: 88)
                Text(aiAvatar).font(.system(size: 46))
            }
            VStack(spacing: 6) {
                Text("我能帮你什么？")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text("直接提问，或让我帮你翻译、解释、润色一段文字。")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.contentSecondary)
                    .multilineTextAlignment(.center)
            }
            VStack(spacing: 8) {
                ForEach(suggestions) { suggestion in
                    Button {
                        send(suggestion.text)
                    } label: {
                        HStack(spacing: 10) {
                            Text(suggestion.text)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(theme.contentLabel)
                                .lineLimit(1)
                            Spacer()
                            Text(suggestion.translation)
                                .font(.system(size: 10))
                                .foregroundStyle(theme.contentTertiary)
                                .lineLimit(1)
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(theme.brand)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.separator.opacity(0.25)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill").font(.system(size: 10))
                Text("对话记录只保存在当前会话")
                    .font(.system(size: 10))
            }
            .foregroundStyle(theme.contentTertiary)
            Spacer(minLength: 20)
        }
    }

    // MARK: 消息

    private func messageView(_ message: Binding<ChatMessage>) -> some View {
        let value = message.wrappedValue
        return HStack(alignment: .top, spacing: 8) {
            if value.role == .ai {
                Text(aiAvatar)
                    .font(.system(size: 18))
                    .frame(width: 32, height: 32)
                    .background(theme.cardBackground, in: Circle())
            } else {
                Spacer(minLength: 50)
            }

            VStack(alignment: value.role == .user ? .trailing : .leading, spacing: 5) {
                if value.isStreaming && value.text.isEmpty {
                    loadingBubble
                } else if value.isError {
                    errorBubble(value)
                } else {
                    bubble(value)
                }

                if value.role == .ai && !value.isError && !value.isStreaming {
                    actionBar(value)
                    Text(AIService.cardDisclaimer)
                        .font(.system(size: 8))
                        .foregroundStyle(theme.contentTertiary)
                        .padding(.leading, 2)
                }
            }

            if value.role == .ai {
                Spacer(minLength: 34)
            }
        }
        .id(value.id)
    }

    private var loadingBubble: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(theme.brand.opacity(0.55))
                    .frame(width: 6, height: 6)
                    .scaleEffect(1)
                    .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(index) * 0.15), value: UUID())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func bubble(_ message: ChatMessage) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            MarkdownText(text: message.text)
                .font(.system(size: 15))
                .foregroundStyle(message.role == .user ? .white : theme.contentLabel)
                .lineLimit(message.isCollapsed ? 6 : nil)
            if message.text.count > 280 {
                Button(message.isCollapsed ? "展开" : "收起") {
                    if let index = messages.firstIndex(where: { $0.id == message.id }) {
                        messages[index].isCollapsed.toggle()
                    }
                }
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(message.role == .user ? .white.opacity(0.8) : theme.brand)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            Group {
                if message.role == .user {
                    theme.brandGradient
                } else {
                    theme.cardBackground
                }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(message.role == .user ? Color.clear : theme.separator.opacity(0.22), lineWidth: 1)
        )
    }

    private func errorBubble(_ message: ChatMessage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: message.text.contains("互联网") ? "wifi.exclamationmark" : "exclamationmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.danger)
                Text(message.text)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.contentLabel)
            }
            HStack(spacing: 12) {
                Button("再试一次") { retryLast() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.brand)
                Button("重置对话") { showResetAlert = true }
                    .font(.system(size: 12))
                    .foregroundStyle(theme.contentSecondary)
            }
        }
        .padding(13)
        .background(theme.danger.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(theme.danger.opacity(0.15)))
    }

    private func actionBar(_ message: ChatMessage) -> some View {
        HStack(spacing: 14) {
            chatAction("doc.on.doc", "复制") {
                UIPasteboard.general.string = message.text
                toast = "已复制"
            }
            chatAction("square.and.arrow.up", "分享") {
                shareText = message.text
                showShare = true
            }
            chatAction(message.feedback == 1 ? "hand.thumbsup.fill" : "hand.thumbsup", "有帮助") {
                setFeedback(message, value: 1)
            }
            chatAction(message.feedback == -1 ? "hand.thumbsdown.fill" : "hand.thumbsdown", "没帮助") {
                setFeedback(message, value: -1)
            }
            chatAction("speaker.wave.2.fill", "朗读") {
                if synthesizer.isSpeaking { synthesizer.stop() }
                else { synthesizer.speak(text: message.text, language: AirLanguage.language(for: "zh-Hans") ?? .auto) }
            }
            chatAction("arrow.counterclockwise", "重生成") {
                regenerate()
            }
        }
        .padding(.leading, 2)
    }

    private func chatAction(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.contentTertiary)
                .frame(width: 24, height: 24)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var followUpBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("继续追问").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.contentTertiary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(followUps, id: \.self) { question in
                        Button {
                            send(question)
                        } label: {
                            Text(question)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(theme.brand)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(theme.brand.opacity(0.09), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.leading, 40)
        .padding(.top, 2)
    }

    // MARK: 输入区

    private var inputBar: some View {
        VStack(spacing: 8) {
            if settings.showSuggestions && !messages.isEmpty && messages.count < 4 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(suggestions) { suggestion in
                            HStack(spacing: 4) {
                                Button {
                                    send(suggestion.text)
                                } label: {
                                    Text(suggestion.text)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(theme.contentLabel)
                                }
                                .buttonStyle(.plain)
                                Button {
                                    input = suggestion.text
                                    inputFocused = true
                                } label: {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(theme.brand)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(theme.inputFill, in: Capsule())
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                HStack(spacing: 8) {
                    TextField("给 AI 发消息…", text: $input, axis: .vertical)
                        .font(.system(size: 15))
                        .foregroundStyle(theme.contentLabel)
                        .lineLimit(1...5)
                        .focused($inputFocused)
                        .accessibilityIdentifier("chat.input")
                        .disabled(isStreaming)
                    if !input.isEmpty {
                        Button {
                            input = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 15))
                                .foregroundStyle(theme.contentTertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(theme.separator.opacity(0.25)))

                Button {
                    send(input)
                } label: {
                    Image(systemName: isStreaming ? "ellipsis" : "arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(canSend ? AnyShapeStyle(theme.brandGradient) : AnyShapeStyle(theme.contentTertiary.opacity(0.35)), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .accessibilityLabel("发送")
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 6)
        }
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Rectangle().fill(theme.separator.opacity(0.3)).frame(height: 0.5) }
    }

    private var canSend: Bool { !input.trimmed.isEmpty && !isStreaming }

    @State private var shareText = ""
    @State private var showShare = false

    // MARK: 行为

    private func send(_ raw: String) {
        let prompt = raw.trimmed
        guard !prompt.isEmpty, !isStreaming else { return }
        if !store.isPro, !quota.consume(.chat) {
            showQuotaSheet = true
            return
        }
        lastPrompt = prompt
        input = ""
        inputFocused = false
        followUps = []
        let user = ChatMessage(role: .user, text: prompt)
        var ai = ChatMessage(role: .ai, text: "", isStreaming: true)
        messages.append(user)
        messages.append(ai)
        isStreaming = true

        streamingTask?.cancel()
        streamingTask = Task {
            do {
                var collected = ""
                for try await chunk in AIService.shared.streamAnswer(prompt: prompt,
                                                                     history: messages.filter { $0.role == .user }.map(\.text),
                                                                     offline: !network.isConnected) {
                    collected += chunk
                    await MainActor.run {
                        if let index = messages.firstIndex(where: { $0.id == ai.id }) {
                            messages[index].text = collected
                        }
                    }
                }
                await MainActor.run {
                    if let index = messages.firstIndex(where: { $0.id == ai.id }) {
                        messages[index].isStreaming = false
                        if messages[index].text.isBlank {
                            messages[index].text = "没有生成内容，请再试一次。"
                            messages[index].isError = true
                        }
                    }
                    isStreaming = false
                    followUps = AIService.shared.followUps(for: prompt)
                    AnalyticsService.shared.log("Chat_Answer_Success")
                }
            } catch {
                await MainActor.run {
                    if let index = messages.firstIndex(where: { $0.id == ai.id }) {
                        messages[index].isStreaming = false
                        messages[index].isError = true
                        messages[index].text = (error as? LocalizedError)?.errorDescription ?? "出了点问题，要再试一次吗？"
                    }
                    isStreaming = false
                    if !network.isConnected {
                        followUps = []
                    }
                }
            }
        }
    }

    private func retryLast() {
        guard !lastPrompt.isEmpty else { return }
        messages.removeAll { $0.isError }
        send(lastPrompt)
    }

    private func regenerate() {
        guard !lastPrompt.isEmpty else { return }
        if let last = messages.last, last.role == .ai {
            messages.removeLast()
        }
        send(lastPrompt)
    }

    private func setFeedback(_ message: ChatMessage, value: Int) {
        guard let index = messages.firstIndex(where: { $0.id == message.id }) else { return }
        messages[index].feedback = messages[index].feedback == value ? nil : value
        Haptics.selection()
    }

    private func resetChat() {
        streamingTask?.cancel()
        streamingTask = nil
        messages.removeAll()
        input = ""
        followUps = []
        isStreaming = false
        lastPrompt = ""
        toast = "对话已重置"
        AnalyticsService.shared.log("Chat_Reset")
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }
}

// MARK: - Markdown 渲染

struct MarkdownText: View {
    let text: String

    var body: some View {
        if let attributed = try? AttributedString(markdown: text,
                                                  options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            Text(attributed)
        } else {
            Text(text)
        }
    }
}

// MARK: - 额度耗尽

struct ChatQuotaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    var onUpgrade: () -> Void

    private let points = [
        ("bubble.left.and.bubble.right.fill", "畅聊不限次数"),
        ("bolt.fill", "更快完成翻译与润色"),
        ("app.badge.fill", "解锁全部高级能力")
    ]

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 18) {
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
                    Circle().fill(theme.brand.opacity(0.12)).frame(width: 86, height: 86)
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(theme.brand)
                }
                VStack(spacing: 6) {
                    Text("今日免费对话次数已用完")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(theme.contentLabel)
                        .multilineTextAlignment(.center)
                    Text("升级会员，继续和我聊天。")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.contentSecondary)
                }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                        HStack(spacing: 10) {
                            Image(systemName: point.0)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(theme.brand)
                                .frame(width: 28, height: 28)
                                .background(theme.brand.opacity(0.10), in: Circle())
                            Text(point.1).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.contentLabel)
                            Spacer()
                        }
                    }
                    Text("明天 0 点会恢复免费额度。")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.contentTertiary)
                }
                .padding(16)
                .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                AirPrimaryButton(title: "立即升级", systemImage: "crown.fill") {
                    dismiss()
                    onUpgrade()
                }
                Button("明天再来") { dismiss() }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.contentSecondary)
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .presentationDetents([.fraction(0.72), .large])
        .presentationDragIndicator(.visible)
    }
}
