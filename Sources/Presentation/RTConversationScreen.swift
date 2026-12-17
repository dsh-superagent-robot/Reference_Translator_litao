// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import UIKit

struct RTConversationTurn: Identifiable {
    let id = UUID()
    let rtSourceLanguage: String
    let rtTargetLanguage: String
    let rtSourceText: String
    let rtTargetText: String
    let rtIsSourceTurn: Bool
}

struct RTConversationScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    @StateObject private var rtSpeech = RTSpeechService()

    @State private var rtTurns: [RTConversationTurn] = []
    @State private var rtActiveSource = true
    @State private var rtSelectedMode = "handsfree"
    @State private var rtShowModeSheet = false
    @State private var rtShowFeedback = false
    @State private var rtFeedbackPositive: Bool?
    @State private var rtIsTranslating = false
    @State private var rtError: String?
    @State private var rtAutoRestartTask: Task<Void, Never>?
    @State private var rtDidSubmitCurrent = false

    private var rtPreferences: RTPreferences { rtEnvironment.rtPreferences.rtPreferences }
    private var rtSourceLanguage: RTLanguage {
        RTLanguageCatalog.rtLanguage(rtCode: rtPreferences.rtSourceLanguage == "auto" ? "zh" : rtPreferences.rtSourceLanguage) ?? RTLanguageCatalog.rtLanguage(rtCode: "zh")!
    }
    private var rtTargetLanguage: RTLanguage {
        RTLanguageCatalog.rtLanguage(rtCode: rtPreferences.rtTargetLanguage) ?? RTLanguageCatalog.rtLanguage(rtCode: "en")!
    }

    var body: some View {
        ZStack {
            rtTheme.rtBackgroundGradient.ignoresSafeArea()
            VStack(spacing: 12) {
                rtLanguageHeader
                rtTurnList
                rtControlArea
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .navigationTitle("对话翻译")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("面对面模式") { rtSetMode("defaultMode") }
                    Button("免手持模式") { rtSetMode("handsfree") }
                    Divider()
                    Button("结束对话", role: .destructive) { rtEndConversation() }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $rtShowModeSheet) {
            rtModeSheet
                .presentationDetents([.fraction(0.55), .large])
        }
        .sheet(isPresented: $rtShowFeedback) {
            rtFeedbackSheet
                .presentationDetents([.height(320)])
        }
        .onAppear {
            rtSelectedMode = rtPreferences.rtConversationMode
            if !UserDefaults.standard.bool(forKey: "rt.conversationModeChosen") {
                rtShowModeSheet = true
                UserDefaults.standard.set(true, forKey: "rt.conversationModeChosen")
            }
        }
        .onChange(of: rtSpeech.rtIsRecording) { rtRecording in
            if !rtRecording {
                rtHandleTranscript(rtSpeech.rtTranscript)
            }
        }
        .onChange(of: rtSpeech.rtErrorMessage) { rtMessage in
            if let rtMessage { rtError = rtMessage }
        }
        .onDisappear {
            rtAutoRestartTask?.cancel()
            if rtSpeech.rtIsRecording { rtSpeech.rtStop() }
        }
    }

    private var rtLanguageHeader: some View {
        HStack(spacing: 10) {
            RTLanguagePanel(
                rtLanguage: rtSourceLanguage,
                rtIsActive: rtActiveSource,
                rtLatest: rtTurns.last(where: { $0.rtIsSourceTurn })?.rtSourceText,
                rtTitle: "我说"
            ) {
                rtActiveSource = true
            }
            Image(systemName: "arrow.left.arrow.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(rtTheme.rtColor(.rtAction))
            RTLanguagePanel(
                rtLanguage: rtTargetLanguage,
                rtIsActive: !rtActiveSource,
                rtLatest: rtTurns.last(where: { !$0.rtIsSourceTurn })?.rtSourceText,
                rtTitle: "对方说"
            ) {
                rtActiveSource = false
            }
        }
    }

    private var rtTurnList: some View {
        ScrollViewReader { rtProxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 12) {
                    if rtTurns.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "quote.bubble.fill")
                                .font(.system(size: 40))
                                .foregroundStyle(rtTheme.rtColor(.rtAction).opacity(0.5))
                            Text("点击麦克风开始对话")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(rtTheme.rtPrimaryText)
                            Text(rtSelectedMode == "handsfree"
                                 ? "免手持模式会自动收音，面对面交流更自然。"
                                 : "点按说话，松开后自动翻译并朗读。")
                                .font(.system(size: 13))
                                .foregroundStyle(rtTheme.rtSecondaryText)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 80)
                    }
                    ForEach(rtTurns) { rtTurn in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Text(rtTurn.rtIsSourceTurn ? rtSourceLanguage.rtFlag : rtTargetLanguage.rtFlag)
                                Text(rtTurn.rtIsSourceTurn ? "我说" : "对方说")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(rtTheme.rtSecondaryText)
                                Spacer()
                                Text(rtTurn.rtSourceText)
                                    .font(.system(size: 12))
                                    .foregroundStyle(rtTheme.rtSecondaryText)
                                    .lineLimit(1)
                            }
                            Text(rtTurn.rtTargetText)
                                .font(.system(size: 17, weight: .medium))
                                .foregroundStyle(rtTheme.rtPrimaryText)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack {
                                Button {
                                    UIPasteboard.general.string = rtTurn.rtTargetText
                                    rtEnvironment.rtShowToast("已复制译文")
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                }
                                Button {
                                    rtEnvironment.rtTTS.rtSpeak(rtTurn.rtTargetText, rtLanguageCode: rtTurn.rtTargetLanguage)
                                } label: {
                                    Image(systemName: "speaker.wave.2")
                                }
                                Spacer()
                            }
                            .font(.system(size: 13))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(rtTheme.rtCard)
                        )
                        .id(rtTurn.id)
                    }
                    Color.clear.frame(height: 1).id("rt.conversation.bottom")
                }
                .padding(.vertical, 8)
            }
            .onChange(of: rtTurns.count) { _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    rtProxy.scrollTo("rt.conversation.bottom", anchor: .bottom)
                }
            }
        }
    }

    private var rtControlArea: some View {
        VStack(spacing: 10) {
            if let rtError {
                Text(rtError)
                    .font(.system(size: 12))
                    .foregroundStyle(rtTheme.rtColor(.rtStatusError))
                    .multilineTextAlignment(.center)
            }
            if rtIsTranslating {
                HStack(spacing: 7) {
                    ProgressView().scaleEffect(0.8)
                    Text("正在翻译…")
                        .font(.system(size: 12))
                        .foregroundStyle(rtTheme.rtSecondaryText)
                }
            }
            HStack(spacing: 16) {
                Button {
                    rtShowModeSheet = true
                } label: {
                    Image(systemName: rtSelectedMode == "handsfree" ? "waveform.circle.fill" : "hand.tap.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(rtTheme.rtSecondaryText)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("切换对话模式")

                Button {
                    rtToggleRecording()
                } label: {
                    ZStack {
                        if rtSpeech.rtIsRecording {
                            Circle()
                                .fill(Color.rtHex("#0088FF").opacity(0.18))
                                .frame(width: 92, height: 92)
                                .scaleEffect(rtSpeech.rtIsRecording ? 1.08 : 0.9)
                                .animation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true), value: rtSpeech.rtIsRecording)
                        }
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color.rtHex("#0088FF"), Color.rtHex("#0066E0")],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 72, height: 72)
                        Image(systemName: rtSpeech.rtIsRecording ? "stop.fill" : "mic.fill")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 96, height: 96)
                    .contentShape(Circle())
                }
                .accessibilityLabel(rtSpeech.rtIsRecording ? "停止录音" : "开始录音")

                Button {
                    rtActiveSource.toggle()
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(rtTheme.rtColor(.rtAction))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(rtTheme.rtColor(.rtAction).opacity(0.1)))
                }
                .accessibilityLabel("切换说话方")
            }
            Text(rtSpeech.rtIsRecording ? (rtSpeech.rtPartial.isEmpty ? "正在聆听，请说话…" : rtSpeech.rtPartial) : (rtSelectedMode == "handsfree" ? "免手持模式 · 点击麦克风开始" : "点按麦克风开始说话"))
                .font(.system(size: 12))
                .foregroundStyle(rtTheme.rtSecondaryText)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(minHeight: 30)
                .padding(.horizontal, 12)
        }
        .padding(.bottom, 10)
    }

    private var rtModeSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule().fill(rtTheme.rtSeparator).frame(width: 38, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            Text("选择对话模式")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(rtTheme.rtPrimaryText)
            VStack(spacing: 10) {
                RTModeOption(
                    rtTitle: "免手持模式",
                    rtDetail: "无需持续点按，自动收音，适合面对面交流。",
                    rtIcon: "waveform.circle.fill",
                    rtSelected: rtSelectedMode == "handsfree"
                ) { rtSetMode("handsfree") }
                RTModeOption(
                    rtTitle: "面对面模式",
                    rtDetail: "点按说话，完全掌控对话节奏，适合嘈杂环境。",
                    rtIcon: "hand.tap.fill",
                    rtSelected: rtSelectedMode == "defaultMode"
                ) { rtSetMode("defaultMode") }
            }
            Spacer()
            Button("开始对话") { rtShowModeSheet = false }
                .buttonStyle(RTPrimaryButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 18)
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
    }

    private var rtFeedbackSheet: some View {
        VStack(spacing: 18) {
            Capsule().fill(rtTheme.rtSeparator).frame(width: 38, height: 5)
                .padding(.top, 10)
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 34))
                .foregroundStyle(rtTheme.rtColor(.rtAction))
            Text("对话体验如何？")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(rtTheme.rtPrimaryText)
            Text("花一点时间评价本次对话，帮助我们做得更好。")
                .font(.system(size: 13))
                .foregroundStyle(rtTheme.rtSecondaryText)
                .multilineTextAlignment(.center)
            HStack(spacing: 22) {
                Button {
                    rtFeedbackPositive = true
                    rtEnvironment.rtPreferences.rtMarkFeedbackAppeared()
                    rtShowFeedback = false
                    rtDismiss()
                } label: {
                    Image(systemName: "hand.thumbsup.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color.rtHex("#00A88E"))
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(Color.rtHex("#00A88E").opacity(0.12)))
                }
                Button {
                    rtFeedbackPositive = false
                    rtEnvironment.rtPreferences.rtMarkFeedbackAppeared()
                    rtShowFeedback = false
                    rtDismiss()
                } label: {
                    Image(systemName: "hand.thumbsdown.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color.rtHex("#FF6B6B"))
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(Color.rtHex("#FF6B6B").opacity(0.12)))
                }
            }
            Button("跳过") {
                rtEnvironment.rtPreferences.rtMarkFeedbackAppeared()
                rtShowFeedback = false
                rtDismiss()
            }
            .font(.system(size: 13))
            .foregroundStyle(rtTheme.rtSecondaryText)
            Spacer()
        }
        .padding(.horizontal, 24)
        .background(rtTheme.rtBackgroundGradient.ignoresSafeArea())
    }

    // MARK: - 行为

    private func rtSetMode(_ rtMode: String) {
        rtSelectedMode = rtMode
        rtEnvironment.rtPreferences.rtSetConversationMode(rtMode)
        rtShowModeSheet = false
    }

    private func rtToggleRecording() {
        rtError = nil
        if rtSpeech.rtIsRecording {
            rtSpeech.rtStop()
            return
        }
        rtSpeech.rtReset()
        rtDidSubmitCurrent = false
        let rtLanguage = rtActiveSource ? rtSourceLanguage : rtTargetLanguage
        Task {
            await rtSpeech.rtStart(rtLanguageCode: rtLanguage.rtCode)
        }
    }

    private func rtHandleTranscript(_ rtTranscript: String) {
        let rtText = rtTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtText.isEmpty, !rtDidSubmitCurrent else { return }
        rtDidSubmitCurrent = true
        rtIsTranslating = true
        let rtFrom = rtActiveSource ? rtSourceLanguage : rtTargetLanguage
        let rtTo = rtActiveSource ? rtTargetLanguage : rtSourceLanguage
        Task {
            do {
                let rtOutcome = try await rtEnvironment.rtTranslate(
                    rtText: rtText,
                    rtSource: rtFrom.rtCode,
                    rtTarget: rtTo.rtCode
                )
                let rtTurn = RTConversationTurn(
                    rtSourceLanguage: rtFrom.rtCode,
                    rtTargetLanguage: rtTo.rtCode,
                    rtSourceText: rtText,
                    rtTargetText: rtOutcome.rtText,
                    rtIsSourceTurn: rtActiveSource
                )
                await MainActor.run {
                    rtTurns.append(rtTurn)
                    rtIsTranslating = false
                    if rtPreferences.rtSoundEffects { RTSoundEffects.rtPlayTranslationSuccess() }
                    rtEnvironment.rtTTS.rtSpeak(rtOutcome.rtText, rtLanguageCode: rtTo.rtCode)
                    rtEnvironment.rtSaveRecord(RTRecord(
                        rtSourceText: rtText,
                        rtTargetText: rtOutcome.rtText,
                        rtSourceLanguage: rtFrom.rtCode,
                        rtTargetLanguage: rtTo.rtCode,
                        rtOrigin: .rtConversation
                    ))
                    if rtSelectedMode == "handsfree" {
                        rtScheduleAutoRestart()
                    }
                }
            } catch {
                await MainActor.run {
                    rtError = error.localizedDescription
                    rtIsTranslating = false
                }
            }
        }
    }

    private func rtScheduleAutoRestart() {
        rtAutoRestartTask?.cancel()
        rtAutoRestartTask = Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard rtSelectedMode == "handsfree", !rtSpeech.rtIsRecording else { return }
                rtActiveSource.toggle()
                rtSpeech.rtReset()
                rtDidSubmitCurrent = false
                let rtLanguage = rtActiveSource ? rtSourceLanguage : rtTargetLanguage
                Task { await rtSpeech.rtStart(rtLanguageCode: rtLanguage.rtCode) }
            }
        }
    }

    private func rtEndConversation() {
        rtAutoRestartTask?.cancel()
        if rtSpeech.rtIsRecording { rtSpeech.rtStop() }
        if !rtPreferences.rtFeedbackAppeared, !rtTurns.isEmpty {
            rtShowFeedback = true
        } else {
            rtDismiss()
        }
    }
}

