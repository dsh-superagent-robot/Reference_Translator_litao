import SwiftUI
import UIKit

struct TextTranslationView: View {
    var speakingMode: Bool = false

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var quota: QuotaManager
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var network: NetworkMonitor
    @EnvironmentObject private var speech: SpeechRecognizer
    @EnvironmentObject private var synthesizer: SpeechSynthesizer

    @State private var text = ""
    @State private var output: TranslationOutput?
    @State private var recordID: String?
    @State private var failure: String?
    @State private var status: TranslationStatus = .empty
    @State private var isTranslating = false
    @State private var translationTask: Task<Void, Never>?

    @State private var showSourcePicker = false
    @State private var showTargetPicker = false
    @State private var showModelPicker = false
    @State private var showWritingTool = false
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var showToolbar = true
    @State private var showAlternative = false
    @State private var feedback: Int?
    @State private var toast: String?

    @State private var contextSections: [ContextInfoSection] = []
    @State private var loadingCategories: Set<ContextualInfoCategory> = []
    @State private var contextErrors: [ContextualInfoCategory: String] = [:]
    @State private var contextConsumed = false
    @State private var contextLocked = false
    @State private var didAutoLoadContext = false

    @FocusState private var inputFocused: Bool

    private var activeTargetText: String {
        if showAlternative, let alternative = output?.alternative, !alternative.isBlank {
            return alternative
        }
        return output?.targetText ?? ""
    }

    private var activeRecord: TranslationRecord? {
        guard let recordID else { return nil }
        return history.record(id: recordID)
    }

