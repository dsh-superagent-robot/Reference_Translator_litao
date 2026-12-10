import Foundation
import AVFoundation
import Speech

// MARK: - 语音合成

@MainActor
final class SpeechSynthesizer: NSObject, ObservableObject {
    static let shared = SpeechSynthesizer()

    @Published private(set) var isSpeaking = false
    @Published private(set) var isPreparing = false
    @Published private(set) var lastSpokenText: String?
    @Published var errorMessage: String?

    private let synthesizer = AVSpeechSynthesizer()

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// 目标语言为自动检测（原应用语言码 315）时不合成。
    func speak(text: String, language: AirLanguage, speed: Double = 50) {
        let trimmed = text.trimmed
        guard !trimmed.isEmpty, !language.isAuto else { return }
        stop()
        errorMessage = nil
        isPreparing = true
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .mixWithOthers])
            try session.setActive(true, options: [])
            if session.outputVolume > 0 && session.outputVolume < 0.1 {
                errorMessage = "当前音量过低，请调高音量。"
            }
        } catch {
            errorMessage = "无法启动音频播放。"
        }

        let utterance = AVSpeechUtterance(string: String(trimmed.prefix(3000)))
        utterance.voice = voice(for: language)
        utterance.rate = avRate(fromUIRate: speed)
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        utterance.postUtteranceDelay = 0.1
        lastSpokenText = trimmed
        isPreparing = false
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
        isPreparing = false
    }

    /// 原应用：内部速率 = 用户语速 × 100，无值时默认 50，上限 255。
    private func avRate(fromUIRate speed: Double) -> Float {
        let clamped = min(max(speed, 0), 100)
        let internalValue = min(clamped * 100, 255)
        let normalized = Float(internalValue / 255.0)
        let minRate = AVSpeechUtteranceMinimumSpeechRate
        let maxRate = AVSpeechUtteranceMaximumSpeechRate
        return minRate + normalized * (maxRate - minRate) * 0.82
    }

    /// 语音查找顺序：精确语言码 → 主语言 → 列表首条 → 系统默认。
    private func voice(for language: AirLanguage) -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices()
        let localeCode = Self.localeIdentifier(for: language.code)
        if let exact = voices.first(where: { $0.language == localeCode }) { return exact }
        let main = String(localeCode.prefix(2))
        if let mainVoice = voices.first(where: { $0.language.hasPrefix(main) }) { return mainVoice }
        return AVSpeechSynthesisVoice(language: localeCode)
    }

    nonisolated static func localeIdentifier(for code: String) -> String {
        switch code {
        case "zh-Hans": return "zh-CN"
        case "zh-Hant": return "zh-TW"
        case "en": return "en-US"
        case "es": return "es-ES"
        case "fr": return "fr-FR"
        case "de": return "de-DE"
        case "ja": return "ja-JP"
        case "ko": return "ko-KR"
        case "ru": return "ru-RU"
        case "pt": return "pt-PT"
        case "it": return "it-IT"
        case "ar": return "ar-SA"
        case "hi": return "hi-IN"
        case "th": return "th-TH"
        case "vi": return "vi-VN"
        case "nb": return "nb-NO"
        default: return code
        }
    }
}

extension SpeechSynthesizer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = true }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}

// MARK: - 语音识别

@MainActor
final class SpeechRecognizer: ObservableObject {
    enum RecognitionState: String {
        case idle
        case starting
        case recording
    }

    enum RecognizerError: LocalizedError {
        case nilRecognizer
        case notAuthorizedToRecognize
        case notPermittedToRecord
        case recognizerIsUnavailable
        case audioFormatUnavailable
        case onDeviceUnavailable

        var errorDescription: String? {
            switch self {
            case .nilRecognizer: return "当前语言暂不支持语音识别。"
            case .notAuthorizedToRecognize: return "需要开启语音识别权限才能使用语音翻译。"
            case .notPermittedToRecord: return "需要开启麦克风权限才能录制语音。"
            case .recognizerIsUnavailable: return "语音识别暂时不可用，请稍后再试。"
            case .audioFormatUnavailable: return "无法读取麦克风音频，请检查设备。"
            case .onDeviceUnavailable: return "该语言暂不支持端上语音识别。"
            }
        }
    }

