// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import UIKit
import PhotosUI

struct RTTranslateScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.colorScheme) private var rtColorScheme

    @State private var rtSourceText = ""
    @State private var rtTargetText = ""
    @State private var rtTransliteration: String?
    @State private var rtContextRows: [RTContextualEntry] = []
    @State private var rtContextLoading = false
    @State private var rtContextError: String?
    @State private var rtState: RTTranslateState = .rtEmpty
    @State private var rtErrorMessage: String?
    @State private var rtDetectedSource: String?
    @State private var rtCurrentRecord: RTRecord?
    @State private var rtShowLanguageSource = false
    @State private var rtShowLanguageTarget = false
    @State private var rtShowModel = false
    @State private var rtShowWriting = false
    @State private var rtShowExpanded = false
    @State private var rtFeedbackUp = false
    @State private var rtFeedbackDown = false
    @State private var rtSuggestions: [String] = ["你好，很高兴认识你", "请给我一杯咖啡", "这个多少钱？"]
    @State private var rtIsFavorite = false
    @State private var rtTask: Task<Void, Never>?
    @State private var rtShareItem: RTShareItem?
    @FocusState private var rtInputFocused: Bool

    @StateObject private var rtSpeech = RTSpeechService()

    private var rtPreferences: RTPreferences { rtEnvironment.rtPreferences.rtPreferences }
    private var rtSourceLanguage: RTLanguage {
        RTLanguageCatalog.rtLanguage(rtCode: rtDetectedSource ?? rtPreferences.rtSourceLanguage) ?? RTLanguageCatalog.rtAuto
    }
    private var rtTargetLanguage: RTLanguage {
        RTLanguageCatalog.rtLanguage(rtCode: rtPreferences.rtTargetLanguage) ?? RTLanguageCatalog.rtLanguage(rtCode: "zh")!
    }
    private var rtBusy: Bool {
        if case .rtTranslating = rtState { return true }
        return false
    }
    private var rtRecent: [RTRecord] {
        Array(rtEnvironment.rtSnapshot.rtRecords.prefix(5))
    }

    var body: some View {
        ZStack {
            rtTheme.rtBackgroundGradient.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    rtLanguageBar
                    rtInputCard
                    rtTranslateButton
                    rtResultSection
                    if rtPreferences.rtShouldShowSuggestions, rtState == .rtEmpty { rtSuggestionRow }
                    rtRecentSection
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("文本翻译")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { rtInputFocused = false }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    rtShowModel = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "cpu")
                        Text(rtPreferences.rtTranslationModel.rtTitle)
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(rtTheme.rtColor(.rtAction))
                }
            }
        }
        .sheet(isPresented: $rtShowLanguageSource) {
            RTLanguagePickerSheet(rtIsSource: true)
                .environmentObject(rtEnvironment)
        }
        .sheet(isPresented: $rtShowLanguageTarget) {
            RTLanguagePickerSheet(rtIsSource: false)
                .environmentObject(rtEnvironment)
        }
        .sheet(isPresented: $rtShowModel) {
            RTModelPickerSheet()
                .environmentObject(rtEnvironment)
        }
        .sheet(isPresented: $rtShowWriting) {
            RTWritingToolSheet(rtInitialText: rtSourceText) { rtText in
                rtSourceText = rtText
                rtTranslate()
            }
            .environmentObject(rtEnvironment)
        }
        .fullScreenCover(isPresented: $rtShowExpanded) {
            RTExpandedTranslationView(
                rtSourceText: rtSourceText,
                rtTargetText: rtTargetText,
                rtRecord: rtCurrentRecord
            )
            .environmentObject(rtEnvironment)
        }
        .sheet(item: $rtShareItem) { rtItem in
            RTShareSheet(rtItems: [rtItem.rtText])
        }
        .onChange(of: rtSpeech.rtPartial) { rtValue in
            if !rtValue.isEmpty { rtSourceText = rtValue }
        }
        .onChange(of: rtSpeech.rtIsRecording) { rtRecording in
            if !rtRecording, !rtSpeech.rtTranscript.isEmpty {
                rtSourceText = rtSpeech.rtTranscript
            }
        }
        .onChange(of: rtSpeech.rtErrorMessage) { rtMessage in
            if let rtMessage { rtErrorMessage = rtMessage }
        }
        .onDisappear {
            rtTask?.cancel()
            if rtSpeech.rtIsRecording { rtSpeech.rtStop() }
        }
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-RTVerifyTranslation"), rtSourceText.isEmpty {
                rtSourceText = "Hello, how are you?"
                try? await Task.sleep(nanoseconds: 500_000_000)
                rtTranslate()
            }
            #endif
        }
    }

    // MARK: - 语言栏

    private var rtLanguageBar: some View {
        HStack(spacing: 8) {
            Button {
                rtShowLanguageSource = true
            } label: {
                HStack(spacing: 6) {
                    Text(rtSourceLanguage.rtFlag)
                    Text(rtPreferences.rtSourceLanguage == RTLanguageCatalog.rtAutoCode && rtDetectedSource != nil ? RTLanguageCatalog.rtName(rtCode: rtDetectedSource ?? "auto") : rtSourceLanguage.rtName)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(rtTheme.rtPrimaryText)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Capsule().fill(rtTheme.rtCard))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                let rtOldSource = rtPreferences.rtSourceLanguage
                let rtOldTarget = rtPreferences.rtTargetLanguage
                if rtOldSource != RTLanguageCatalog.rtAutoCode {
                    rtEnvironment.rtPreferences.rtSetSourceLanguage(rtOldTarget)
                }
                rtEnvironment.rtPreferences.rtSetTargetLanguage(rtOldSource == RTLanguageCatalog.rtAutoCode ? "en" : rtOldSource)
                rtDetectedSource = nil
                if !rtTargetText.isEmpty { rtTranslate() }
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(rtTheme.rtColor(.rtAction))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(rtTheme.rtColor(.rtAction).opacity(0.12)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("交换源语言和目标语言")

            Button {
                rtShowLanguageTarget = true
            } label: {
                HStack(spacing: 6) {
                    Text(rtTargetLanguage.rtFlag)
                    Text(rtTargetLanguage.rtName)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(rtTheme.rtPrimaryText)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Capsule().fill(rtTheme.rtCard))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            if rtPreferences.rtOnDeviceTranslation {
                Text("离线")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color.rtHex("#00A88E"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.rtHex("#00A88E").opacity(0.14)))
            }
        }
    }

    // MARK: - 输入卡

    private var rtInputCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(rtSourceLanguage.rtName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                Spacer()
                if !rtSourceText.isEmpty {
                    Text("\(rtSourceText.count) 字符")
                        .font(.caption2)
                        .foregroundStyle(rtTheme.rtSecondaryText)
                }
            }
            ZStack(alignment: .topLeading) {
                if rtSourceText.isEmpty {
                    Text("输入或粘贴需要翻译的内容…")
                        .font(.system(size: 17))
                        .foregroundStyle(rtTheme.rtSecondaryText.opacity(0.72))
                        .padding(.top, 8)
                        .padding(.leading, 4)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $rtSourceText)
                    .accessibilityIdentifier("translate.input")
                    .font(.system(size: 18))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 132, maxHeight: 210)
                    .focused($rtInputFocused)
                    .foregroundStyle(rtTheme.rtPrimaryText)
                    .onChange(of: rtSourceText) { _ in
                        if rtState != .rtEmpty && rtState != .rtWriting { rtState = .rtWriting }
                    }
            }
            if rtSpeech.rtIsRecording {
                HStack(spacing: 8) {
                    Circle().fill(Color.red).frame(width: 8, height: 8)
                    Text("正在聆听… \(rtSpeech.rtPartial.isEmpty ? "请开始说话" : "")")
                        .font(.caption)
                        .foregroundStyle(rtTheme.rtSecondaryText)
                        .lineLimit(1)
                }
            }
            Divider().overlay(rtTheme.rtSeparator)
            HStack(spacing: 6) {
                RTInputTool(rtIcon: "doc.on.clipboard", rtTitle: "粘贴") {
                    if let rtPasted = UIPasteboard.general.string, !rtPasted.isEmpty {
                        rtSourceText = rtPasted
                        rtInputFocused = true
                    } else {
                        rtErrorMessage = "剪贴板中没有可用的文本"
                    }
                }
                RTInputTool(rtIcon: "camera.fill", rtTitle: "相机") {
                    rtEnvironment.rtPath.append(.rtCamera)
                }
                RTInputTool(
                    rtIcon: rtSpeech.rtIsRecording ? "stop.circle.fill" : "mic.fill",
                    rtTitle: rtSpeech.rtIsRecording ? "停止" : "说话",
                    rtAccessibilityID: "translate.mic"
                ) {
                    if rtSpeech.rtIsRecording {
                        rtSpeech.rtStop()
                    } else {
                        rtSourceText = ""
                        Task { await rtSpeech.rtStart(rtLanguageCode: rtPreferences.rtSourceLanguage) }
                    }
                }
                RTInputTool(rtIcon: "wand.and.stars", rtTitle: "改写") {
                    guard rtSourceText.components(separatedBy: .whitespacesAndNewlines).filter({ !$0.isEmpty }).count >= 2 else {
                        rtErrorMessage = "至少输入 2 个词后才能使用写作工具"
                        return
                    }
                    rtShowWriting = true
                }
                Spacer()
                if !rtSourceText.isEmpty {
                    Button {
                        rtSourceText = ""
                        rtTargetText = ""
                        rtState = .rtEmpty
                        rtErrorMessage = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 19))
                            .foregroundStyle(rtTheme.rtSecondaryText.opacity(0.7))
                    }
                    .accessibilityLabel("清空输入")
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(rtTheme.rtCard)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(rtTheme.rtSeparator.opacity(0.5), lineWidth: 0.5)
                )
        )
    }

    private var rtTranslateButton: some View {
        Button {
            rtTranslate()
        } label: {
            HStack(spacing: 8) {
                if rtBusy {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "character.bubble.fill")
                }
                Text(rtBusy ? "翻译中…" : "翻译")
            }
        }
        .buttonStyle(RTPrimaryButtonStyle(rtEnabled: !rtSourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
        .disabled(rtSourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || rtBusy)
        .accessibilityIdentifier("translate.submit")
    }

    // MARK: - 结果

    @ViewBuilder
    private var rtResultSection: some View {
        if let rtErrorMessage {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(rtTheme.rtColor(.rtStatusError))
                Text(rtErrorMessage)
                    .font(.footnote)
                    .foregroundStyle(rtTheme.rtColor(.rtStatusError))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(rtTheme.rtColor(.rtStatusError).opacity(0.08))
            )
        }

        if !rtTargetText.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(rtTargetLanguage.rtFlag)
                    Text(rtTargetLanguage.rtName)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(rtTheme.rtSecondaryText)
                    if rtPreferences.rtOnDeviceTranslation {
                        Text("离线结果")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Color.rtHex("#00A88E"))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.rtHex("#00A88E").opacity(0.12)))
                    }
                    Spacer()
                    Button {
                        rtEnvironment.rtTTS.rtSpeak(rtTargetText, rtLanguageCode: rtPreferences.rtTargetLanguage)
                    } label: {
                        Image(systemName: rtEnvironment.rtTTS.rtIsSpeaking ? "speaker.wave.3.fill" : "play.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(rtTheme.rtColor(.rtAction))
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(rtTheme.rtColor(.rtAction).opacity(0.12)))
                    }
                    .accessibilityLabel("朗读译文")
                }
                Text(rtTargetText)
                    .accessibilityIdentifier("translate.result")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let rtTransliteration, !rtTransliteration.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("音译")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                        Text(rtTransliteration)
                            .font(.system(size: 14))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                    }
                }
                if !rtContextRows.isEmpty || rtContextLoading || rtContextError != nil {
                    rtContextSection
                }
                if rtPreferences.rtAI.rtContextualization {
                    Text("AI 生成内容可能不准确，请仔细核对结果。")
                        .font(.system(size: 10))
                        .foregroundStyle(rtTheme.rtSecondaryText.opacity(0.8))
                }
                Divider().overlay(rtTheme.rtSeparator)
                HStack(spacing: 4) {
                    RTToolbarButton(rtIcon: "doc.on.doc", rtTitle: "复制") {
                        UIPasteboard.general.string = rtTargetText
                        rtEnvironment.rtShowToast("已复制译文")
                    }
                    RTToolbarButton(rtIcon: "arrow.up.left.and.arrow.down.right", rtTitle: "展开") {
                        rtShowExpanded = true
                    }
                    RTToolbarButton(rtIcon: "square.and.arrow.up", rtTitle: "分享") {
                        rtShareItem = RTShareItem(rtText: "\(rtSourceText)\n\n\(rtTargetText)")
                    }
                    RTToolbarButton(rtIcon: rtIsFavorite ? "heart.fill" : "heart", rtTitle: rtIsFavorite ? "已收藏" : "收藏") {
                        rtToggleFavorite()
                    }
                    RTToolbarButton(rtIcon: "arrow.triangle.2.circlepath", rtTitle: "另译") {
                        rtGenerateAlternative()
                    }
                    RTToolbarButton(rtIcon: "hand.thumbsup", rtTitle: "有帮助") {
                        rtFeedbackUp.toggle()
                        rtFeedbackDown = false
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(rtTheme.rtCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(rtTheme.rtColor(.rtAction).opacity(0.16), lineWidth: 1)
                    )
            )
        }
    }

    private var rtContextSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("语境信息")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                Spacer()
                if rtContextLoading { ProgressView().scaleEffect(0.7) }
                if rtContextError != nil {
                    Button("重试") { rtLoadContextualInfo() }
                        .font(.caption.weight(.semibold))
                }
            }
            if let rtContextError {
                Text(rtContextError)
                    .font(.caption)
                    .foregroundStyle(rtTheme.rtColor(.rtStatusError))
            }
            ForEach(rtContextRows) { rtRow in
                HStack(alignment: .top, spacing: 10) {
                    Text(rtRow.rtTitle)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(rtTheme.rtColor(.rtAction))
                        .frame(width: 64, alignment: .leading)
                    Text(rtRow.rtDetail)
                        .font(.system(size: 12))
                        .foregroundStyle(rtTheme.rtPrimaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 3)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(rtTheme.rtColor(.rtAction).opacity(0.06))
        )
    }

    private var rtSuggestionRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("试试这样翻译")
                .font(.caption.weight(.semibold))
                .foregroundStyle(rtTheme.rtSecondaryText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(rtSuggestions, id: \.self) { rtSuggestion in
                        Button {
                            rtSourceText = rtSuggestion
                            rtTranslate()
                        } label: {
                            Text(rtSuggestion)
                                .font(.system(size: 13))
                                .foregroundStyle(rtTheme.rtPrimaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(rtTheme.rtCard))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var rtRecentSection: some View {
        if !rtRecent.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("最近翻译")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(rtTheme.rtPrimaryText)
                    Spacer()
                    Button("查看全部") { rtEnvironment.rtPath.append(.rtHistory) }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(rtTheme.rtColor(.rtAction))
                }
                ForEach(rtRecent) { rtRecord in
                    Button {
                        rtEnvironment.rtPath.append(.rtReading(rtRecord.id))
                    } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(rtRecord.rtSourceText)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(rtTheme.rtPrimaryText)
                                    .lineLimit(1)
                                Text(rtRecord.rtTargetText)
                                    .font(.system(size: 13))
                                    .foregroundStyle(rtTheme.rtSecondaryText)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(rtTheme.rtSecondaryText)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(rtTheme.rtCard))
                        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 行为

    private func rtTranslate() {
        let rtInput = rtSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtInput.isEmpty else { return }
        rtTask?.cancel()
        rtErrorMessage = nil
        rtState = .rtTranslating
        rtInputFocused = false
        rtTransliteration = nil
        rtContextRows = []
        rtContextError = nil
        let rtSource = rtPreferences.rtSourceLanguage
        let rtTarget = rtPreferences.rtTargetLanguage
        rtTask = Task {
            do {
                let rtOutcome = try await rtEnvironment.rtTranslate(rtText: rtInput, rtSource: rtSource, rtTarget: rtTarget)
                guard !Task.isCancelled else { return }
                rtTargetText = rtOutcome.rtText
                rtDetectedSource = rtOutcome.rtDetectedSource
                rtState = .rtTranslated
                if rtPreferences.rtSoundEffects { RTSoundEffects.rtPlayTranslationSuccess() }
                rtFeedbackUp = false
                rtFeedbackDown = false
                rtEnvironment.rtPreferences.rtRegisterTranslationForReview()
                rtPersistRecord(rtInput: rtInput, rtTarget: rtTarget)
                rtLoadTransliterationIfNeeded(rtInput: rtInput, rtTarget: rtTarget)
                rtLoadContextualInfo()
                if let rtDetected = rtOutcome.rtDetectedSource,
                   rtEnvironment.rtPreferences.rtPreferences.rtSourceLanguage == RTLanguageCatalog.rtAutoCode {
                    rtEnvironment.rtShowToast("检测到源语言：\(RTLanguageCatalog.rtName(rtCode: rtDetected))")
                }
            } catch {
                guard !Task.isCancelled else { return }
                rtErrorMessage = error.localizedDescription
                rtState = .rtFailed
            }
        }
    }

    private func rtPersistRecord(rtInput: String, rtTarget: String) {
        let rtRecord = RTRecord(
            rtSourceText: rtInput,
            rtTargetText: rtTargetText,
            rtSourceLanguage: rtDetectedSource ?? rtPreferences.rtSourceLanguage,
            rtTargetLanguage: rtTarget,
            rtTransliteration: rtTransliteration,
            rtOrigin: .rtText
        )
        rtCurrentRecord = rtRecord
        rtIsFavorite = false
        rtEnvironment.rtSaveRecord(rtRecord)
    }

    private func rtToggleFavorite() {
        guard let rtCurrentRecord else { return }
        rtIsFavorite.toggle()
        rtEnvironment.rtToggleFavorite(rtCurrentRecord)
    }

    private func rtGenerateAlternative() {
        guard !rtSourceText.isEmpty else { return }
        guard rtPreferences.rtAI.rtAITranslations else {
            rtEnvironment.rtShowToast("请在设置中开启 AI 翻译")
            return
        }
        rtState = .rtTranslating
        rtErrorMessage = nil
        let rtInput = rtSourceText
        let rtTarget = rtPreferences.rtTargetLanguage
        Task {
            do {
                let rtAlternative = try await rtEnvironment.rtAI.rtAlternativeTranslation(
                    rtText: rtInput, rtSource: rtPreferences.rtSourceLanguage, rtTarget: rtTarget
                )
                guard !Task.isCancelled else { return }
                rtTargetText = rtAlternative
                rtState = .rtTranslated
            } catch {
                rtErrorMessage = error.localizedDescription
                rtState = .rtFailed
            }
        }
    }

    private func rtLoadTransliterationIfNeeded(rtInput: String, rtTarget: String) {
        guard rtPreferences.rtAI.rtTransliteration,
              let rtLanguage = RTLanguageCatalog.rtLanguage(rtCode: rtTarget) else { return }
        Task {
            do {
                let rtResult = try await rtEnvironment.rtAI.rtTransliteration(rtText: rtTargetText, rtTargetLanguage: rtLanguage)
                guard !Task.isCancelled else { return }
                rtTransliteration = rtResult.trimmingCharacters(in: .whitespacesAndNewlines)
            } catch {
                // 音译是可选增强，失败不影响主译文。
            }
        }
    }

    private func rtLoadContextualInfo() {
        guard rtPreferences.rtAI.rtContextualization, !rtSourceText.isEmpty else { return }
        rtContextLoading = true
        rtContextError = nil
        let rtText = rtSourceText
        let rtTarget = rtPreferences.rtTargetLanguage
        let rtPaid = rtEnvironment.rtIsPremium
        Task {
            do {
                var rtRows: [RTContextualEntry] = []
                for rtCategory in [RTContextualCategory.rtExamples, .rtSynonyms, .rtDictionary] {
                    let rtResult = try await rtEnvironment.rtAI.rtContextualInfo(
                        rtText: rtText, rtTargetLanguage: rtTarget, rtCategory: rtCategory, rtPaid: rtPaid
                    )
                    rtRows.append(contentsOf: rtResult)
                }
                guard !Task.isCancelled else { return }
                rtContextRows = rtRows
                rtContextLoading = false
            } catch {
                guard !Task.isCancelled else { return }
                rtContextLoading = false
                rtContextError = "语境信息加载失败"
            }
        }
    }
}

enum RTTranslateState: Equatable {
    case rtEmpty
    case rtWriting
    case rtTranslating
    case rtTranslated
    case rtFailed
}

private struct RTInputTool: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtIcon: String
    let rtTitle: String
    var rtAccessibilityID: String?
    let rtAction: () -> Void

    init(rtIcon: String, rtTitle: String, rtAccessibilityID: String? = nil, rtAction: @escaping () -> Void) {
        self.rtIcon = rtIcon
        self.rtTitle = rtTitle
        self.rtAccessibilityID = rtAccessibilityID
        self.rtAction = rtAction
    }

    var body: some View {
        Button(action: rtAction) {
            HStack(spacing: 5) {
                Image(systemName: rtIcon)
                    .font(.system(size: 14, weight: .medium))
                Text(rtTitle)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(rtTheme.rtSecondaryText)
            .padding(.horizontal, 8)
            .frame(height: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(rtAccessibilityID ?? "")
    }
}

struct RTToolbarButton: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtIcon: String
    let rtTitle: String
    let rtAction: () -> Void

    var body: some View {
        Button(action: rtAction) {
            VStack(spacing: 4) {
                Image(systemName: rtIcon)
                    .font(.system(size: 16, weight: .medium))
                Text(rtTitle)
                    .font(.system(size: 9))
                    .lineLimit(1)
            }
            .foregroundStyle(rtTheme.rtSecondaryText)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTLanguagePickerSheet: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    let rtIsSource: Bool
    @State private var rtSearch = ""

    private var rtAvailable: [RTLanguage] {
        var rtLanguages = RTLanguageCatalog.rtAll
        if rtIsSource { rtLanguages.insert(RTLanguageCatalog.rtAuto, at: 0) }
        guard !rtSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return rtLanguages }
        let rtQuery = rtSearch.lowercased()
        return rtLanguages.filter {
            $0.rtName.lowercased().contains(rtQuery)
                || $0.rtEnglishName.lowercased().contains(rtQuery)
                || $0.rtCode.lowercased().contains(rtQuery)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(rtTheme.rtSecondaryText)
                        TextField("搜索语言", text: $rtSearch)
                            .textInputAutocapitalization(.never)
                    }
                }
                Section {
                    ForEach(rtAvailable) { rtLanguage in
                        Button {
                            if rtIsSource {
                                rtEnvironment.rtPreferences.rtSetSourceLanguage(rtLanguage.rtCode)
                            } else {
                                rtEnvironment.rtPreferences.rtSetTargetLanguage(rtLanguage.rtCode)
                            }
                            rtDismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Text(rtLanguage.rtFlag)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rtLanguage.rtName)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(rtTheme.rtPrimaryText)
                                    Text(rtLanguage.rtEnglishName)
                                        .font(.caption2)
                                        .foregroundStyle(rtTheme.rtSecondaryText)
                                }
                                Spacer()
                                if rtIsSource {
                                    if rtEnvironment.rtPreferences.rtPreferences.rtSourceLanguage == rtLanguage.rtCode {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(rtTheme.rtColor(.rtAction))
                                    }
                                } else if rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage == rtLanguage.rtCode {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(rtTheme.rtColor(.rtAction))
                                }
                                if rtLanguage.rtCode != RTLanguageCatalog.rtAutoCode,
                                   rtEnvironment.rtPreferences.rtPreferences.rtOnDeviceTranslation {
                                    RTOfflineBadge(rtLanguageCode: rtLanguage.rtCode)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(rtIsSource ? "选择源语言" : "选择目标语言")
                }
            }
            .scrollContentBackground(.hidden)
            .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
            .navigationTitle(rtIsSource ? "源语言" : "目标语言")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { rtDismiss() }
                }
            }
        }
    }
}

