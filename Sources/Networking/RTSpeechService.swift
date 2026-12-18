// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import AVFoundation
import Speech

enum RTSpeechAuthorization: Sendable {
    case rtGranted
    case rtDenied
    case rtUndetermined
}

@MainActor
final class RTSpeechService: ObservableObject {
    @Published private(set) var rtIsRecording = false
    @Published private(set) var rtTranscript = ""
    @Published private(set) var rtPartial = ""
    @Published var rtErrorMessage: String?

    private let rtEngine = AVAudioEngine()
    private var rtRequest: SFSpeechAudioBufferRecognitionRequest?
    private var rtTask: SFSpeechRecognitionTask?
    private var rtRecognizer: SFSpeechRecognizer?
    private let rtRequestRouter = RTSpeechRequestRouter()

    /// 防止权限弹窗期间重复点击启动两套音频采集。
    private var rtIsStarting = false
    /// 每次开始/停止递增；旧识别回调不得修改或清理新会话。
    private var rtGeneration = 0
    private var rtTapInstalled = false

    func rtRequestPermissions() async -> RTSpeechAuthorization {
        // 权限 API 的 completion 在 TCC 后台队列回调；必须用 nonisolated 包装，
        // 否则 @MainActor 闭包在后台执行会触发 dispatch_assert_queue 崩溃。
        let rtSpeechStatus = await Self.rtRequestSpeechAuthorization()
        guard rtSpeechStatus == .authorized else {
            return rtSpeechStatus == .notDetermined ? .rtUndetermined : .rtDenied
        }
        let rtMicStatus = AVAudioSession.sharedInstance().recordPermission
        if rtMicStatus == .granted { return .rtGranted }
        if rtMicStatus == .denied { return .rtDenied }
        let rtMicGranted = await Self.rtRequestMicrophonePermission()
        return rtMicGranted ? .rtGranted : .rtDenied
    }

    nonisolated private static func rtRequestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { (rtContinuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { rtStatus in
                rtContinuation.resume(returning: rtStatus)
            }
        }
    }

