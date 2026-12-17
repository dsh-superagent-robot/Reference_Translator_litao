// Architecture: ModelViewUpdate
// Layer: Data
import Foundation
import AVFoundation

@MainActor
final class RTTTSService: NSObject, ObservableObject {
    static let rtShared = RTTTSService()

    @Published private(set) var rtIsSpeaking = false
    private let rtSynthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        rtSynthesizer.delegate = self
    }

    func rtSpeak(_ rtText: String, rtLanguageCode: String) {
        let rtString = rtText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rtString.isEmpty, rtLanguageCode != RTLanguageCatalog.rtAutoCode else { return }
        if rtSynthesizer.isSpeaking {
            rtSynthesizer.stopSpeaking(at: .immediate)
        }
        let rtUtterance = AVSpeechUtterance(string: rtString)
        rtUtterance.voice = AVSpeechSynthesisVoice(language: Self.rtVoiceCode(rtLanguageCode))
        rtUtterance.rate = AVSpeechUtteranceDefaultSpeechRate
        rtIsSpeaking = true
        rtSynthesizer.speak(rtUtterance)
    }

    func rtStop() {
        rtSynthesizer.stopSpeaking(at: .immediate)
        rtIsSpeaking = false
    }

    private static func rtVoiceCode(_ rtCode: String) -> String {
        switch rtCode {
        case "zh": "zh-CN"
        case "zh-Hant": "zh-TW"
        case "en": "en-US"
        case "ja": "ja-JP"
        case "ko": "ko-KR"
        case "fr": "fr-FR"
        case "de": "de-DE"
        case "es": "es-ES"
        case "ru": "ru-RU"
        case "ar": "ar-SA"
        case "pt": "pt-BR"
        case "it": "it-IT"
        case "nl": "nl-NL"
        case "pl": "pl-PL"
        case "da": "da-DK"
        case "fi": "fi-FI"
        case "cs": "cs-CZ"
        case "ro": "ro-RO"
        case "ms": "ms-MY"
        case "th": "th-TH"
        case "nb": "nb-NO"
        case "sv": "sv-SE"
        case "vi": "vi-VN"
        case "hi": "hi-IN"
        case "id": "id-ID"
        case "tr": "tr-TR"
        case "el": "el-GR"
        case "hu": "hu-HU"
        case "hr": "hr-HR"
        case "uk": "uk-UA"
        case "he": "he-IL"
        default: rtCode
        }
    }
}

extension RTTTSService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.rtIsSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.rtIsSpeaking = false }
    }
}
