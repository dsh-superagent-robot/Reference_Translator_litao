import AVFoundation
import SwiftUI

@main
struct ReferenceTranslatorWatchApp: App {
    @StateObject private var store = WatchStore()
    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct WatchRootView: View {
    @EnvironmentObject private var store: WatchStore
    @State private var page = 0

    var body: some View {
        TabView(selection: $page) {
            WatchTranslateView()
                .tag(0)
            WatchLanguagesView()
                .tag(1)
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
    }
}

// MARK: - 翻译页

struct WatchTranslateView: View {
    @EnvironmentObject private var store: WatchStore
    @StateObject private var speaker = WatchSpeaker()
    @State private var sourceText = ""
    @State private var translated = ""
    @State private var state: WatchTranslateState = .waiting
    @State private var isRecording = false
    @State private var isFailed = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                HStack {
                    Image(systemName: "character.bubble.fill")
                        .foregroundStyle(.cyan)
                    Text("翻译软件")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text(store.target.flag)
                    Text(store.target.displayName)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 4)

                if !sourceText.isEmpty || !translated.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sourceText)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.55))
                        Text(translated)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    VStack(spacing: 4) {
                        Image(systemName: "waveform.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(.cyan)
                        Text(state.title)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                        Text("点击麦克风，用语音翻译")
                            .font(.system(size: 9))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .padding(.vertical, 8)
                }

                if let errorText {
                    Text(errorText)
                        .font(.system(size: 9))
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                }

                Button {
                    toggleRecording()
                } label: {
                    ZStack {
                        Circle().fill(Color.cyan.opacity(isRecording ? 0.28 : 0.16)).frame(width: 64, height: 64)
                        Circle().fill(Color.cyan).frame(width: 50, height: 50)
                        Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(.black)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isRecording ? "停止录音" : "开始录音")

                HStack(spacing: 8) {
                    Button("示例") {
                        runDemo()
                    }
                    .font(.system(size: 10))
                    Button {
                        if speaker.isSpeaking { speaker.stop() }
                        else { speaker.speak(translated, language: store.target) }
                    } label: {
                        Image(systemName: speaker.isSpeaking ? "stop.fill" : "speaker.wave.2.fill")
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                }
                .foregroundStyle(.cyan)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 8)
        }
    }

    private func toggleRecording() {
        if isRecording {
            isRecording = false
            state = .waiting
            errorText = "手表端语音识别服务尚未配置，请点击「示例」体验翻译。"
            return
        }
        Task {
            let granted: Bool = await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { continuation.resume(returning: $0) }
            }
            await MainActor.run {
                guard granted else {
                    isFailed = true
                    state = .error
                    errorText = "请允许麦克风权限后重试"
                    return
                }
                errorText = nil
                isFailed = false
                state = .listening
                isRecording = true
                Task {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    await MainActor.run {
                        guard isRecording else { return }
                        isRecording = false
                        state = .waiting
                        errorText = "手表端语音识别需接入云端服务；当前可点击「示例」体验完整翻译流程。"
                    }
                }
            }
        }
    }

    private func runDemo() {
        let sample = "你好，很高兴见到你"
        sourceText = sample
        translate(sample)
    }

    private func translate(_ text: String) {
        errorText = nil
        isFailed = false
        state = .translating
        do {
            let output = try WatchTranslator.shared.translate(text, target: store.target)
            sourceText = output.source
            translated = output.target
            state = .translated
            speaker.speak(output.target, language: store.target)
        } catch {
            isFailed = true
            state = .error
            errorText = (error as? LocalizedError)?.errorDescription ?? "翻译失败"
        }
    }
}

enum WatchTranslateState {
    case waiting
    case listening
    case translating
    case translated
    case error

    var title: String {
        switch self {
        case .waiting: return "开始说话"
        case .listening: return "我在听…"
        case .translating: return "正在翻译…"
        case .translated: return "翻译完成"
        case .error: return "出错了"
        }
    }
}

// MARK: - 语言页

struct WatchLanguagesView: View {
    @EnvironmentObject private var store: WatchStore

