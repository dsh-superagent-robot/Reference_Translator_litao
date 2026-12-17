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
    private let rtRequestBox = RTSpeechRequestBox()

    func rtRequestPermissions() async -> RTSpeechAuthorization {
        let rtSpeechStatus = await withCheckedContinuation { (rtContinuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { rtContinuation.resume(returning: $0) }
        }
        guard rtSpeechStatus == .authorized else { return rtSpeechStatus == .notDetermined ? .rtUndetermined : .rtDenied }
        let rtMicGranted = await withCheckedContinuation { (rtContinuation: CheckedContinuation<Bool, Never>) in
            AVAudioSession.sharedInstance().requestRecordPermission { rtContinuation.resume(returning: $0) }
        }
        return rtMicGranted ? .rtGranted : .rtDenied
    }

    func rtStart(rtLanguageCode: String) async {
        guard !rtIsRecording else { return }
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
            let rtRecognizer = SFSpeechRecognizer(locale: rtLocale) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
            guard let rtRecognizer, rtRecognizer.isAvailable else {
                rtErrorMessage = "语音识别暂不可用，请稍后重试"
                return
            }
            self.rtRecognizer = rtRecognizer
            let rtRequest = SFSpeechAudioBufferRecognitionRequest()
            rtRequest.shouldReportPartialResults = true
            rtRequest.addsPunctuation = true
            if rtRecognizer.supportsOnDeviceRecognition {
                rtRequest.requiresOnDeviceRecognition = true
            }
            self.rtRequest = rtRequest
            rtRequestBox.rtRequest = rtRequest

            let rtInputNode = rtEngine.inputNode
            let rtFormat = rtInputNode.outputFormat(forBus: 0)
            guard rtFormat.sampleRate > 0 else {
                rtErrorMessage = "麦克风不可用，请检查设备"
                return
            }
            rtInputNode.removeTap(onBus: 0)
            rtInputNode.installTap(onBus: 0, bufferSize: 2048, format: rtFormat) { [rtRequestBox] rtBuffer, _ in
                rtRequestBox.rtRequest?.append(rtBuffer)
            }
            rtEngine.prepare()
            try rtEngine.start()
            rtIsRecording = true

            rtTask = rtRecognizer.recognitionTask(with: rtRequest) { [weak self] rtResult, rtError in
                let rtText = rtResult?.bestTranscription.formattedString
                let rtIsFinal = rtResult?.isFinal ?? false
                let rtFailure = rtError != nil
                Task { @MainActor in
                    guard let self else { return }
                    if let rtText {
                        self.rtPartial = rtText
                        if rtIsFinal { self.rtTranscript = rtText }
                    }
                    if rtFailure || rtIsFinal {
                        self.rtStopEngineKeepingResult()
                    }
                }
            }
        } catch {
            rtErrorMessage = "无法开始录音：\(error.localizedDescription)"
            rtStopEngineKeepingResult()
        }
    }

    func rtStop() {
        rtRequest?.endAudio()
        rtTask?.finish()
        rtStopEngineKeepingResult()
        if !rtPartial.isEmpty { rtTranscript = rtPartial }
    }

    func rtReset() {
        rtTranscript = ""
        rtPartial = ""
        rtErrorMessage = nil
    }

    private func rtStopEngineKeepingResult() {
        if rtEngine.isRunning {
            rtEngine.stop()
        }
        rtEngine.inputNode.removeTap(onBus: 0)
        rtTask = nil
        rtRequest = nil
        rtRequestBox.rtRequest = nil
        rtIsRecording = false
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

/// SFSpeechAudioBufferRecognitionRequest 只在音频 Tap 与识别任务之间传递，由 Apple 的实时识别契约约束。
private final class RTSpeechRequestBox: @unchecked Sendable {
    var rtRequest: SFSpeechAudioBufferRecognitionRequest?
}