private struct RTLanguagePanel: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtLanguage: RTLanguage
    let rtIsActive: Bool
    let rtLatest: String?
    let rtTitle: String
    let rtAction: () -> Void

    var body: some View {
        Button(action: rtAction) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Text(rtLanguage.rtFlag)
                    Text(rtTitle)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(rtIsActive ? rtTheme.rtColor(.rtAction) : rtTheme.rtSecondaryText)
                    Spacer()
                    if rtIsActive {
                        Circle().fill(rtTheme.rtColor(.rtAction)).frame(width: 6, height: 6)
                    }
                }
                Text(rtLanguage.rtName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(rtTheme.rtPrimaryText)
                Text(rtLatest ?? "等待开口…")
                    .font(.system(size: 11))
                    .foregroundStyle(rtTheme.rtSecondaryText)
                    .lineLimit(1)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(rtIsActive ? rtTheme.rtColor(.rtAction).opacity(0.1) : rtTheme.rtCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(rtIsActive ? rtTheme.rtColor(.rtAction).opacity(0.32) : rtTheme.rtSeparator.opacity(0.5), lineWidth: 1)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct RTModeOption: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtTitle: String
    let rtDetail: String
    let rtIcon: String
    let rtSelected: Bool
    let rtAction: () -> Void

    var body: some View {
        Button(action: rtAction) {
            HStack(spacing: 14) {
                Image(systemName: rtIcon)
                    .font(.system(size: 24))
                    .foregroundStyle(rtTheme.rtColor(.rtAction))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(rtTheme.rtColor(.rtAction).opacity(0.1)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(rtTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(rtTheme.rtPrimaryText)
                    Text(rtDetail)
                        .font(.system(size: 12))
                        .foregroundStyle(rtTheme.rtSecondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: rtSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19))
                    .foregroundStyle(rtSelected ? rtTheme.rtColor(.rtAction) : rtTheme.rtSecondaryText.opacity(0.5))
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(rtTheme.rtCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(rtSelected ? rtTheme.rtColor(.rtAction).opacity(0.5) : rtTheme.rtSeparator.opacity(0.4), lineWidth: 1)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