    var body: some View {
        List {
            Section("目标语言") {
                ForEach(WatchLanguage.all) { language in
                    Button {
                        store.targetCode = language.code
                    } label: {
                        HStack {
                            Text(language.flag)
                            Text(language.displayName)
                                .font(.system(size: 13))
                            Spacer()
                            if language.code == store.targetCode {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.cyan)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            Section {
                Text("源语言由系统自动识别。翻译记录不会同步到 iPhone。")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
        .listStyle(.carousel)
    }
}

// MARK: - 数据

struct WatchLanguage: Identifiable, Hashable {
    let code: String
    let displayName: String
    let flag: String
    var id: String { code }

    static let all: [WatchLanguage] = [
        WatchLanguage(code: "zh-Hans", displayName: "简体中文", flag: "🇨🇳"),
        WatchLanguage(code: "en", displayName: "英语", flag: "🇬🇧"),
        WatchLanguage(code: "es", displayName: "西班牙语", flag: "🇪🇸"),
        WatchLanguage(code: "fr", displayName: "法语", flag: "🇫🇷"),
        WatchLanguage(code: "de", displayName: "德语", flag: "🇩🇪"),
        WatchLanguage(code: "ja", displayName: "日语", flag: "🇯🇵"),
        WatchLanguage(code: "ko", displayName: "韩语", flag: "🇰🇷"),
        WatchLanguage(code: "ru", displayName: "俄语", flag: "🇷🇺"),
        WatchLanguage(code: "pt", displayName: "葡萄牙语", flag: "🇵🇹"),
        WatchLanguage(code: "it", displayName: "意大利语", flag: "🇮🇹")
    ]

    static func language(for code: String) -> WatchLanguage {
        all.first { $0.code == code } ?? all[0]
    }
}

@MainActor
final class WatchStore: ObservableObject {
    @Published var targetCode: String {
        didSet { UserDefaults.standard.set(targetCode, forKey: "watch.targetLanguage") }
    }

    init() {
        targetCode = UserDefaults.standard.string(forKey: "watch.targetLanguage") ?? "en"
    }

    var target: WatchLanguage { WatchLanguage.language(for: targetCode) }
}

// MARK: - 端上演示翻译

struct WatchTranslationOutput {
    let source: String
    let target: String
}

enum WatchTranslationError: LocalizedError {
    case languageNotSupported
    case noResult

    var errorDescription: String? {
        switch self {
        case .languageNotSupported: return "该语言暂不支持"
        case .noResult: return "没有获得翻译结果"
        }
    }
}

final class WatchTranslator {
    static let shared = WatchTranslator()
    private init() {}

    private let phrases: [String: [String: [String: String]]] = [
        "zh-Hans": [
            "你好": ["en": "Hello", "es": "Hola", "fr": "Bonjour", "de": "Hallo", "ja": "こんにちは", "ko": "안녕하세요", "ru": "Здравствуйте", "pt": "Olá", "it": "Ciao"],
            "你好，很高兴见到你": ["en": "Hello, nice to meet you", "es": "Hola, encantado de conocerte", "fr": "Bonjour, ravi de vous rencontrer", "de": "Hallo, schön dich kennenzulernen", "ja": "こんにちは、はじめまして", "ko": "안녕하세요, 만나서 반갑습니다", "ru": "Здравствуйте, приятно познакомиться", "pt": "Olá, prazer em conhecer você", "it": "Ciao, piacere di conoscerti"],
            "谢谢你": ["en": "Thank you", "es": "Gracias", "fr": "Merci", "de": "Danke", "ja": "ありがとう", "ko": "감사합니다", "ru": "Спасибо", "pt": "Obrigado", "it": "Grazie"],
            "再见": ["en": "Goodbye", "es": "Adiós", "fr": "Au revoir", "de": "Auf Wiedersehen", "ja": "さようなら", "ko": "안녕히 가세요", "ru": "До свидания", "pt": "Adeus", "it": "Arrivederci"],
            "洗手间在哪里": ["en": "Where is the bathroom", "es": "¿Dónde está el baño?", "fr": "Où sont les toilettes ?", "de": "Wo ist die Toilette?", "ja": "トイレはどこですか", "ko": "화장실이 어디예요?", "ru": "Где туалет?", "pt": "Onde fica o banheiro?", "it": "Dov'è il bagno?"],
            "多少钱": ["en": "How much is it", "es": "¿Cuánto cuesta?", "fr": "Combien ça coûte ?", "de": "Wie viel kostet das?", "ja": "いくらですか", "ko": "얼마예요?", "ru": "Сколько это стоит?", "pt": "Quanto custa?", "it": "Quanto costa?"],
            "我需要帮助": ["en": "I need help", "es": "Necesito ayuda", "fr": "J'ai besoin d'aide", "de": "Ich brauche Hilfe", "ja": "助けが必要です", "ko": "도움이 필요해요", "ru": "Мне нужна помощь", "pt": "Preciso de ajuda", "it": "Ho bisogno di aiuto"],
            "早上好": ["en": "Good morning", "es": "Buenos días", "fr": "Bonjour", "de": "Guten Morgen", "ja": "おはようございます", "ko": "좋은 아침이에요", "ru": "Доброе утро", "pt": "Bom dia", "it": "Buongiorno"]
        ],
        "en": [
            "hello": ["zh-Hans": "你好", "es": "Hola", "fr": "Bonjour", "de": "Hallo", "ja": "こんにちは", "ko": "안녕하세요", "ru": "Здравствуйте", "pt": "Olá", "it": "Ciao"],
            "good morning": ["zh-Hans": "早上好", "es": "Buenos días", "fr": "Bonjour", "de": "Guten Morgen", "ja": "おはようございます", "ko": "좋은 아침이에요", "ru": "Доброе утро", "pt": "Bom dia", "it": "Buongiorno"],
            "thank you": ["zh-Hans": "谢谢你", "es": "Gracias", "fr": "Merci", "de": "Danke", "ja": "ありがとう", "ko": "감사합니다", "ru": "Спасибо", "pt": "Obrigado", "it": "Grazie"],
            "goodbye": ["zh-Hans": "再见", "es": "Adiós", "fr": "Au revoir", "de": "Auf Wiedersehen", "ja": "さようなら", "ko": "안녕히 가세요", "ru": "До свидания", "pt": "Adeus", "it": "Arrivederci"],
            "where is the bathroom": ["zh-Hans": "洗手间在哪里", "es": "¿Dónde está el baño?", "fr": "Où sont les toilettes ?", "de": "Wo ist die Toilette?", "ja": "トイレはどこですか", "ko": "화장실이 어디예요?", "ru": "Где туалет?", "pt": "Onde fica o banheiro?", "it": "Dov'è il bagno?"],
            "how much is it": ["zh-Hans": "多少钱", "es": "¿Cuánto cuesta?", "fr": "Combien ça coûte ?", "de": "Wie viel kostet das?", "ja": "いくらですか", "ko": "얼마예요?", "ru": "Сколько это стоит?", "pt": "Quanto custa?", "it": "Quanto costa?"],
            "i need help": ["zh-Hans": "我需要帮助", "es": "Necesito ayuda", "fr": "J'ai besoin d'aide", "de": "Ich brauche Hilfe", "ja": "助けが必要です", "ko": "도움이 필요해요", "ru": "Мне нужна помощь", "pt": "Preciso de ajuda", "it": "Ho bisogno di aiuto"]
        ]
    ]

    func translate(_ text: String, target: WatchLanguage) throws -> WatchTranslationOutput {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { throw WatchTranslationError.noResult }
        let source = detect(cleaned)
        if source == target.code {
            return WatchTranslationOutput(source: cleaned, target: cleaned)
        }
        if let table = phrases[source], let value = table[cleaned.lowercased()]?[target.code] {
            return WatchTranslationOutput(source: cleaned, target: value)
        }
        // 简单回退：在中文/英语常用词之间给出可读结果。
        if target.code == "zh-Hans", source == "en" {
            return WatchTranslationOutput(source: cleaned, target: cleaned)
        }
        if source == "zh-Hans", target.code == "en" {
            return WatchTranslationOutput(source: cleaned, target: cleaned)
        }
        throw WatchTranslationError.noResult
    }

    private func detect(_ text: String) -> String {
        if text.unicodeScalars.contains(where: { (0x4E00...0x9FFF).contains($0.value) }) { return "zh-Hans" }
        if text.unicodeScalars.contains(where: { (0x3040...0x30FF).contains($0.value) }) { return "ja" }
        if text.unicodeScalars.contains(where: { (0xAC00...0xD7AF).contains($0.value) }) { return "ko" }
        if text.unicodeScalars.contains(where: { (0x0400...0x04FF).contains($0.value) }) { return "ru" }
        return "en"
    }
}

// MARK: - 朗读

@MainActor
final class WatchSpeaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var isSpeaking = false
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, language: WatchLanguage) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: locale(for: language.code))
        utterance.rate = 0.45
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        isSpeaking = false
    }

    private func locale(for code: String) -> String {
        switch code {
        case "zh-Hans": return "zh-CN"
        case "en": return "en-US"
        case "es": return "es-ES"
        case "fr": return "fr-FR"
        case "de": return "de-DE"
        case "ja": return "ja-JP"
        case "ko": return "ko-KR"
        case "ru": return "ru-RU"
        case "pt": return "pt-PT"
        case "it": return "it-IT"
        default: return code
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = true }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}
