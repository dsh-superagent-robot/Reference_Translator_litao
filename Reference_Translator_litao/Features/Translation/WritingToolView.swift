import SwiftUI
import UIKit

struct WritingToolView: View {
    let inputText: String
    let language: AirLanguage
    var onApply: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var quota: QuotaManager
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var appState: AppState

    @State private var currentText: String
    @State private var tone: WritingTone = .keepOriginal
    @State private var length: WritingLength = .keepOriginal
    @State private var tool: WritingTool = .rewrite
    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var toast: String?
    @State private var undoStack: [String] = []
    @State private var redoStack: [String] = []
    @State private var generatedOnce = false

    init(inputText: String, language: AirLanguage, onApply: @escaping (String) -> Void) {
        self.inputText = inputText
        self.language = language
        self.onApply = onApply
        _currentText = State(initialValue: inputText)
    }

    private var wordCount: Int {
        currentText.containsCJK ? currentText.count : currentText.wordCount
    }

    var body: some View {
        ZStack {
            AirBackgroundView()
            VStack(spacing: 0) {
                header
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        originalCard
                        toneSection
                        lengthSection
                        toolSection
                        if let result = resultText {
                            resultCard(result)
                        }
                        if let errorMessage {
                            errorCard(errorMessage)
                        }
                        actionRow
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 34)
                }
            }
        }
        .airToast($toast)
        .onAppear {
            AnalyticsService.shared.log("Writing_Tool_Open")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("AI 写作工具")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                Text("调整语气、长度或直接改写")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.contentSecondary)
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.contentLabel)
                    .frame(width: 36, height: 36)
                    .background(theme.inputFill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private var originalCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("原文").font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.contentSecondary)
                Spacer()
                Text("\(wordCount) \(currentText.containsCJK ? "字" : "词")")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.contentTertiary)
            }
            TextEditor(text: $currentText)
                .font(.system(size: 16))
                .foregroundStyle(theme.contentLabel)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 110)
                .padding(8)
                .background(theme.inputFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var toneSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("语气").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.contentSecondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(WritingTone.allCases) { item in
                    Button {
                        tone = item
                        Haptics.selection()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: item.systemImage).font(.system(size: 10, weight: .semibold))
                            Text(item.title).font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(tone == item ? .white : theme.contentLabel)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(tone == item ? AnyShapeStyle(theme.brandGradient) : AnyShapeStyle(theme.inputFill), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var lengthSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("长度").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.contentSecondary)
            HStack(spacing: 8) {
                ForEach(WritingLength.allCases) { item in
                    Button {
                        length = item
                        Haptics.selection()
                    } label: {
                        Text(item.title)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(length == item ? .white : theme.contentLabel)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(length == item ? AnyShapeStyle(theme.brand) : AnyShapeStyle(theme.inputFill), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var toolSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("工具动作").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.contentSecondary)
            HStack(spacing: 8) {
                ForEach(WritingTool.allCases, id: \.rawValue) { item in
                    Button {
                        tool = item
                        Haptics.selection()
                    } label: {
                        Text(item.title)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(tool == item ? theme.brand : theme.contentSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(theme.brand.opacity(tool == item ? 0.12 : 0.04), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func resultCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("生成结果").font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.contentSecondary)
                Spacer()
                Text("AI 生成，请核对")
                    .font(.system(size: 9))
                    .foregroundStyle(theme.contentTertiary)
            }
            Text(text)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(theme.contentLabel)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            HStack(spacing: 12) {
                Button("复制") {
                    UIPasteboard.general.string = text
                    toast = "已复制"
                }
                Button("撤销") { undo() }
                    .disabled(undoStack.isEmpty)
                Button("重做") { redo() }
                    .disabled(redoStack.isEmpty)
                Button("重试") { generate() }
                Spacer()
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(theme.brand)
        }
        .padding(14)
        .background(theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(theme.brand.opacity(0.18), lineWidth: 1))
    }

    private func errorCard(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 12))
            .foregroundStyle(theme.danger)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.danger.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var actionRow: some View {
        VStack(spacing: 10) {
            AirPrimaryButton(title: generatedOnce ? "重新生成" : "生成改写",
                             systemImage: "wand.and.stars",
                             isLoading: isGenerating,
                             enabled: wordCount >= 2) {
                generate()
            }
            if resultText != nil {
                AirSecondaryButton(title: "应用到输入框", systemImage: "arrow.down.to.line") {
                    if let resultText { onApply(resultText) }
                    dismiss()
                }
            }
            Text("生成内容可能不准确，请在使用前核对。")
                .font(.system(size: 9))
                .foregroundStyle(theme.contentTertiary)
        }
    }

    private var resultText: String? {
        guard generatedOnce else { return nil }
        return currentText == inputText ? resultCache : currentText
    }

    @State private var resultCache: String = ""

    private func generate() {
        guard wordCount >= 2 else {
            toast = "请至少输入两个词后再试"
            Haptics.error()
            return
        }
        if !store.isPro {
            guard quota.isAvailable(.writing) else {
                appState.showPaywall(PaywallContext(source: .quota, featureTitle: "写作工具"))
                return
            }
            quota.consume(.writing)
        }
        isGenerating = true
        errorMessage = nil
        let source = currentText
        let selectedTone = tone
        let selectedLength = length
        let selectedTool = tool
        Task {
            do {
                let result = try await AIService.shared.rewrite(text: source,
                                                                 tone: selectedTone,
                                                                 length: selectedLength,
                                                                 tool: selectedTool,
                                                                 language: language)
                await MainActor.run {
                    isGenerating = false
                    undoStack.append(currentText)
                    if undoStack.count > 20 { undoStack.removeFirst() }
                    redoStack.removeAll()
                    resultCache = result
                    generatedOnce = true
                    withAnimation { currentText = result }
                    Haptics.success()
                }
            } catch {
                await MainActor.run {
                    isGenerating = false
                    generatedOnce = false
                    errorMessage = (error as? LocalizedError)?.errorDescription ?? "生成失败，请重试。"
                    Haptics.error()
                }
            }
        }
    }

    private func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(currentText)
        currentText = previous
        Haptics.selection()
    }

    private func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(currentText)
        currentText = next
        Haptics.selection()
    }
}

// MARK: - 全屏译文

struct ExpandedTranslationView: View {
    let recordID: String

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var synthesizer: SpeechSynthesizer

    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var toast: String?

    private var record: TranslationRecord? { history.record(id: recordID) }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "0B1B2B"), Color(hex: "0D2034")],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if let record {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        HStack {
                            Text(record.languagePairTitle)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.6))
                            Spacer()
                            Button { dismiss() } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(Color(hex: "0B1B2B"))
                                    .frame(width: 38, height: 38)
                                    .background(Color.white, in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("关闭")
                        }

                        Text(record.sourceText)
                            .font(.system(size: 16))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineSpacing(5)

                        Text(record.targetText)
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineSpacing(6)
                            .textSelection(.enabled)

                        if let transliteration = record.targetTransliteration, !transliteration.isBlank {
                            Text(transliteration)
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.55))
                        }

                        if let meaning = record.contextualMeaning, !meaning.isBlank {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("含义").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.45))
                                Text(meaning).font(.system(size: 14)).foregroundStyle(.white.opacity(0.75))
                            }
                        }

                        HStack(spacing: 18) {
                            action(icon: "doc.on.doc", title: "复制") {
                                UIPasteboard.general.string = record.targetText
                                toast = "已复制"
                            }
                            action(icon: record.isFavorite ? "star.fill" : "star", title: record.isFavorite ? "已收藏" : "收藏") {
                                history.toggleFavorite(record)
                                Haptics.light()
                            }
                            action(icon: "play.fill", title: "朗读") {
                                if synthesizer.isSpeaking { synthesizer.stop() }
                                else { synthesizer.speak(text: record.targetText, language: record.targetLanguage ?? .auto) }
                            }
                            action(icon: "square.and.arrow.up", title: "分享") {
                                shareItems = ["\(record.sourceText)\n\n\(record.targetText)\n\n\(record.languagePairTitle)\n\n由翻译软件生成"]
                                showShare = true
                            }
                            action(icon: "doc.richtext", title: "导出 PDF") {
                                if let url = PDFExporter.export(single: record) {
                                    shareItems = [url]
                                    showShare = true
                                } else {
                                    toast = "导出失败，请重试"
                                }
                            }
                        }
                        .padding(.top, 10)

                        Text(AIService.generalDisclaimer)
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.4))
                            .padding(.top, 8)
                    }
                    .padding(24)
                    .padding(.top, 10)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 40))
                        .foregroundStyle(.white.opacity(0.6))
                    Text("记录不存在").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                    Button("返回") { dismiss() }.foregroundStyle(theme.brand)
                }
            }
        }
        .airToast($toast)
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .statusBarHidden(false)
    }

    private func action(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold))
                Text(title).font(.system(size: 9))
            }
            .foregroundStyle(.white.opacity(0.85))
        }
        .buttonStyle(.plain)
    }
}
