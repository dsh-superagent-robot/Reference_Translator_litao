import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var network: NetworkMonitor
    @EnvironmentObject private var speechSynthesizer: SpeechSynthesizer

    @State private var text = ""
    @State private var output: TranslationOutput?
    @State private var recordID: String?
    @State private var failure: String?
    @State private var isTranslating = false
    @State private var translationTask: Task<Void, Never>?
    @State private var showSourcePicker = false
    @State private var showTargetPicker = false
    @State private var showModelPicker = false
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var toast: String?

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "早上好"
        case 12..<18: return "下午好"
        default: return "晚上好"
        }
    }

    private var suggestions: [AISuggestion] {
        AIService.shared.suggestions(targetLanguage: settings.targetLanguage, count: RemoteConfig.shared.suggestionsCount)
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    greetingBlock
                    translationCard
                    quickActions
                    if !network.isConnected { offlineCard }
                    if !store.isPro { proCard }
                    if settings.showRecents, !history.records.isEmpty { recentSection }
                    footer
                }
                .padding(.horizontal, AirSpacing.page)
                .padding(.top, 4)
                .padding(.bottom, 36)
            }
        }
        .airToast($toast)
        .sheet(isPresented: $showSourcePicker) {
            LanguageSelectionSheet(title: "源语言",
                                   selection: Binding(get: { settings.sourceLanguage },
                                                      set: { settings.sourceLanguage = $0 }),
                                   allowsAuto: true)
        }
        .sheet(isPresented: $showTargetPicker) {
            LanguageSelectionSheet(title: "目标语言",
                                   selection: Binding(get: { settings.targetLanguage },
                                                      set: { settings.targetLanguage = $0 }),
                                   allowsAuto: false)
        }
        .sheet(isPresented: $showModelPicker) { ModelSelectionSheet() }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-uiTestHomeTranslation"), output == nil {
                text = "Hello"
                translate()
            }
            #endif
        }
        .onDisappear { translationTask?.cancel() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                hideKeyboard()
                withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                    appState.isSideMenuOpen = true
                }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 42, height: 42)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(theme.separator.opacity(0.3)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("打开菜单")

            VStack(alignment: .leading, spacing: 1) {
                Text("翻译软件")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text(network.isConnected ? "设备端翻译 · 无需登录" : "离线模式")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            if store.isPro {
                HStack(spacing: 4) {
                    Image(systemName: "crown.fill").font(.system(size: 10))
                    Text("会员").font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(theme.brandGradient, in: Capsule())
            }
            Button {
                appState.open(.settings)
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 42, height: 42)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(theme.separator.opacity(0.3)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("设置")
        }
        .padding(.top, 6)
    }

    private var greetingBlock: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("\(greeting)，今天想翻译什么？")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(theme.contentLabel)
            Text("输入、拍照或说出你想翻译的内容，译文会立刻出现。")
                .font(.system(size: 13))
                .foregroundStyle(theme.contentSecondary)
        }
    }

    @ViewBuilder
    private var translationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            LanguagesHeaderBar(source: settings.sourceLanguage,
                               target: settings.targetLanguage,
                               onSourceTap: { showSourcePicker = true },
                               onTargetTap: { showTargetPicker = true },
                               onSwap: {
                                   withAnimation { settings.swapLanguages() }
                                   Haptics.selection()
                               },
                               compact: true)

            ZStack(alignment: .topLeading) {
                if text.trimmed.isEmpty {
                    Text("输入或粘贴要翻译的文字…")
                        .font(.system(size: 17))
                        .foregroundStyle(theme.contentTertiary)
                        .padding(.top, 8)
                        .padding(.leading, 4)
                        .allowsHitTesting(false)
                }
                TextField("", text: $text, axis: .vertical)
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(theme.contentLabel)
                    .lineLimit(2...5)
                    .textInputAutocapitalization(.sentences)
                    .accessibilityIdentifier("home.input")
                    .onChange(of: text) { _ in
                        if failure != nil { failure = nil }
                    }
            }
            .frame(minHeight: 72, alignment: .topLeading)

            HStack(spacing: 8) {
                Button {
                    if let value = UIPasteboard.general.string, !value.isBlank {
                        text = value
                        Haptics.light()
                    } else {
                        toast = "剪贴板里没有可粘贴的文字"
                    }
                } label: {
                    actionChip(icon: "doc.on.clipboard", title: "粘贴")
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation { text = ""; output = nil; recordID = nil; failure = nil }
                } label: {
                    actionChip(icon: "xmark.circle", title: "清空")
                }
                .buttonStyle(.plain)
                .opacity(text.isEmpty ? 0.5 : 1)

                Button {
                    appState.open(.translateSpeaking)
                } label: {
                    actionChip(icon: "mic.fill", title: "语音")
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    showModelPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: TranslationAIModel.model(for: settings.translationModelID).systemImage)
                            .font(.system(size: 10, weight: .semibold))
                        Text(TranslationAIModel.model(for: settings.translationModelID).name)
                            .font(.system(size: 11, weight: .medium))
                        Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                    }
                    .foregroundStyle(theme.brand)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(theme.brand.opacity(0.09), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            AirPrimaryButton(title: "翻译",
                             systemImage: "arrow.right",
                             isLoading: isTranslating,
                             enabled: !text.trimmed.isEmpty) {
                translate()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(theme.cardBackground)
                .shadow(color: .black.opacity(theme.isDark ? 0.24 : 0.06), radius: 22, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(theme.isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.9), lineWidth: 1)
        )

        if !text.trimmed.isEmpty || output != nil {
            suggestionBar
        }
        if let output {
            resultCard(output)
        } else if let failure {
            failureCard(failure)
        } else if isTranslating {
            AirCard {
                TranslationSkeleton()
            }
        }
    }

    @ViewBuilder
    private var suggestionBar: some View {
        if output == nil, settings.showSuggestions {
            VStack(alignment: .leading, spacing: 7) {
                Text("试试这些表达")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.contentSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions) { suggestion in
                            Button {
                                text = suggestion.text
                                translate()
                            } label: {
                                HStack(spacing: 5) {
                                    Text(suggestion.text)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(theme.contentLabel)
                                    Text("· \(suggestion.translation)")
                                        .font(.system(size: 10))
                                        .foregroundStyle(theme.contentTertiary)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(theme.isDark ? Color.white.opacity(0.07) : Color.white.opacity(0.72), in: Capsule())
                                .overlay(Capsule().strokeBorder(theme.separator.opacity(0.3)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 2)
                }
            }
            .padding(.top, 2)
        }
    }

    private func resultCard(_ output: TranslationOutput) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 5) {
                    Text(output.targetLanguage.flag)
                    Text(output.targetLanguage.displayName)
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(theme.contentSecondary)
                Spacer()
                Text(output.engineName)
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentTertiary)
            }
            Text(output.targetText)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(theme.contentLabel)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if let transliteration = output.transliteration, !transliteration.isBlank {
                Text(transliteration)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.contentSecondary)
            }
            if let alternative = output.alternative, !alternative.isBlank {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "sparkles").font(.system(size: 11)).foregroundStyle(theme.brand)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("另一种说法").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.brand)
                        Text(alternative).font(.system(size: 13)).foregroundStyle(theme.contentSecondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Divider().opacity(0.4)
            HStack(spacing: 18) {
                resultAction(icon: "doc.on.doc", title: "复制") {
                    UIPasteboard.general.string = output.targetText
                    toast = "已复制译文"
                    Haptics.light()
                }
                resultAction(icon: "play.fill", title: "朗读") {
                    speak(output)
                }
                resultAction(icon: isFavorite ? "star.fill" : "star", title: isFavorite ? "已收藏" : "收藏") {
                    toggleFavorite()
                }
                resultAction(icon: "square.and.arrow.up", title: "分享") {
                    share(output)
                }
                resultAction(icon: "arrow.up.left.and.arrow.down.right", title: "展开") {
                    openFull(output)
                }
                Spacer()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(theme.cardBackground)
                .shadow(color: .black.opacity(theme.isDark ? 0.22 : 0.05), radius: 18, y: 8)
        )
        .overlay(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(theme.brand.opacity(0.16), lineWidth: 1)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func failureCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(theme.danger)
            VStack(alignment: .leading, spacing: 4) {
                Text("翻译没有完成").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Text(message).font(.system(size: 12)).foregroundStyle(theme.contentSecondary)
                Button("重试") { translate() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.brand)
            }
            Spacer()
        }
        .padding(14)
        .background(theme.danger.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var isFavorite: Bool {
        guard let recordID else { return false }
        return history.record(id: recordID)?.isFavorite ?? false
    }

    private func actionChip(icon: String, title: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold))
            Text(title).font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(theme.contentSecondary)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(theme.inputFill, in: Capsule())
    }

    private func resultAction(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                Text(title).font(.system(size: 9, weight: .medium))
            }
            .foregroundStyle(theme.contentSecondary)
            .frame(minWidth: 38)
        }
        .buttonStyle(.plain)
    }

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("快捷入口").font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Spacer()
                Button("全部功能") {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                        appState.isSideMenuOpen = true
                    }
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.brand)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                quickAction(icon: "camera.fill", title: "相机翻译", subtitle: "拍照或相册", colors: ["007AFF", "5AC8FA"], route: .camera)
                quickAction(icon: "arkit", title: "AR 实时翻译", subtitle: "对准画面看译文", colors: ["5856D6", "AF52DE"], route: .ar)
                quickAction(icon: "mic.fill", title: "语音翻译", subtitle: "说出来就翻", colors: ["FF3B30", "FF9500"], route: .translateSpeaking)
                quickAction(icon: "bubble.left.and.bubble.right.fill", title: "对话翻译", subtitle: "双向面对面交流", colors: ["34C759", "30D158"], route: .conversation)
                quickAction(icon: "sparkles", title: "AI 对话", subtitle: "提问、润色、练习", colors: ["AF52DE", "FF2D55"], route: .chat)
                quickAction(icon: "clock.arrow.circlepath", title: "历史记录", subtitle: "搜索与收藏", colors: ["636366", "8E8E93"], route: .history)
            }
        }
    }

    private func quickAction(icon: String, title: String, subtitle: String, colors: [String], route: AppRoute) -> some View {
        Button {
            appState.open(route)
            Haptics.light()
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: colors.map { Color(hex: $0) },
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 40, height: 40)
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.contentLabel)
                    Text(subtitle).font(.system(size: 10)).foregroundStyle(theme.contentSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(theme.contentTertiary)
            }
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(theme.cardBackground.opacity(theme.isDark ? 0.8 : 0.86))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(theme.isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.03), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var offlineCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.warning)
                .frame(width: 38, height: 38)
                .background(theme.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("离线翻译已就绪").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Text("没有网络也能翻译常用语言对。").font(.system(size: 11)).foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            Text("离线")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(theme.warning)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(theme.warning.opacity(0.12), in: Capsule())
        }
        .padding(13)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var proCard: some View {
        Button {
            appState.showPaywall(PaywallContext(source: .membership))
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Color.white.opacity(0.18)).frame(width: 44, height: 44)
                    Image(systemName: "crown.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("解锁全部高级能力")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("AI 译文、写作工具、无限对话与离线语言包")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.82))
                }
                Spacer()
                Text("查看")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.2), in: Capsule())
            }
            .padding(14)
            .background(
                LinearGradient(colors: [theme.color(.airAction), theme.color(.airActionPurple)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: theme.brand.opacity(0.25), radius: 16, y: 8)
        }
        .buttonStyle(.plain)
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("最近翻译").font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Spacer()
                Button("全部") { appState.open(.history) }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.brand)
            }
            ForEach(history.recent(limit: 3)) { record in
                Button {
                    appState.open(.readingMode(record.id))
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(record.languagePairTitle)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(theme.contentTertiary)
                            Text(record.sourceSnippet)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(theme.contentLabel)
                                .lineLimit(1)
                            Text(record.targetSnippet)
                                .font(.system(size: 13))
                                .foregroundStyle(theme.contentSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if record.isFavorite {
                            Image(systemName: "star.fill").font(.system(size: 12)).foregroundStyle(theme.warning)
                        }
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(theme.contentTertiary)
                    }
                    .padding(13)
                    .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.shield.fill").font(.system(size: 10))
            Text("翻译在设备端完成，无需登录")
                .font(.system(size: 11))
        }
        .foregroundStyle(theme.contentTertiary)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    // MARK: Actions

    private func translate() {
        let input = text.trimmed
        guard !input.isEmpty else {
            toast = "请先输入需要翻译的文字"
            return
        }
        if !settings.sourceLanguage.isAuto, settings.sourceLanguage.code == settings.targetLanguage.code {
            failure = TranslationFailure.sourceEqualsTarget.localizedDescription
            Haptics.error()
            return
        }
        hideKeyboard()
        translationTask?.cancel()
        output = nil
        recordID = nil
        failure = nil
        isTranslating = true
        AnalyticsService.shared.log("Text_Translate_Start", ["from": settings.sourceLanguage.code, "to": settings.targetLanguage.code])

        let source = settings.sourceLanguage
        let target = settings.targetLanguage
        let model = TranslationAIModel.model(for: settings.translationModelID)
        let originalText = input

        translationTask = Task {
            do {
                let result = try await TranslationEngine.shared.translate(text: originalText,
                                                                          source: source,
                                                                          target: target,
                                                                          model: model)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    let record = history.add(sourceText: result.sourceText,
                                             targetText: result.targetText,
                                             sourceLanguageCode: result.sourceLanguage.code,
                                             targetLanguageCode: result.targetLanguage.code,
                                             targetTransliteration: result.transliteration,
                                             source: "text",
                                             category: model.id)
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        output = result
                        recordID = record.id
                        isTranslating = false
                    }
                    Haptics.success()
                    AnalyticsService.shared.log("Text_Translate_Success", ["model": model.id])
                }
            } catch is CancellationError {
                await MainActor.run { isTranslating = false }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    isTranslating = false
                    failure = (error as? LocalizedError)?.errorDescription ?? "翻译失败，请重试。"
                    Haptics.error()
                }
            }
        }
    }

    private func speak(_ output: TranslationOutput) {
        if speechSynthesizer.isSpeaking {
            speechSynthesizer.stop()
        } else {
            speechSynthesizer.speak(text: output.targetText, language: output.targetLanguage)
        }
    }

    private func share(_ output: TranslationOutput) {
        shareItems = ["\(output.sourceText)\n\n\(output.targetText)\n\n\(output.sourceLanguage.displayName) → \(output.targetLanguage.displayName)\n\n由翻译软件生成"]
        showShare = true
    }

    private func toggleFavorite() {
        guard let recordID, let record = history.record(id: recordID) else { return }
        history.toggleFavorite(record)
        toast = record.isFavorite ? "已取消收藏" : "已加入收藏"
        Haptics.light()
    }

    private func openFull(_ output: TranslationOutput) {
        if let recordID {
            appState.open(.expandedTranslation(recordID))
        } else {
            appState.translationPrefill = output.sourceText
            appState.open(.translate)
        }
    }

}