private struct RTOfflineBadge: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtLanguageCode: String
    @State private var rtStatus: RTOfflineModelStatus = .rtNotDownloaded

    var body: some View {
        Group {
            switch rtStatus {
            case .rtDownloaded:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.rtHex("#00A88E"))
            case .rtDownloading:
                ProgressView().scaleEffect(0.7)
            case .rtNotDownloaded:
                Image(systemName: "arrow.down.circle")
                    .foregroundStyle(rtTheme.rtSecondaryText)
            case .rtUnsupported:
                Text("不支持离线")
                    .font(.system(size: 9))
                    .foregroundStyle(rtTheme.rtSecondaryText)
            }
        }
        .task(id: rtLanguageCode) {
            rtStatus = await RTOfflineTranslationService.rtShared.rtStatus(rtLanguageCode: rtLanguageCode)
        }
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTModelPickerSheet: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(RTTranslationModel.allCases, id: \.self) { rtModel in
                        Button {
                            if rtModel.rtIsPremium && !rtEnvironment.rtIsPremium {
                                rtDismiss()
                                rtEnvironment.rtRequestPremium {
                                    rtEnvironment.rtPreferences.rtSetModel(rtModel)
                                }
                            } else {
                                rtEnvironment.rtPreferences.rtSetModel(rtModel)
                                rtDismiss()
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: rtModel == .rtVolcano ? "flame.fill" : "sparkles")
                                    .foregroundStyle(rtModel == .rtVolcano ? Color.rtHex("#FF6B35") : Color.rtHex("#7C4DFF"))
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(rtModel.rtTitle)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(rtTheme.rtPrimaryText)
                                        if rtModel.rtIsPremium {
                                            Text("PRO")
                                                .font(.system(size: 8, weight: .bold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(Color.rtHex("#F5A623")))
                                        }
                                    }
                                    Text(rtModel.rtSubtitle)
                                        .font(.caption)
                                        .foregroundStyle(rtTheme.rtSecondaryText)
                                }
                                Spacer()
                                if rtEnvironment.rtPreferences.rtPreferences.rtTranslationModel == rtModel {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(rtTheme.rtColor(.rtAction))
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } footer: {
                    Text("默认在线翻译使用火山引擎文本翻译；DeepSeek 与豆包为 AI 翻译模型，需要有效订阅。")
                }
            }
            .scrollContentBackground(.hidden)
            .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
            .navigationTitle("翻译模型")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("完成") { rtDismiss() } }
            }
        }
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTExpandedTranslationView: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    let rtSourceText: String
    let rtTargetText: String
    let rtRecord: RTRecord?
    @State private var rtShareItem: RTShareItem?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.rtHex("#0B1626"), Color.rtHex("#132A46")],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    Text("原文")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                    Text(rtSourceText)
                        .font(.system(size: 17))
                        .foregroundStyle(.white.opacity(0.72))
                        .textSelection(.enabled)
                    Divider().overlay(.white.opacity(0.16))
                    Text("译文")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                    Text(rtTargetText)
                        .font(.system(size: 26, weight: .regular))
                        .foregroundStyle(.white)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(24)
            }
            VStack {
                HStack {
                    Spacer()
                    Button {
                        rtDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Color.rtHex("#1C1C1E"))
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(.white))
                    }
                    .accessibilityLabel("关闭")
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                Spacer()
                HStack(spacing: 12) {
                    Button {
                        UIPasteboard.general.string = rtTargetText
                        rtEnvironment.rtShowToast("已复制译文")
                    } label: {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(RTExpandedActionStyle())
                    Button {
                        rtShareItem = RTShareItem(rtText: "\(rtSourceText)\n\n\(rtTargetText)")
                    } label: {
                        Label("分享", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(RTExpandedActionStyle())
                    if let rtRecord {
                        Button {
                            if let rtURL = RTPDFExporter.rtMakePDF(
                                rtRecords: [rtRecord],
                                rtLanguagePairTitle: "\(RTLanguageCatalog.rtName(rtCode: rtRecord.rtSourceLanguage)) - \(RTLanguageCatalog.rtName(rtCode: rtRecord.rtTargetLanguage))"
                            ) {
                                rtShareItem = RTShareItem(rtText: rtURL.absoluteString, rtURL: rtURL)
                            } else {
                                rtEnvironment.rtShowToast("PDF 导出失败")
                            }
                        } label: {
                            Label("导出 PDF", systemImage: "doc.richtext")
                        }
                        .buttonStyle(RTExpandedActionStyle())
                    }
                }
                .padding(.bottom, 22)
            }
        }
        .sheet(item: $rtShareItem) { rtItem in
            RTShareSheet(rtItems: rtItem.rtURL.map { [$0] } ?? [rtItem.rtText])
        }
    }
}

