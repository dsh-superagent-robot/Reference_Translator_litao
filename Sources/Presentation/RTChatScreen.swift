// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import UIKit
import OSLog
import PhotosUI

private let rtChatLogger = Logger(subsystem: "com.random.applications.unique", category: "chat")

struct RTChatMessage: Identifiable, Equatable {
    enum RTRole: Equatable {
        case rtUser
        case rtAssistant
    }
    enum RTStatus: Equatable {
        case rtStreaming
        case rtComplete
        case rtFailed(String)
    }

    var id = UUID()
    let rtRole: RTRole
    var rtContent: String
    var rtReasoning: String = ""
    var rtStatus: RTStatus = .rtComplete
    var rtFeedback: Int = 0
    var rtCollapsed = false
    var rtImageURLs: [URL] = []
}

struct RTChatAttachment: Identifiable {
    enum RTState: Equatable {
        case rtPreparing
        case rtUploading
        case rtUploaded(URL)
        case rtFailed(String)
    }
    let id = UUID()
    var rtData: Data
    var rtPreview: UIImage
    var rtState: RTState
}

struct RTImagePreview: Identifiable {
    let id = UUID()
    let rtURL: URL
}

struct RTChatScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @State private var rtMessages: [RTChatMessage] = []
    @State private var rtInput = ""
    @State private var rtIsSending = false
    @State private var rtShowResetAlert = false
    @State private var rtLimitReached = false
    @State private var rtFailedRequest: String?
    @State private var rtFollowUps: [String] = []
    @State private var rtUsedFollowUps: Set<String> = []
    @State private var rtShowReasoningFor: UUID?
    @State private var rtShareItem: RTShareItem?
    @State private var rtStreamTask: Task<Void, Never>?
    @State private var rtSuggestions: [String] = ["帮我翻译一段英文", "解释一个词的意思", "写一封简短的邮件"]
    @State private var rtAttachments: [RTChatAttachment] = []
    @State private var rtPhotoItem: PhotosPickerItem?
    @State private var rtShowCamera = false
    @State private var rtPreview: RTImagePreview?
    @FocusState private var rtInputFocused: Bool

    private let rtFollowUpPool = [
        "能再举一个例子吗？", "请用更简单的说法解释", "这个表达在正式场合合适吗？",
        "帮我把它翻译成英语", "再给我一个近义表达", "能总结成三点吗？",
        "这个用法常见吗？", "请给出使用场景"
    ]

    var body: some View {
        ZStack {
            rtTheme.rtBackgroundGradient.ignoresSafeArea()
            VStack(spacing: 0) {
                if rtMessages.isEmpty {
                    rtEmptyState
                } else {
                    rtMessageList
                }
            }
            .safeAreaInset(edge: .bottom) {
                rtInputArea
            }
        }
        .navigationTitle("AI 对话")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { rtInputFocused = false }
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 12) {
                    Button {
                        rtEnvironment.rtPreferences.rtSetDeepThinking(!rtEnvironment.rtPreferences.rtPreferences.rtAI.rtDeepThinking)
                    } label: {
                        Image(systemName: "brain.head.profile")
                            .foregroundStyle(rtEnvironment.rtPreferences.rtPreferences.rtAI.rtDeepThinking ? rtTheme.rtColor(.rtAction) : rtTheme.rtSecondaryText)
                    }
                    .accessibilityLabel("深度思考")
                    Button {
                        rtShowResetAlert = true
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .accessibilityLabel("重置对话")
                }
            }
        }
        .confirmationDialog("重置对话？", isPresented: $rtShowResetAlert, titleVisibility: .visible) {
            Button("重置", role: .destructive) { rtResetConversation() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("当前对话内容将被清空，且无法恢复。")
        }
        .sheet(item: $rtShareItem) { rtItem in
            RTShareSheet(rtItems: [rtItem.rtText])
        }
        .sheet(isPresented: $rtShowCamera) {
            RTChatCameraPicker(rtOnImage: { rtImage in
                if let rtData = rtImage.jpegData(compressionQuality: 0.9) {
                    rtAddAttachment(rtData)
                }
            })
            .ignoresSafeArea()
        }
        .fullScreenCover(item: $rtPreview) { rtItem in
            RTImagePreviewView(rtURL: rtItem.rtURL)
        }
        .onChange(of: rtPhotoItem) { rtItem in
            guard let rtItem else { return }
            Task {
                if let rtData = try? await rtItem.loadTransferable(type: Data.self) {
                    await MainActor.run { rtAddAttachment(rtData) }
                }
                await MainActor.run { rtPhotoItem = nil }
            }
        }
        .onDisappear {
            rtStreamTask?.cancel()
        }
        .task {
            rtLimitReached = !rtEnvironment.rtIsPremium && rtEnvironment.rtPreferences.rtChatCount() >= 5
            await rtLoadSuggestions()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-RTVerifyChatImage") {
                rtSeedVerificationImage(rtAutoSend: ProcessInfo.processInfo.arguments.contains("-RTVerifyChatImageSend"))
            }
            #endif
        }
    }

    private var rtEmptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            ZStack {
                Circle()
                    .fill(rtTheme.rtColor(.rtAction).opacity(0.12))
                    .frame(width: 132, height: 132)
                Image(systemName: "sparkles")
                    .font(.system(size: 46, weight: .light))
                    .foregroundStyle(rtTheme.rtColor(.rtAction))
            }
            Text("有什么可以帮您的？")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(rtTheme.rtPrimaryText)
            Text("提问、解释、翻译或写作，AI 随时在这里。")
                .font(.system(size: 14))
                .foregroundStyle(rtTheme.rtSecondaryText)
                .multilineTextAlignment(.center)
            if rtLimitReached {
                rtLimitCard
            }
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private var rtMessageList: some View {
        ScrollViewReader { rtProxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 16) {
                    ForEach(rtMessages) { rtMessage in
                        RTChatBubble(
                            rtMessage: rtMessage,
                            rtDeepThinking: rtEnvironment.rtPreferences.rtPreferences.rtAI.rtDeepThinking,
                            rtShowsReasoning: rtShowReasoningFor == rtMessage.id,
                            rtOnToggleReasoning: {
                                rtShowReasoningFor = rtShowReasoningFor == rtMessage.id ? nil : rtMessage.id
                            },
                            rtOnCopy: {
                                UIPasteboard.general.string = rtMessage.rtContent
                                rtEnvironment.rtShowToast("已复制回答")
                            },
                            rtOnShare: {
                                rtShareItem = RTShareItem(rtText: rtMessage.rtContent)
                            },
                            rtOnSpeak: {
                                rtEnvironment.rtTTS.rtSpeak(rtMessage.rtContent, rtLanguageCode: rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage)
                            },
                            rtOnLike: {
                                rtUpdateFeedback(rtMessage, rtValue: rtMessage.rtFeedback == 1 ? 0 : 1)
                            },
                            rtOnDislike: {
                                rtUpdateFeedback(rtMessage, rtValue: rtMessage.rtFeedback == -1 ? 0 : -1)
                            },
                            rtOnRetry: {
                                rtRetry()
                            },
                            rtOnToggleCollapse: {
                                rtToggleCollapse(rtMessage)
                            },
                            rtOnPreviewImage: { rtURL in
                                rtPreview = RTImagePreview(rtURL: rtURL)
                            }
                        )
                        .id(rtMessage.id)
                    }
                    if rtLimitReached { rtLimitCard }
                    if !rtFollowUps.isEmpty, !rtIsSending {
                        rtFollowUpRow
                    }
                    Color.clear.frame(height: 4).id("rt.chat.bottom")
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 10)
            }
            .onChange(of: rtMessages.count) { _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    rtProxy.scrollTo("rt.chat.bottom", anchor: .bottom)
                }
            }
            .onChange(of: rtIsSending) { _ in
                withAnimation(.easeOut(duration: 0.2)) {
                    rtProxy.scrollTo("rt.chat.bottom", anchor: .bottom)
                }
            }
        }
    }

    private var rtFollowUpRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("继续追问")
                .font(.caption.weight(.semibold))
                .foregroundStyle(rtTheme.rtSecondaryText)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(rtFollowUps, id: \.self) { rtQuestion in
                        Button {
                            rtInput = rtQuestion
                            rtSend()
                        } label: {
                            Text(rtQuestion)
                                .font(.system(size: 12))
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
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rtLimitCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "hourglass")
                .font(.system(size: 24))
                .foregroundStyle(Color.rtHex("#F5A623"))
            Text("今日免费对话次数已用完")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(rtTheme.rtPrimaryText)
            Text("订阅后可无限畅聊，并解锁 AI 写作与高级翻译模型。")
                .font(.system(size: 12))
                .foregroundStyle(rtTheme.rtSecondaryText)
                .multilineTextAlignment(.center)
            Button("订阅解锁") {
                rtEnvironment.rtPresentPaywall()
            }
            .buttonStyle(RTPrimaryButtonStyle())
            .frame(height: 44)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.rtHex("#F5A623").opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.rtHex("#F5A623").opacity(0.2), lineWidth: 1)
                )
        )
        .padding(.vertical, 6)
    }

    private var rtInputArea: some View {
        VStack(spacing: 8) {
            if !rtAttachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(rtAttachments) { rtAttachment in
                            rtAttachmentCell(rtAttachment)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            if rtMessages.isEmpty, rtEnvironment.rtPreferences.rtPreferences.rtShouldShowSuggestions {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(rtSuggestions, id: \.self) { rtSuggestion in
                            HStack(spacing: 0) {
                                Button {
                                    rtInput = rtSuggestion
                                    rtSend()
                                } label: {
                                    Text(rtSuggestion)
                                        .font(.system(size: 12))
                                        .foregroundStyle(rtTheme.rtPrimaryText)
                                        .padding(.leading, 12)
                                        .padding(.vertical, 8)
                                        .contentShape(Rectangle())
                                }
                                Button {
                                    rtInput = rtSuggestion
                                    rtInputFocused = true
                                } label: {
                                    Image(systemName: "arrow.down.left")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(rtTheme.rtSecondaryText)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 8)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel("填入输入框")
                            }
                            .background(Capsule().fill(rtTheme.rtCard))
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            HStack(alignment: .bottom, spacing: 10) {
                HStack(alignment: .bottom, spacing: 8) {
                    PhotosPicker(selection: $rtPhotoItem, matching: .images) {
                        Image(systemName: "photo")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                            .frame(width: 28, height: 30)
                    }
                    .accessibilityLabel("选择图片")
                    Button {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            rtShowCamera = true
                        } else {
                            rtEnvironment.rtShowToast("当前设备没有可用相机")
                        }
                    } label: {
                        Image(systemName: "camera")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                            .frame(width: 28, height: 30)
                    }
                    .accessibilityLabel("拍照")
                    TextField("输入消息…", text: $rtInput, axis: .vertical)
                        .accessibilityIdentifier("chat.input")
                        .lineLimit(1...5)
                        .font(.system(size: 15))
                        .focused($rtInputFocused)
                        .disabled(rtIsSending)
                    if !rtInput.isEmpty {
                        Button {
                            rtInput = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(rtTheme.rtSecondaryText.opacity(0.7))
                        }
                        .accessibilityLabel("清空输入")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(rtTheme.rtCard)
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(rtTheme.rtSeparator.opacity(0.6), lineWidth: 0.5)
                        )
                )
                Button {
                    rtSend()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(rtTheme.rtColor(.rtAction).opacity(rtInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.36 : 1)))
                }
                .disabled((rtInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && rtAttachments.isEmpty) || rtIsSending)
                .accessibilityLabel("发送")
                .accessibilityIdentifier("chat.send")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
            .background(.ultraThinMaterial)
        }
    }

    // MARK: - 行为

    private func rtSend() {
        let rtText = rtInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let rtHasImages = !rtAttachments.isEmpty
        guard !rtText.isEmpty || rtHasImages, !rtIsSending else { return }
        guard !rtLimitReached else {
            rtEnvironment.rtPresentPaywall()
            return
        }
        if rtAttachments.contains(where: { if case .rtPreparing = $0.rtState { return true }; if case .rtUploading = $0.rtState { return true }; if case .rtFailed = $0.rtState { return true }; return false }) {
            rtEnvironment.rtShowToast("请等待图片上传完成，或重试失败的图片")
            return
        }
        let rtUploadedURLs = rtAttachments.compactMap { rtAttachment -> URL? in
            if case .rtUploaded(let rtURL) = rtAttachment.rtState { return rtURL }
            return nil
        }
        if !rtEnvironment.rtIsPremium {
            let rtAllowed = rtEnvironment.rtPreferences.rtConsumeChatAllowance(rtLimit: 5)
            if !rtAllowed {
                rtLimitReached = true
                rtEnvironment.rtShowToast("今日免费对话次数已用完")
                return
            }
        }
        rtInput = ""
        rtInputFocused = false
        rtFollowUps = []
        var rtUserMessage = RTChatMessage(rtRole: .rtUser, rtContent: rtText)
        rtUserMessage.rtImageURLs = rtUploadedURLs
        rtMessages.append(rtUserMessage)
        rtAttachments.removeAll()
        let rtAssistantID = UUID()
        rtMessages.append(RTChatMessage(id: rtAssistantID, rtRole: .rtAssistant, rtContent: "", rtStatus: .rtStreaming))
        rtIsSending = true
        rtFailedRequest = nil
        let rtHistory = rtMessages
            .filter { $0.rtStatus != .rtFailed("") && ($0.rtRole == .rtUser || ($0.rtRole == .rtAssistant && !$0.rtContent.isEmpty)) }
            .map { RTAIChatMessage(
                rtRole: $0.rtRole == .rtUser ? .rtUser : .rtAssistant,
                rtContent: $0.rtContent,
                rtImageURLs: $0.rtImageURLs.map(\.absoluteString)
            ) }
        rtStreamTask?.cancel()
        rtStreamTask = Task {
            var rtContentBuffer = ""
            var rtReasoningBuffer = ""
            var rtLastFlush = Date.distantPast
            do {
                let rtConfig = try await rtEnvironment.rtAI.rtFetchConfiguration()
                var rtRequestMessages = rtHistory
                if rtRequestMessages.count > 24 {
                    rtRequestMessages = Array(rtRequestMessages.suffix(24))
                }
                for try await rtEvent in rtEnvironment.rtAI.rtStreamChat(
                    rtMessages: rtRequestMessages,
                    rtMaxTokens: 8192,
                    rtConfiguration: rtConfig
                ) {
                    guard !Task.isCancelled else { break }
                    switch rtEvent {
                    case .rtContent(let rtChunk):
                        rtContentBuffer += rtChunk
                    case .rtReasoning(let rtChunk):
                        rtReasoningBuffer += rtChunk
                    case .rtFinished:
                        break
                    }
                    let rtNow = Date()
                    if rtNow.timeIntervalSince(rtLastFlush) > 0.06 {
                        rtLastFlush = rtNow
                        rtAssign(id: rtAssistantID, rtContent: rtContentBuffer, rtReasoning: rtReasoningBuffer, rtStatus: .rtStreaming)
                    }
                }
                guard !Task.isCancelled else { return }
                let rtTrimmed = rtContentBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if rtTrimmed.isEmpty {
                    rtAssign(id: rtAssistantID, rtContent: "", rtReasoning: rtReasoningBuffer, rtStatus: .rtFailed("AI 未返回有效回答"))
                    rtFailedRequest = rtText
                    rtIsSending = false
                } else {
                    rtAssign(id: rtAssistantID, rtContent: rtTrimmed, rtReasoning: rtReasoningBuffer, rtStatus: .rtComplete)
                    rtIsSending = false
                    rtRefreshFollowUps()
                }
            } catch is CancellationError {
                rtIsSending = false
            } catch {
                guard !Task.isCancelled else { return }
                rtChatLogger.error("chat request failed: \(String(describing: error), privacy: .public)")
                let rtDescription: String
                if let rtAppError = error as? RTAppError {
                    switch rtAppError {
                    case .rtNetwork:
                        rtDescription = "无法连接网络，请检查网络连接后重试。"
                    default:
                        rtDescription = "出了点问题，要再试一次吗？"
                    }
                } else {
                    rtDescription = "出了点问题，要再试一次吗？"
                }
                rtAssign(id: rtAssistantID, rtContent: "", rtReasoning: rtReasoningBuffer, rtStatus: .rtFailed(rtDescription))
                rtFailedRequest = rtText
                rtIsSending = false
            }
        }
    }

    private func rtRetry() {
        guard let rtText = rtFailedRequest else { return }
        if let rtLast = rtMessages.last, rtLast.rtRole == .rtAssistant, case .rtFailed = rtLast.rtStatus {
            rtMessages.removeLast()
            if let rtLastUser = rtMessages.last, rtLastUser.rtRole == .rtUser {
                rtMessages.removeLast()
            }
        }
        rtInput = rtText
        rtSend()
    }

    private func rtAssign(id: UUID, rtContent: String, rtReasoning: String, rtStatus: RTChatMessage.RTStatus) {
        guard let rtIndex = rtMessages.firstIndex(where: { $0.id == id }) else { return }
        rtMessages[rtIndex].rtContent = rtContent
        rtMessages[rtIndex].rtReasoning = rtReasoning
        rtMessages[rtIndex].rtStatus = rtStatus
    }

    private func rtUpdateFeedback(_ rtMessage: RTChatMessage, rtValue: Int) {
        guard let rtIndex = rtMessages.firstIndex(where: { $0.id == rtMessage.id }) else { return }
        rtMessages[rtIndex].rtFeedback = rtValue
    }

    private func rtToggleCollapse(_ rtMessage: RTChatMessage) {
        guard let rtIndex = rtMessages.firstIndex(where: { $0.id == rtMessage.id }) else { return }
        rtMessages[rtIndex].rtCollapsed.toggle()
    }

    private func rtRefreshFollowUps() {
        let rtUnused = rtFollowUpPool.filter { !rtUsedFollowUps.contains($0) }
        let rtSelected = Array(rtUnused.shuffled().prefix(3))
        rtFollowUps = rtSelected
        rtUsedFollowUps.formUnion(rtSelected)
    }

    private func rtResetConversation() {
        rtStreamTask?.cancel()
        rtMessages.removeAll()
        rtInput = ""
        rtFollowUps = []
        rtLimitReached = false
        rtFailedRequest = nil
        rtIsSending = false
    }

    #if DEBUG
    private func rtSeedVerificationImage(rtAutoSend: Bool) {
        let rtSize = CGSize(width: 640, height: 420)
        let rtFormat = UIGraphicsImageRendererFormat()
        rtFormat.scale = 1
        let rtRenderer = UIGraphicsImageRenderer(size: rtSize, format: rtFormat)
        let rtImage = rtRenderer.image { rtContext in
            UIColor.white.setFill()
            rtContext.fill(CGRect(origin: .zero, size: rtSize))
            UIColor.systemBlue.setFill()
            rtContext.fill(CGRect(x: 24, y: 24, width: rtSize.width - 48, height: 84))
            let rtText = "HELLO TRANSLATION" as NSString
            rtText.draw(in: CGRect(x: 40, y: 44, width: rtSize.width - 80, height: 50), withAttributes: [
                .font: UIFont.systemFont(ofSize: 34, weight: .bold),
                .foregroundColor: UIColor.white
            ])
            let rtSub = "A green apple on a wooden table" as NSString
            rtSub.draw(in: CGRect(x: 40, y: 150, width: rtSize.width - 80, height: 80), withAttributes: [
                .font: UIFont.systemFont(ofSize: 28, weight: .semibold),
                .foregroundColor: UIColor.black
            ])
        }
        guard let rtData = rtImage.jpegData(compressionQuality: 0.9) else { return }
        rtAddAttachment(rtData)
        guard rtAutoSend else { return }
        Task {
            for _ in 0..<40 {
                try? await Task.sleep(nanoseconds: 500_000_000)
                let rtReady = await MainActor.run { () -> Bool in
                    rtAttachments.contains { if case .rtUploaded = $0.rtState { return true }; return false }
                }
                if rtReady {
                    await MainActor.run {
                        rtInput = "请描述这张图片的内容"
                        rtSend()
                    }
                    return
                }
            }
        }
    }
    #endif

    @ViewBuilder
    private func rtAttachmentCell(_ rtAttachment: RTChatAttachment) -> some View {
        ZStack(alignment: .topTrailing) {
            Image(uiImage: rtAttachment.rtPreview)
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            switch rtAttachment.rtState {
            case .rtPreparing, .rtUploading:
                Color.black.opacity(0.36)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(spacing: 3) {
                    ProgressView().tint(.white)
                    Text(rtAttachment.rtState == .rtPreparing ? "准备中" : "上传中")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(.white)
                }
            case .rtFailed:
                VStack(spacing: 2) {
                    Image(systemName: "exclamationmark.circle.fill")
                    Text("重试").font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(Color.black.opacity(0.52))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .onTapGesture { rtStartUpload(rtAttachment.id) }
            case .rtUploaded:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                    .padding(4)
            }
            Button {
                rtAttachments.removeAll { $0.id == rtAttachment.id }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.white, .black.opacity(0.6))
            }
            .offset(x: 6, y: -6)
            .accessibilityLabel("移除图片")
        }
        .frame(width: 66, height: 66)
    }

    private func rtAddAttachment(_ rtData: Data) {
        guard let rtPreview = UIImage(data: rtData) else {
            rtEnvironment.rtShowToast("无法读取所选图片")
            return
        }
        let rtAttachment = RTChatAttachment(rtData: rtData, rtPreview: rtPreview, rtState: .rtPreparing)
        rtAttachments.append(rtAttachment)
        let rtID = rtAttachment.id
        Task {
            let rtPrepared = await Task.detached(priority: .userInitiated) {
                RTImageCompression.rtPrepareForChat(rtData)
            }.value
            await MainActor.run {
                guard let rtIndex = rtAttachments.firstIndex(where: { $0.id == rtID }) else { return }
                guard let rtPrepared, let rtCompressedPreview = UIImage(data: rtPrepared) else {
                    rtAttachments[rtIndex].rtState = .rtFailed("图片尺寸或大小不符合上传要求")
                    rtEnvironment.rtShowToast("图片尺寸或大小不符合上传要求")
                    return
                }
                rtAttachments[rtIndex].rtData = rtPrepared
                rtAttachments[rtIndex].rtPreview = rtCompressedPreview
                rtAttachments[rtIndex].rtState = .rtUploading
                rtStartUpload(rtID)
            }
        }
    }

    private func rtStartUpload(_ rtID: UUID) {
        guard let rtIndex = rtAttachments.firstIndex(where: { $0.id == rtID }) else { return }
        let rtData = rtAttachments[rtIndex].rtData
        rtAttachments[rtIndex].rtState = .rtUploading
        Task {
            do {
                let rtURL = try await RTOSSImageService.rtShared.rtUploadImage(rtData)
                await MainActor.run {
                    guard let rtCurrent = rtAttachments.firstIndex(where: { $0.id == rtID }) else { return }
                    rtAttachments[rtCurrent].rtState = .rtUploaded(rtURL)
                }
            } catch {
                await MainActor.run {
                    guard let rtCurrent = rtAttachments.firstIndex(where: { $0.id == rtID }) else { return }
                    rtAttachments[rtCurrent].rtState = .rtFailed(error.localizedDescription)
                    rtEnvironment.rtShowToast("图片上传失败，点击缩略图重试")
                }
            }
        }
    }

    private func rtLoadSuggestions() async {
        guard rtEnvironment.rtPreferences.rtPreferences.rtAI.rtAITranslations else { return }
        if let rtGenerated = try? await rtEnvironment.rtAI.rtSuggestions(
            rtTargetLanguage: rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage,
            rtCount: 3
        ), !rtGenerated.isEmpty {
            await MainActor.run { rtSuggestions = rtGenerated }
        }
    }
}

private struct RTChatBubble: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtMessage: RTChatMessage
    let rtDeepThinking: Bool
    let rtShowsReasoning: Bool
    let rtOnToggleReasoning: () -> Void
    let rtOnCopy: () -> Void
    let rtOnShare: () -> Void
    let rtOnSpeak: () -> Void
    let rtOnLike: () -> Void
    let rtOnDislike: () -> Void
    let rtOnRetry: () -> Void
    let rtOnToggleCollapse: () -> Void
    let rtOnPreviewImage: (URL) -> Void

    private var rtLines: Int {
        rtMessage.rtContent.components(separatedBy: .newlines).count
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if rtMessage.rtRole == .rtAssistant {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [rtTheme.rtColor(.rtAction), rtTheme.rtColor(.rtAction).opacity(0.6)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                    Text("AI")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 32, height: 32)
            } else {
                Spacer(minLength: 44)
            }
            VStack(alignment: .leading, spacing: 7) {
                if rtMessage.rtRole == .rtAssistant, rtDeepThinking, !rtMessage.rtReasoning.isEmpty {
                    Button(action: rtOnToggleReasoning) {
                        HStack(spacing: 5) {
                            Image(systemName: "brain.head.profile")
                            Text(rtShowsReasoning ? "收起思考过程" : "查看思考过程")
                            Image(systemName: rtShowsReasoning ? "chevron.up" : "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(rtTheme.rtColor(.rtAction))
                    }
                    .buttonStyle(.plain)
                    if rtShowsReasoning {
                        Text(rtMessage.rtReasoning)
                            .font(.system(size: 12))
                            .foregroundStyle(rtTheme.rtSecondaryText)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(rtTheme.rtColor(.rtAction).opacity(0.06)))
                    }
                }
                switch rtMessage.rtStatus {
                case .rtStreaming where rtMessage.rtContent.isEmpty:
                    HStack(spacing: 5) {
                        ForEach(0..<3, id: \.self) { rtIndex in
                            Circle()
                                .fill(rtTheme.rtSecondaryText.opacity(0.5))
                                .frame(width: 6, height: 6)
                                .opacity(rtIndex == 0 ? 1 : 0.4)
                        }
                    }
                    .padding(.vertical, 6)
                case .rtFailed(let rtError):
                    VStack(alignment: .leading, spacing: 8) {
                        Text(rtError)
                            .accessibilityIdentifier("chat.error")
                            .font(.system(size: 14))
                            .foregroundStyle(rtTheme.rtColor(.rtStatusError))
                        Button("重试") { rtOnRetry() }
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(rtTheme.rtColor(.rtStatusError).opacity(0.1)))
                    }
                    .padding(12)
                default:
                    VStack(alignment: .leading, spacing: 4) {
                        RTChatMarkdownText(
                            rtText: rtMessage.rtCollapsed ? String(rtMessage.rtContent.prefix(240)) + "…" : rtMessage.rtContent,
                            rtAccessibilityID: rtMessage.rtRole == .rtAssistant ? "chat.assistant.text" : nil
                        )
                            .font(.system(size: 15))
                            .foregroundStyle(rtTheme.rtPrimaryText)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                        if !rtMessage.rtImageURLs.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(rtMessage.rtImageURLs.prefix(2), id: \.absoluteString) { rtURL in
                                    Button {
                                        rtOnPreviewImage(rtURL)
                                    } label: {
                                        AsyncImage(url: rtURL) { rtPhase in
                                            if let rtImage = rtPhase.image {
                                                rtImage.resizable().scaledToFill()
                                            } else {
                                                Color.black.opacity(0.12)
                                                    .overlay(ProgressView().scaleEffect(0.7))
                                            }
                                        }
                                        .frame(width: 116, height: 116)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        if rtLines > 6, rtMessage.rtContent.count > 300 {
                            Button(rtMessage.rtCollapsed ? "展开全文" : "收起") {
                                rtOnToggleCollapse()
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(rtTheme.rtColor(.rtAction))
                        }
                    }
                }
                if rtMessage.rtRole == .rtAssistant, rtMessage.rtStatus == .rtComplete, !rtMessage.rtContent.isEmpty {
                    HStack(spacing: 16) {
                        RTChatAction(rtIcon: "doc.on.doc", rtLabel: "复制", rtAction: rtOnCopy)
                        RTChatAction(rtIcon: "square.and.arrow.up", rtLabel: "分享", rtAction: rtOnShare)
                        RTChatAction(rtIcon: "speaker.wave.2", rtLabel: "朗读", rtAction: rtOnSpeak)
                        RTChatAction(rtIcon: rtMessage.rtFeedback == 1 ? "hand.thumbsup.fill" : "hand.thumbsup", rtLabel: nil, rtAction: rtOnLike)
                        RTChatAction(rtIcon: rtMessage.rtFeedback == -1 ? "hand.thumbsdown.fill" : "hand.thumbsdown", rtLabel: nil, rtAction: rtOnDislike)
                        RTChatAction(rtIcon: "arrow.triangle.2.circlepath", rtLabel: nil, rtAction: rtOnRetry)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(rtMessage.rtRole == .rtUser ? rtTheme.rtColor(.rtAction) : rtTheme.rtCard)
            )
            .frame(maxWidth: 310, alignment: .leading)
            .accessibilityIdentifier(rtMessage.rtRole == .rtAssistant ? "chat.assistant" : "chat.user")
            if rtMessage.rtRole == .rtUser { Spacer(minLength: 0) }
        }
    }

    private var rtShowsReasoningBinding: Bool { rtShowsReasoning }
}

private struct RTChatAction: View {
    @Environment(\.rtTheme) private var rtTheme
    let rtIcon: String
    let rtLabel: String?
    let rtAction: () -> Void

    var body: some View {
        Button(action: rtAction) {
            HStack(spacing: 3) {
                Image(systemName: rtIcon).font(.system(size: 12, weight: .medium))
                if let rtLabel {
                    Text(rtLabel).font(.system(size: 10))
                }
            }
            .foregroundStyle(rtTheme.rtSecondaryText)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct RTChatMarkdownText: View {
    let rtText: String
    var rtAccessibilityID: String?

    var body: some View {
        if let rtAttributed = try? AttributedString(
            markdown: rtText,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .full)
        ) {
            Text(rtAttributed)
                .accessibilityIdentifier(rtAccessibilityID ?? "")
        } else {
            Text(rtText)
                .accessibilityIdentifier(rtAccessibilityID ?? "")
        }
    }
}


struct RTChatCameraPicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var rtDismiss
    let rtOnImage: (UIImage) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(rtOnImage: rtOnImage, rtDismiss: { rtDismiss() })
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let rtPicker = UIImagePickerController()
        rtPicker.sourceType = .camera
        rtPicker.delegate = context.coordinator
        return rtPicker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let rtOnImage: (UIImage) -> Void
        let rtDismiss: () -> Void

        init(rtOnImage: @escaping (UIImage) -> Void, rtDismiss: @escaping () -> Void) {
            self.rtOnImage = rtOnImage
            self.rtDismiss = rtDismiss
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let rtImage = info[.originalImage] as? UIImage {
                rtOnImage(rtImage)
            }
            rtDismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            rtDismiss()
        }
    }
}

struct RTImagePreviewView: View {
    @Environment(\.dismiss) private var rtDismiss
    let rtURL: URL

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            AsyncImage(url: rtURL) { rtPhase in
                if let rtImage = rtPhase.image {
                    rtImage
                        .resizable()
                        .scaledToFit()
                } else if rtPhase.error != nil {
                    VStack(spacing: 8) {
                        Image(systemName: "photo.badge.exclamationmark")
                            .font(.system(size: 34))
                        Text("图片加载失败")
                    }
                    .foregroundStyle(.white.opacity(0.7))
                } else {
                    ProgressView().tint(.white)
                }
            }
            VStack {
                HStack {
                    Spacer()
                    Button {
                        rtDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(.black.opacity(0.45)))
                    }
                    .accessibilityLabel("关闭图片预览")
                    .padding(.trailing, 18)
                    .padding(.top, 12)
                }
                Spacer()
            }
        }
    }
}