    private var contextMeaning: String? {
        guard let section = contextSections.first(where: { $0.category == .meaning }),
              let row = section.rows.first, row.columns.count > 1 else { return nil }
        return row.columns[1]
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                topHeader
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        languageHeader
                        inputCard
                        if let output {
                            resultCard(output)
                        } else if let failure {
                            failureCard(failure)
                        } else if isTranslating {
                            AirCard { TranslationSkeleton() }
                        }
                        if !network.isConnected { offlineCard }
                        suggestionsView
                        recentView
                        Color.clear.frame(height: 12)
                    }
                    .padding(.horizontal, AirSpacing.page)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .airToast($toast)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: output?.targetText)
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
        .sheet(isPresented: $showWritingTool) {
            WritingToolView(inputText: text,
                            language: settings.sourceLanguage.isAuto ? .auto : settings.sourceLanguage) { rewritten in
                text = rewritten
                status = .writing
                output = nil
                recordID = nil
                translate()
            }
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .onChange(of: speech.partialTranscript) { value in
            if speech.isRecording, !value.isBlank {
                text = value
            }
        }
        .onAppear {
            if let prefill = appState.translationPrefill {
                text = prefill
                appState.translationPrefill = nil
                inputFocused = false
                translate()
            }
            if speakingMode && text.isBlank {
                startSpeaking()
            }
        }
        .onDisappear {
            translationTask?.cancel()
            speech.stop()
            synthesizer.stop()
        }
    }

    // MARK: 顶部

    private var topHeader: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(theme.separator.opacity(0.3)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("返回")

            VStack(alignment: .leading, spacing: 1) {
                Text(speakingMode ? "语音翻译" : "文本翻译")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text(statusText)
                    .font(.system(size: 11))
                    .foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            Button {
                showModelPicker = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: TranslationAIModel.model(for: settings.translationModelID).systemImage)
                        .font(.system(size: 11, weight: .semibold))
                    Text(TranslationAIModel.model(for: settings.translationModelID).name)
                        .font(.system(size: 11, weight: .semibold))
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(theme.brand)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(theme.brand.opacity(0.09), in: Capsule())
            }
            .buttonStyle(.plain)

            Button {
                appState.open(.history)
            } label: {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("历史记录")
        }
        .padding(.horizontal, AirSpacing.page)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    private var statusText: String {
        if speakingMode && speech.isRecording { return "正在聆听，点击麦克风结束" }
        switch status {
        case .translating: return "正在翻译…"
        case .translated, .regeneratedTranslation: return "翻译完成"
        case .failed: return "翻译失败"
        case .sourceAndTargetLanguagesAreEqual: return "源语言与目标语言相同"
        default:
            return isTranslating ? "正在翻译…" : "输入文字，或使用语音"
        }
    }

    // MARK: 语言栏

    private var languageHeader: some View {
        AirGlassCard(padding: 10) {
            LanguagesHeaderBar(source: settings.sourceLanguage,
                               target: settings.targetLanguage,
                               onSourceTap: { showSourcePicker = true },
                               onTargetTap: { showTargetPicker = true },
                               onSwap: {
                                   settings.swapLanguages()
                                   Haptics.selection()
                               })
        }
    }

    // MARK: 输入

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(settings.sourceLanguage.displayName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.contentSecondary)
                if settings.sourceLanguage.isAuto {
                    Text("自动识别")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(theme.brand)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(theme.brand.opacity(0.10), in: Capsule())
                }
                Spacer()
                if speech.isRecording {
                    HStack(spacing: 3) {
                        ForEach(Array(speech.amplitudes.suffix(8).enumerated()), id: \.offset) { _, value in
                            Capsule()
                                .fill(theme.brand)
                                .frame(width: 2.5, height: max(3, value * 16))
                        }
                    }
                    Text("聆听中").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.brand)
                } else {
                    Text("\(text.count)/\(RemoteConfig.shared.maxTextLength)")
                        .font(.system(size: 10))
                        .foregroundStyle(theme.contentTertiary)
                }
            }

            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(speakingMode ? "点击下方麦克风开始说话…" : "输入或粘贴要翻译的文字…")
                        .font(.system(size: 17))
                        .foregroundStyle(theme.contentTertiary)
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                }
                TextField("", text: $text, axis: .vertical)
                    .font(.system(size: 18))
                    .foregroundStyle(theme.contentLabel)
                    .lineLimit(4...10)
                    .focused($inputFocused)
                    .accessibilityIdentifier("text.input")
                    .onChange(of: text) { newValue in
                        if newValue.count > RemoteConfig.shared.maxTextLength {
                            text = String(newValue.prefix(RemoteConfig.shared.maxTextLength))
                        }
                        if status != .translating { status = newValue.isEmpty ? .empty : .writing }
                        if failure != nil { failure = nil }
                    }
            }
            .frame(minHeight: 100, alignment: .topLeading)

            HStack(spacing: 8) {
                iconAction("wand.and.stars", label: "AI 改写") {
                    guard quota.isAvailable(.writing) || store.isPro else {
                        appState.showPaywall(PaywallContext(source: .quota, featureTitle: "写作工具"))
                        return
                    }
                    showWritingTool = true
                }
                iconAction("doc.on.clipboard", label: "粘贴") { paste() }
                iconAction(speech.isRecording ? "stop.fill" : "mic.fill", label: speech.isRecording ? "停止" : "说话") {
                    toggleSpeaking()
                }
                Spacer()
                if !text.isEmpty {
                    Button {
                        withAnimation { text = ""; output = nil; recordID = nil; status = .empty; failure = nil }
                    } label: {
                        Text("清空").font(.system(size: 12, weight: .medium)).foregroundStyle(theme.contentSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(theme.cardBackground)
                .shadow(color: .black.opacity(theme.isDark ? 0.22 : 0.05), radius: 18, y: 8)
        )
    }

    private func iconAction(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                Text(label).font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(theme.contentSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(theme.inputFill, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: 结果卡

    private func resultCard(_ output: TranslationOutput) -> some View {
        VStack(alignment: .leading, spacing: 12) {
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
                Button {
                    speak(output)
                } label: {
                    if synthesizer.isSpeaking {
                        Image(systemName: "stop.circle.fill").font(.system(size: 20)).foregroundStyle(theme.brand)
                    } else {
                        Image(systemName: "play.circle.fill").font(.system(size: 20)).foregroundStyle(theme.brand)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(synthesizer.isSpeaking ? "停止朗读" : "朗读译文")
            }

            Text(activeTargetText)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(theme.contentLabel)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)

            if showAlternative {
                Text("AI 变体")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(theme.brand)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(theme.brand.opacity(0.10), in: Capsule())
            }

            if let transliteration = output.transliteration, !transliteration.isBlank {
                Text(transliteration)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.contentSecondary)
            }

            if let meaning = contextMeaning {
                HStack(alignment: .top, spacing: 6) {
                    Text("含义").font(.system(size: 10, weight: .bold)).foregroundStyle(theme.brand)
                    Text(meaning).font(.system(size: 12)).foregroundStyle(theme.contentSecondary)
                }
            }

            if settings.isAiContextualizationEnabled {
                contextBlock
            }

            HStack(spacing: 10) {
                if RemoteConfig.shared.displayAITranslation, let alternative = output.alternative, !alternative.isBlank {
                    Button {
                        toggleAlternative()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles").font(.system(size: 11))
                            Text(showAlternative ? "显示原译文" : "查看 AI 变体")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(theme.brand)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(theme.brand.opacity(0.09), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        regenerate()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.counterclockwise").font(.system(size: 10))
                            Text("重新生成").font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(theme.contentSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(theme.inputFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                feedbackButton(icon: "hand.thumbsup", filled: feedback == 1) { setFeedback(1) }
                feedbackButton(icon: "hand.thumbsdown", filled: feedback == -1) { setFeedback(-1) }
            }

            Text(AIService.cardDisclaimer)
                .font(.system(size: 9))
                .foregroundStyle(theme.contentTertiary)

            if showToolbar {
                Divider().opacity(0.35)
                HStack(spacing: 0) {
                    resultTool(icon: "doc.on.doc", title: "复制") { copyActive() }
                    resultTool(icon: "arrow.up.left.and.arrow.down.right", title: "展开") { expand() }
                    resultTool(icon: "square.and.arrow.up", title: "分享") { share(output) }
                    if activeRecord?.isFavorite == true {
                        resultTool(icon: "star.slash", title: "取消收藏") { toggleFavorite() }
                    } else {
                        resultTool(icon: "star", title: "收藏") { toggleFavorite() }
                    }
                    resultTool(icon: "xmark", title: "取消") {
                        withAnimation { showToolbar = false }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(theme.cardBackground)
                .shadow(color: .black.opacity(theme.isDark ? 0.22 : 0.05), radius: 20, y: 9)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(theme.brand.opacity(0.14), lineWidth: 1)
        )
        .onAppear { loadContextIfNeeded() }
    }

    @ViewBuilder
    private var contextBlock: some View {
        if contextLocked {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(theme.contentTertiary)
                Text("今日语境信息额度已用完").font(.system(size: 11)).foregroundStyle(theme.contentSecondary)
                Spacer()
                Button("解锁") {
                    appState.showPaywall(PaywallContext(source: .quota, featureTitle: "语境信息"))
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.brand)
            }
            .padding(10)
            .background(theme.inputFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else if !contextSections.isEmpty || !loadingCategories.isEmpty || !contextErrors.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("语境信息").font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.contentSecondary)
                    Spacer()
                    if !loadingCategories.isEmpty {
                        ProgressView().scaleEffect(0.6)
                    }
                }
                ForEach(RemoteConfig.shared.contextualInfoCategories) { category in
                    contextCategoryView(category)
                }
                let remaining = RemoteConfig.shared.contextualInfoCategories.count < ContextualInfoCategory.allCases.count
                if remaining {
                    Button {
                        loadExtraCategories()
                    } label: {
                        Text("查看更多语境信息")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.brand)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(11)
            .background(theme.inputFill.opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    @ViewBuilder
    private func contextCategoryView(_ category: ContextualInfoCategory) -> some View {
        if let section = contextSections.first(where: { $0.category == category }) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: category.systemImage).font(.system(size: 10)).foregroundStyle(theme.brand)
                    Text(category.title).font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.contentLabel)
                }
                ForEach(section.rows) { row in
                    HStack(spacing: 6) {
                        ForEach(Array(row.columns.enumerated()), id: \.offset) { index, column in
                            Text(column)
                                .font(.system(size: index == 0 ? 10 : 11, weight: index == 0 ? .medium : .regular))
                                .foregroundStyle(index == 0 ? theme.contentSecondary : theme.contentLabel)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Image(systemName: "chevron.right").font(.system(size: 7, weight: .bold)).foregroundStyle(theme.contentTertiary)
                    }
                    .padding(.vertical, 3)
                }
            }
            .padding(.top, 2)
        } else if loadingCategories.contains(category) {
            HStack(spacing: 6) {
                ProgressView().scaleEffect(0.55)
                Text(category.title).font(.system(size: 10)).foregroundStyle(theme.contentSecondary)
            }
        } else if let error = contextErrors[category] {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 9)).foregroundStyle(theme.warning)
                Text(error).font(.system(size: 9)).foregroundStyle(theme.contentSecondary).lineLimit(1)
                Spacer()
                Button("重试") { loadCategory(category) }
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(theme.brand)
            }
        }
    }

    private func feedbackButton(icon: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: filled ? "\(icon).fill" : icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(filled ? theme.brand : theme.contentTertiary)
                .frame(width: 30, height: 30)
        }
        .buttonStyle(.plain)
    }

    private func resultTool(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                Text(title).font(.system(size: 9))
            }
            .foregroundStyle(theme.contentSecondary)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func failureCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(theme.danger)
            VStack(alignment: .leading, spacing: 4) {
                Text("翻译没有完成").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Text(message).font(.system(size: 12)).foregroundStyle(theme.contentSecondary)
                HStack(spacing: 12) {
                    Button("重试") { translate() }
                    Button("手动选择源语言") { showSourcePicker = true }
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.brand)
            }
            Spacer()
        }
        .padding(14)
        .background(theme.danger.opacity(0.07), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: 建议与最近

    @ViewBuilder
    private var suggestionsView: some View {
        if output == nil, text.isBlank, settings.showSuggestions {
            VStack(alignment: .leading, spacing: 8) {
                Text("试试这些表达")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.contentSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(AIService.shared.suggestions(targetLanguage: settings.targetLanguage,
                                                              count: RemoteConfig.shared.suggestionsCount)) { suggestion in
                            Button {
                                text = suggestion.text
                                translate()
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(suggestion.text).font(.system(size: 12, weight: .medium)).foregroundStyle(theme.contentLabel)
                                    Text(suggestion.translation).font(.system(size: 9)).foregroundStyle(theme.contentTertiary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.separator.opacity(0.3)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var recentView: some View {
        if history.records.count > 0 {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("最近记录").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.contentSecondary)
                    Spacer()
                    Button("全部") { appState.open(.history) }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.brand)
                }
                ForEach(history.recent(limit: 3)) { record in
                    Button {
                        appState.open(.readingMode(record.id))
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(record.languagePairTitle).font(.system(size: 9)).foregroundStyle(theme.contentTertiary)
                                Text(record.targetSnippet).font(.system(size: 12)).foregroundStyle(theme.contentLabel).lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundStyle(theme.contentTertiary)
                        }
                        .padding(10)
                        .background(theme.cardBackground.opacity(0.75), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var offlineCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 17))
                .foregroundStyle(theme.warning)
            VStack(alignment: .leading, spacing: 2) {
                Text("离线翻译").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.contentLabel)
                Text("正在使用端上引擎，下载语言包后可持续离线使用。").font(.system(size: 10)).foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { settings.onDeviceTranslation },
                                     set: { settings.onDeviceTranslation = $0 }))
                .labelsHidden()
                .tint(theme.brand)
        }
        .padding(12)
        .background(theme.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: 底部操作栏

    private var bottomBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 14) {
                bottomIcon("camera.fill", label: "相机") {
                    appState.open(.camera)
                }
                bottomIcon("xmark", label: "关闭") { dismiss() }
                bottomIcon("doc.on.clipboard", label: "粘贴") { paste() }
                bottomIcon(showToolbar ? "ellipsis.circle.fill" : "ellipsis.circle", label: "更多") {
                    withAnimation { showToolbar.toggle() }
                }
                bottomIcon(synthesizer.isSpeaking ? "stop.fill" : "play.fill", label: "播放") {
                    if let output { speak(output) }
                }
                Spacer(minLength: 0)
                Button {
                    translate()
                } label: {
                    HStack(spacing: 6) {
                        if isTranslating { ProgressView().tint(.white).scaleEffect(0.8) }
                        Text(isTranslating ? "翻译中" : "翻译")
                            .font(.system(size: 15, weight: .semibold))
                        Image(systemName: "arrow.right").font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .frame(height: 44)
                    .background(theme.brandGradient, in: Capsule())
                    .shadow(color: theme.brand.opacity(0.28), radius: 10, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(isTranslating || text.trimmed.isEmpty)
                .opacity(text.trimmed.isEmpty ? 0.55 : 1)
            }
            .padding(.horizontal, 18)
            .padding(.top, 9)
            .padding(.bottom, 7)
        }
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle().fill(theme.separator.opacity(0.35)).frame(height: 0.5)
        }
    }

    private func bottomIcon(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold))
                Text(label).font(.system(size: 8, weight: .medium))
            }
            .foregroundStyle(theme.contentLabel)
            .frame(width: 40, height: 38)
        }
        .buttonStyle(.plain)
    }

    // MARK: 动作

    private func paste() {
        if let value = UIPasteboard.general.string, !value.isBlank {
            text = value
            status = .writing
            Haptics.light()
        } else {
            toast = "剪贴板里没有可粘贴的文字"
        }
    }

    private func translate() {
        let input = text.trimmed
        guard !input.isEmpty else { toast = "请先输入需要翻译的文字"; return }
        if !settings.sourceLanguage.isAuto, settings.sourceLanguage.code == settings.targetLanguage.code {
            status = .sourceAndTargetLanguagesAreEqual
            failure = TranslationFailure.sourceEqualsTarget.localizedDescription
            return
        }
        translationTask?.cancel()
        output = nil
        recordID = nil
        failure = nil
        showAlternative = false
        feedback = nil
        contextSections = []
        contextErrors = [:]
        contextConsumed = false
        contextLocked = false
        didAutoLoadContext = false
        status = .translating
        isTranslating = true
        inputFocused = false
        AnalyticsService.shared.log("Text_Translate_Start", ["mode": speakingMode ? "speech" : "text"])

        let source = settings.sourceLanguage
        let target = settings.targetLanguage
        let model = TranslationAIModel.model(for: settings.translationModelID)
        translationTask = Task {
            do {
                let result = try await TranslationEngine.shared.translate(text: input, source: source, target: target, model: model)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    let record = history.add(sourceText: result.sourceText,
                                             targetText: result.targetText,
                                             sourceLanguageCode: result.sourceLanguage.code,
                                             targetLanguageCode: result.targetLanguage.code,
                                             targetTransliteration: result.transliteration,
                                             source: speakingMode ? "voice" : "text",
                                             category: model.id)
                    recordID = record.id
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                        output = result
                        status = .translated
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
                    status = .failed
                    failure = (error as? LocalizedError)?.errorDescription ?? "翻译失败，请重试。"
                    Haptics.error()
                }
            }
        }
    }

    private func loadContextIfNeeded() {
        guard settings.isAiContextualizationEnabled else { return }
        guard !didAutoLoadContext, let output else { return }
        didAutoLoadContext = true
        if !store.isPro {
            guard quota.isAvailable(.contextualInfo) else {
                contextLocked = true
                return
            }
            if !contextConsumed {
                quota.consume(.contextualInfo)
                contextConsumed = true
            }
        }
        for category in RemoteConfig.shared.contextualInfoCategories {
            loadCategory(category)
        }
    }

    private func loadExtraCategories() {
        guard !contextLocked else {
            appState.showPaywall(PaywallContext(source: .quota, featureTitle: "语境信息"))
            return
        }
        for category in ContextualInfoCategory.allCases where !RemoteConfig.shared.contextualInfoCategories.contains(category) {
            loadCategory(category)
        }
    }

    private func loadCategory(_ category: ContextualInfoCategory) {
        guard let output else { return }
        if contextSections.contains(where: { $0.category == category }) { return }
        if loadingCategories.contains(category) { return }
        loadingCategories.insert(category)
        contextErrors.removeValue(forKey: category)
        let sourceText = output.sourceText
        let targetText = activeTargetText
        let sourceLanguage = output.sourceLanguage
        let targetLanguage = output.targetLanguage
        Task {
            do {
                let section = try await AIService.shared.contextualSection(category: category,
                                                                           sourceText: sourceText,
                                                                           targetText: targetText,
                                                                           sourceLanguage: sourceLanguage,
                                                                           targetLanguage: targetLanguage,
                                                                           isPro: store.isPro)
                await MainActor.run {
                    loadingCategories.remove(category)
                    if !contextSections.contains(where: { $0.category == category }) {
                        contextSections.append(section)
                    }
                }
            } catch {
                await MainActor.run {
                    loadingCategories.remove(category)
                    contextErrors[category] = "加载失败"
                }
            }
        }
    }

    private func toggleAlternative() {
        if !store.isPro, !quota.consume(.aiTranslation) {
            appState.showPaywall(PaywallContext(source: .quota, featureTitle: "AI 译文变体"))
            return
        }
        withAnimation { showAlternative.toggle() }
        Haptics.selection()
    }

    private func regenerate() {
        if !store.isPro, !quota.consume(.aiTranslation) {
            appState.showPaywall(PaywallContext(source: .quota, featureTitle: "AI 译文变体"))
            return
        }
        guard let current = output else { return }
        let next = AIService.alternative(targetText: current.targetText, targetCode: current.targetLanguage.code)
        if next == activeTargetText {
            toast = "暂时没有更多变体"
            return
        }
        showAlternative = true
        let newOutput = TranslationOutput(sourceText: current.sourceText,
                                          targetText: next,
                                          sourceLanguage: current.sourceLanguage,
                                          targetLanguage: current.targetLanguage,
                                          transliteration: current.targetLanguage.isLatinScript ? nil : Transliterator.latin(from: next, languageCode: current.targetLanguage.code),
                                          alternative: current.targetText,
                                          engineName: current.engineName,
                                          isAIGenerated: true)
        withAnimation {
            status = .regeneratedTranslation
            self.output = newOutput
        }
        toast = "已生成新的译文变体"
    }

    private func setFeedback(_ value: Int) {
        feedback = feedback == value ? nil : value
        Haptics.light()
    }

    private func speak(_ output: TranslationOutput) {
        if synthesizer.isSpeaking {
            synthesizer.stop()
        } else {
            synthesizer.speak(text: activeTargetText, language: output.targetLanguage)
            if let error = synthesizer.errorMessage { toast = error }
        }
    }

    private func copyActive() {
        UIPasteboard.general.string = activeTargetText
        toast = "已复制译文"
        Haptics.light()
    }

    private func share(_ output: TranslationOutput) {
        shareItems = ["\(output.sourceText)\n\n\(activeTargetText)\n\n\(output.sourceLanguage.displayName) → \(output.targetLanguage.displayName)\n\n由翻译软件生成"]
        showShare = true
    }

    private func toggleFavorite() {
        guard let record = activeRecord else { return }
        history.toggleFavorite(record)
        toast = record.isFavorite ? "已取消收藏" : "已加入收藏"
        Haptics.light()
    }

    private func expand() {
        guard let recordID else { return }
        appState.open(.expandedTranslation(recordID))
    }

    private func startSpeaking() {
        Task {
            if speech.isRecording {
                speech.stop()
                return
            }
            do {
                try await speech.start(language: settings.sourceLanguage.isAuto ? (AirLanguage.language(for: "en") ?? settings.targetLanguage) : settings.sourceLanguage)
            } catch {
                toast = (error as? LocalizedError)?.errorDescription ?? "无法开始语音识别"
            }
        }
    }

    private func toggleSpeaking() {
        if speech.isRecording {
            let finalText = speech.transcript.trimmed
            speech.stop()
            if !finalText.isEmpty {
                text = finalText
                translate()
            }
        } else {
            startSpeaking()
        }
    }
}