struct RTExpandedActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Capsule().fill(.white.opacity(configuration.isPressed ? 0.2 : 0.12)))
    }
}

struct RTShareItem: Identifiable {
    let id = UUID()
    let rtText: String
    var rtURL: URL? = nil
}

struct RTShareSheet: UIViewControllerRepresentable {
    let rtItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: rtItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTWritingToolSheet: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    let rtInitialText: String
    let rtApply: (String) -> Void

    @State private var rtInput: String
    @State private var rtOutput = ""
    @State private var rtTone: RTAIClient.RTTone = .rtKeep
    @State private var rtLength: RTAIClient.RTLength = .rtKeep
    @State private var rtGrammar = false
    @State private var rtBusy = false
    @State private var rtError: String?
    @State private var rtHistory: [String] = []
    @State private var rtRedoStack: [String] = []

    init(rtInitialText: String, rtApply: @escaping (String) -> Void) {
        self.rtInitialText = rtInitialText
        self.rtApply = rtApply
        _rtInput = State(initialValue: rtInitialText)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("待处理文本")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                        TextEditor(text: $rtInput)
                            .font(.system(size: 16))
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 110)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(rtTheme.rtCard))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("语气")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(RTAIClient.RTTone.allCases, id: \.self) { rtValue in
                                    Button(rtValue.rtTitle) {
                                        rtTone = rtValue
                                    }
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(rtTone == rtValue ? .white : rtTheme.rtPrimaryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(rtTone == rtValue ? rtTheme.rtColor(.rtAction) : rtTheme.rtCard))
                                }
                            }
                        }
                        Text("长度")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                        HStack(spacing: 8) {
                            ForEach(RTAIClient.RTLength.allCases, id: \.self) { rtValue in
                                Button(rtValue.rtTitle) { rtLength = rtValue }
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(rtLength == rtValue ? .white : rtTheme.rtPrimaryText)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Capsule().fill(rtLength == rtValue ? rtTheme.rtColor(.rtAction) : rtTheme.rtCard))
                            }
                            Toggle("纠错", isOn: $rtGrammar)
                                .font(.system(size: 12))
                                .tint(rtTheme.rtColor(.rtAction))
                        }
                    }
                    HStack(spacing: 10) {
                        Button {
                            rtRun(.rtProofread)
                        } label: {
                            Text("语法纠错")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(RTSecondaryActionStyle())
                        Button {
                            rtRun(.rtRewrite)
                        } label: {
                            Text("AI 润色")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(RTPrimaryButtonStyle())
                    }
                    if rtBusy {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("正在生成…")
                                .font(.caption)
                                .foregroundStyle(rtTheme.rtSecondaryText)
                        }
                    }
                    if let rtError {
                        Text(rtError)
                            .font(.caption)
                            .foregroundStyle(rtTheme.rtColor(.rtStatusError))
                    }
                    if !rtOutput.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("结果")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(rtTheme.rtSecondaryText)
                            Text(rtOutput)
                                .font(.system(size: 16))
                                .foregroundStyle(rtTheme.rtPrimaryText)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(rtTheme.rtCard))
                            HStack(spacing: 8) {
                                Button("撤销") { rtUndo() }
                                    .buttonStyle(RTSecondaryActionStyle())
                                    .disabled(rtHistory.isEmpty)
                                Button("重做") { rtRedo() }
                                    .buttonStyle(RTSecondaryActionStyle())
                                    .disabled(rtRedoStack.isEmpty)
                                Button("再生成") { rtRun(.rtRegenerate) }
                                    .buttonStyle(RTSecondaryActionStyle())
                                Button("写回输入框") {
                                    rtApply(rtOutput)
                                    rtDismiss()
                                }
                                .buttonStyle(RTPrimaryButtonStyle())
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
            .navigationTitle("AI 写作工具")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { rtDismiss() }
                }
            }
        }
    }

    private func rtRun(_ rtAction: RTAIClient.RTWritingAction) {
        let rtText = rtInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard rtText.components(separatedBy: .whitespacesAndNewlines).filter({ !$0.isEmpty }).count >= 2 else {
            rtError = "至少输入 2 个词后才能生成"
            return
        }
        guard rtEnvironment.rtPreferences.rtPreferences.rtAI.rtAITranslations else {
            rtError = "AI 能力已关闭"
            return
        }
        if !rtEnvironment.rtIsPremium, !rtEnvironment.rtPreferences.rtConsumeWritingAllowance(rtLimit: 5) {
            rtEnvironment.rtRequestPremium { }
            rtError = "今日免费次数已用完，订阅后可继续使用"
            return
        }
        rtBusy = true
        rtError = nil
        let rtSelectedAction = rtGrammar && rtAction == .rtProofread ? RTAIClient.RTWritingAction.rtProofread : rtAction
        Task {
            do {
                let rtResult = try await rtEnvironment.rtAI.rtWriting(
                    rtInput: rtText,
                    rtAction: rtSelectedAction,
                    rtTone: rtTone,
                    rtLength: rtLength
                )
                await MainActor.run {
                    if !rtOutput.isEmpty { rtHistory.append(rtOutput) }
                    rtRedoStack.removeAll()
                    rtOutput = rtResult
                    rtBusy = false
                }
            } catch {
                await MainActor.run {
                    rtError = error.localizedDescription
                    rtBusy = false
                }
            }
        }
    }

    private func rtUndo() {
        guard let rtLast = rtHistory.popLast() else { return }
        rtRedoStack.append(rtOutput)
        rtOutput = rtLast
    }

    private func rtRedo() {
        guard let rtNext = rtRedoStack.popLast() else { return }
        rtHistory.append(rtOutput)
        rtOutput = rtNext
    }
}

struct RTSecondaryActionStyle: ButtonStyle {
    @Environment(\.rtTheme) private var rtTheme
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(rtTheme.rtPrimaryText)
            .frame(minHeight: 46)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 23, style: .continuous)
                    .fill(rtTheme.rtCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: 23, style: .continuous)
                            .strokeBorder(rtTheme.rtSeparator, lineWidth: 0.5)
                    )
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