    nonisolated private static func rtRequestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { (rtContinuation: CheckedContinuation<Bool, Never>) in
            AVAudioSession.sharedInstance().requestRecordPermission { rtGranted in
                rtContinuation.resume(returning: rtGranted)
            }
        }
    }

    func rtStart(rtLanguageCode: String) async {
        guard !rtIsRecording, !rtIsStarting else { return }
        rtIsStarting = true
        defer { rtIsStarting = false }

        let rtAuthorization = await rtRequestPermissions()
        guard rtAuthorization == .rtGranted else {
            rtErrorMessage = "请允许麦克风与语音识别权限后再试"
            return
        }

        do {
            try rtConfigureSession()
            rtTranscript = ""
            rtPartial = ""
            rtErrorMessage = nil
            let rtLocale = rtLocale(for: rtLanguageCode)
            let rtRecognizer = SFSpeechRecognizer(locale: rtLocale)
                ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
            guard let rtRecognizer, rtRecognizer.isAvailable else {
                rtErrorMessage = "语音识别暂不可用，请稍后重试"
                return
            }
            self.rtRecognizer = rtRecognizer

            let rtRequest = SFSpeechAudioBufferRecognitionRequest()
            rtRequest.shouldReportPartialResults = true
            rtRequest.addsPunctuation = true
            // 端上模型缺失时强制端上识别会直接失败；仅在系统明确支持时启用。
            if rtRecognizer.supportsOnDeviceRecognition {
                rtRequest.requiresOnDeviceRecognition = true
            }
            self.rtRequest = rtRequest

            let rtInputNode = rtEngine.inputNode
            let rtFormat = rtInputNode.outputFormat(forBus: 0)
            // 模拟器/无输入设备时格式可能为 0 采样率或 0 声道；installTap 会抛 Objective-C 异常。
            guard rtFormat.sampleRate > 0, rtFormat.channelCount > 0 else {
                rtRequestRouter.rtSet(nil)
                self.rtRequest = nil
                rtErrorMessage = "当前设备没有可用的麦克风输入"
                rtDeactivateSession()
                return
            }

            rtGeneration += 1
            let rtCurrentGeneration = rtGeneration
            rtRequestRouter.rtSet(rtRequest)
            if rtTapInstalled {
                rtInputNode.removeTap(onBus: 0)
                rtTapInstalled = false
            }
            rtInputNode.installTap(onBus: 0, bufferSize: 2048, format: rtFormat, block: Self.rtTapBlock(rtRequestRouter))
            rtTapInstalled = true
            rtEngine.prepare()
            try rtEngine.start()
            rtIsRecording = true

            rtTask = rtRecognizer.recognitionTask(
                with: rtRequest,
                resultHandler: Self.rtRecognitionHandler(rtService: self, rtGeneration: rtCurrentGeneration)
            )
        } catch {
            rtErrorMessage = "无法开始录音：\(error.localizedDescription)"
            rtTeardown(rtKeepTranscript: false)
        }
    }

    func rtStop() {
        rtRequest?.endAudio()
        rtTask?.cancel()
        rtTeardown(rtKeepTranscript: true)
    }

    func rtReset() {
        rtTranscript = ""
        rtPartial = ""
        rtErrorMessage = nil
    }

    nonisolated private static func rtTapBlock(_ rtRouter: RTSpeechRequestRouter) -> AVAudioNodeTapBlock {
        return { rtBuffer, _ in
            rtRouter.rtAppend(rtBuffer)
        }
    }

    nonisolated private static func rtRecognitionHandler(
        rtService: RTSpeechService,
        rtGeneration: Int
    ) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        return { rtResult, rtError in
            let rtText = rtResult?.bestTranscription.formattedString
            let rtIsFinal = rtResult?.isFinal ?? false
            let rtFailure = rtError != nil
            Task { @MainActor in
                await rtService.rtHandleRecognition(
                    rtText: rtText,
                    rtIsFinal: rtIsFinal,
                    rtFailure: rtFailure,
                    rtGeneration: rtGeneration
                )
            }
        }
    }

    private func rtHandleRecognition(rtText: String?, rtIsFinal: Bool, rtFailure: Bool, rtGeneration: Int) {
        guard self.rtGeneration == rtGeneration else { return }
        if let rtText {
            rtPartial = rtText
            if rtIsFinal { rtTranscript = rtText }
        }
        if rtFailure {
            rtErrorMessage = "语音识别中断，请重试"
        }
        if rtFailure || rtIsFinal {
            rtTeardown(rtKeepTranscript: true)
        }
    }

    private func rtTeardown(rtKeepTranscript: Bool) {
        rtGeneration += 1
        let rtFinalText = rtPartial
        rtRequestRouter.rtSet(nil)
        rtRequest = nil
        rtTask = nil
        rtRecognizer = nil
        if rtTapInstalled {
            rtEngine.inputNode.removeTap(onBus: 0)
            rtTapInstalled = false
        }
        if rtEngine.isRunning {
            rtEngine.stop()
        }
        rtEngine.reset()
        rtIsRecording = false
        rtDeactivateSession()
        if rtKeepTranscript, !rtFinalText.isEmpty {
            rtTranscript = rtFinalText
        }
    }

    private func rtDeactivateSession() {
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            // 释放音频会话失败不改变识别结果。
        }
    }

    private func rtConfigureSession() throws {
        let rtSession = AVAudioSession.sharedInstance()
        try rtSession.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .duckOthers])
        try rtSession.setActive(true, options: [])
    }

    private func rtLocale(for rtCode: String) -> Locale {
        switch rtCode {
        case "auto": Locale(identifier: "zh-CN")
        case "zh": Locale(identifier: "zh-CN")
        case "zh-Hant": Locale(identifier: "zh-TW")
        case "en": Locale(identifier: "en-US")
        case "ja": Locale(identifier: "ja-JP")
        case "ko": Locale(identifier: "ko-KR")
        case "fr": Locale(identifier: "fr-FR")
        case "de": Locale(identifier: "de-DE")
        case "es": Locale(identifier: "es-ES")
        case "ru": Locale(identifier: "ru-RU")
        case "ar": Locale(identifier: "ar-SA")
        case "pt": Locale(identifier: "pt-BR")
        case "it": Locale(identifier: "it-IT")
        default: Locale(identifier: rtCode)
        }
    }
}

/// 音频 Tap 在实时线程回调，识别请求在主线程创建/释放；用锁保护指针交换，
/// 并让 append 在锁内取出强引用后再调用，避免释放与追加并发。
private final class RTSpeechRequestRouter: @unchecked Sendable {
    private let rtLock = NSLock()
    private var rtRequest: SFSpeechAudioBufferRecognitionRequest?

    func rtSet(_ rtRequest: SFSpeechAudioBufferRecognitionRequest?) {
        rtLock.lock()
        self.rtRequest = rtRequest
        rtLock.unlock()
    }

    func rtAppend(_ rtBuffer: AVAudioPCMBuffer) {
        rtLock.lock()
        let rtCurrent = rtRequest
        rtLock.unlock()
        rtCurrent?.append(rtBuffer)
    }
}