    @Published private(set) var state: RecognitionState = .idle
    @Published private(set) var transcript: String = ""
    @Published private(set) var partialTranscript: String = ""
    @Published private(set) var amplitudes: [CGFloat] = []
    @Published var errorMessage: String?
    @Published private(set) var isAvailable = true

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?
    private var hasInstalledTap = false
    private var noResultTimer: Timer?
    private var currentLanguage: AirLanguage = .auto

    var isRecording: Bool { state == .recording }

    func requestPermissions() async -> Bool {
        let speechStatus: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        guard speechStatus == .authorized else {
            errorMessage = RecognizerError.notAuthorizedToRecognize.localizedDescription
            return false
        }
        let micGranted: Bool = await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
        guard micGranted else {
            errorMessage = RecognizerError.notPermittedToRecord.localizedDescription
            return false
        }
        return true
    }

    func start(language: AirLanguage) async throws {
        guard state == .idle else { return }
        errorMessage = nil
        transcript = ""
        partialTranscript = ""
        amplitudes = []
        currentLanguage = language
        state = .starting

        guard await requestPermissions() else {
            state = .idle
            throw RecognizerError.notAuthorizedToRecognize
        }

        let locale = Locale(identifier: SpeechSynthesizer.localeIdentifier(for: language.code))
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            state = .idle
            throw RecognizerError.nilRecognizer
        }
        self.recognizer = recognizer
        isAvailable = recognizer.isAvailable

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        recognitionRequest = request

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else {
                throw RecognizerError.audioFormatUnavailable
            }
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
                self?.recognitionRequest?.append(buffer)
                self?.publishAmplitude(from: buffer)
            }
            hasInstalledTap = true

            audioEngine.prepare()
            try audioEngine.start()

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        let text = result.bestTranscription.formattedString
                        self.transcript = text
                        self.partialTranscript = text
                        if result.isFinal {
                            self.finishRecognition(transcript: text)
                        }
                    }
                    if let error {
                        let message = error.localizedDescription
                        if !self.transcript.isEmpty {
                            self.finishRecognition(transcript: self.transcript)
                        } else {
                            self.errorMessage = "语音识别失败：\(message)"
                            self.stop()
                        }
                    }
                }
            }

            state = .recording
            startNoResultTimer()
            Haptics.light()
        } catch {
            cleanupAudio()
            state = .idle
            if let recognizerError = error as? RecognizerError {
                throw recognizerError
            }
            throw RecognizerError.recognizerIsUnavailable
        }
    }

    func stop() {
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        cleanupAudio()
        noResultTimer?.invalidate()
        noResultTimer = nil
        state = .idle
    }

    func cancel() {
        stop()
        transcript = ""
        partialTranscript = ""
    }

    private func finishRecognition(transcript: String) {
        self.transcript = transcript
        stop()
    }

    private func startNoResultTimer() {
        noResultTimer?.invalidate()
        noResultTimer = Timer.scheduledTimer(withTimeInterval: 12, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.state == .recording else { return }
                if self.transcript.trimmed.isEmpty {
                    self.errorMessage = "未检测到语音，请重试。"
                    self.stop()
                }
            }
        }
    }

    private func cleanupAudio() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        if hasInstalledTap {
            audioEngine.inputNode.removeTap(onBus: 0)
            hasInstalledTap = false
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated private func publishAmplitude(from buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData?[0] else { return }
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return }
        var sum: Float = 0
        for index in 0..<frames {
            let sample = channelData[index]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(frames))
        let normalized = min(1, max(0.02, CGFloat(rms) * 12))
        Task { @MainActor in
            self.amplitudes.append(normalized)
            if self.amplitudes.count > 36 {
                self.amplitudes.removeFirst(self.amplitudes.count - 36)
            }
        }
    }
}
