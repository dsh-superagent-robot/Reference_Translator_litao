import SwiftUI
import ARKit
import Vision
import UIKit

// MARK: - AR 检测控制器

enum ARMode: String, CaseIterable, Identifiable {
    case object
    case text

    var id: String { rawValue }

    var title: String {
        switch self {
        case .object: return "物体"
        case .text: return "文本"
        }
    }

    var systemImage: String {
        switch self {
        case .object: return "cube.transparent.fill"
        case .text: return "textformat"
        }
    }

    var hint: String {
        switch self {
        case .object: return "对准一个物体并轻点识别"
        case .text: return "将镜头对准需要翻译的文字"
        }
    }
}

struct ARDetectionResult: Equatable {
    let sourceText: String
    let targetText: String
    let sourceLanguage: AirLanguage
    let targetLanguage: AirLanguage
    let transliteration: String?
}

@MainActor
final class ARDetectionController: NSObject, ObservableObject {
    @Published var mode: ARMode = .text
    @Published var isDetecting = false
    @Published var result: ARDetectionResult?
    @Published var hint: String?
    @Published var errorMessage: String?
    @Published var isSupported = ARWorldTrackingConfiguration.isSupported

    let session = ARSession()
    private weak var arView: ARSCNView?
    private var timer: Timer?
    private var targetLanguage: AirLanguage = AirLanguage.language(for: "zh-Hans") ?? .auto

    func attach(_ view: ARSCNView) {
        arView = view
        view.session = session
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal, .vertical]
        configuration.environmentTexturing = .automatic
        session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        startTimer()
    }

    func setTargetLanguage(_ language: AirLanguage) {
        targetLanguage = language
    }

    func setMode(_ newMode: ARMode) {
        guard mode != newMode else { return }
        mode = newMode
        result = nil
        hint = newMode.hint
        startTimer()
    }

    func restart() {
        result = nil
        hint = mode.hint
        errorMessage = nil
        if isSupported {
            let configuration = ARWorldTrackingConfiguration()
            configuration.planeDetection = [.horizontal, .vertical]
            session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        }
    }

    func clear() {
        result = nil
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        session.pause()
    }

    func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 2.8, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.analyzeCurrentFrame() }
        }
    }

    func analyzeCurrentFrame() {
        guard isSupported, !isDetecting, let arView else { return }
        let snapshot = arView.snapshot()
        guard let cgImage = snapshot.cgImage else { return }
        isDetecting = true
        let mode = self.mode
        let target = targetLanguage
        Task {
            do {
                let candidate: (String, AirLanguage)?
                switch mode {
                case .text:
                    let ocr = try await OCRService.shared.recognize(image: snapshot, language: .auto)
                    if let first = ocr.lines.first(where: { !$0.trimmed.isEmpty }) {
                        candidate = (first, AirLanguage.detect(first) ?? .auto)
                    } else {
                        candidate = nil
                    }
                case .object:
                    let classifications = try await Self.classify(cgImage: cgImage)
                    if let top = classifications.first {
                        let readable = top.replacingOccurrences(of: "_", with: " ")
                        candidate = (readable, AirLanguage.language(for: "en") ?? .auto)
                    } else {
                        candidate = nil
                    }
                }
                guard let candidate else {
                    await MainActor.run {
                        self.isDetecting = false
                        self.hint = mode == .text ? "没有识别到文字，换个角度试试" : "没有识别到物体，靠近一点试试"
                    }
                    return
                }
                var source = candidate.1
                if source.isAuto {
                    source = AirLanguage.detect(candidate.0) ?? (AirLanguage.language(for: "en") ?? .auto)
                }
                var targetResolved = target
                if source.code == target.code {
                    targetResolved = source.code.hasPrefix("zh") ? (AirLanguage.language(for: "en") ?? target) : (AirLanguage.language(for: "zh-Hans") ?? target)
                }
                let output = try await TranslationEngine.shared.translate(text: candidate.0,
                                                                           source: source,
                                                                           target: targetResolved,
                                                                           model: .all[0])
                await MainActor.run {
                    self.result = ARDetectionResult(sourceText: candidate.0,
                                                    targetText: output.targetText,
                                                    sourceLanguage: output.sourceLanguage,
                                                    targetLanguage: output.targetLanguage,
                                                    transliteration: output.transliteration)
                    self.isDetecting = false
                    self.errorMessage = nil
                    self.hint = nil
                }
            } catch {
                await MainActor.run {
                    self.isDetecting = false
                    self.hint = (error as? LocalizedError)?.errorDescription ?? "识别失败，请重试"
                }
            }
        }
    }

    nonisolated private static func classify(cgImage: CGImage) async throws -> [String] {
        try await withCheckedThrowingContinuation { continuation in
            let request = VNClassifyImageRequest { request, error in
                if error != nil {
                    continuation.resume(throwing: error!)
                    return
                }
                let observations = (request.results as? [VNClassificationObservation]) ?? []
                let identifiers = observations
                    .filter { $0.confidence > 0.15 }
                    .prefix(3)
                    .map { $0.identifier }
                continuation.resume(returning: Array(identifiers))
            }
            do {
                try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

extension ARDetectionController: ARSessionDelegate {
    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        Task { @MainActor in
            self.errorMessage = "AR 会话中断：\(error.localizedDescription)"
        }
    }

    nonisolated func sessionWasInterrupted(_ session: ARSession) {
        Task { @MainActor in
            self.hint = "AR 会话已暂停"
        }
    }
}

// MARK: - ARSCNView 包装

struct ARSceneContainer: UIViewRepresentable {
    let controller: ARDetectionController

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.automaticallyUpdatesLighting = true
        view.antialiasingMode = .multisampling2X
        view.backgroundColor = .black
        controller.attach(view)
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}

// MARK: - AR 页面

struct ARTranslationView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var quota: QuotaManager
    @EnvironmentObject private var store: StoreKitService
    @EnvironmentObject private var synthesizer: SpeechSynthesizer

    @StateObject private var controller = ARDetectionController()
    @State private var mode: ARMode = .text
    @State private var showLanguagePicker = false
    @State private var showTargetPicker = false
    @State private var demoResult: ARDetectionResult?
    @State private var showHint = true
    @State private var quotaConsumed = false
    @State private var toast: String?
    @State private var copyMessage: String?

    private var currentResult: ARDetectionResult? {
        controller.isSupported ? controller.result : demoResult
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if controller.isSupported {
                ARSceneContainer(controller: controller)
                    .ignoresSafeArea()
            } else {
                SimulatedARCamera()
                    .ignoresSafeArea()
            }

            LinearGradient(colors: [.black.opacity(0.6), .clear, .clear, .black.opacity(0.7)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                if showHint { hintBubble }
                Spacer()
                if let result = currentResult {
                    detectionCard(result)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .padding(.bottom, 12)
                }
                bottomBar
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .airToast($toast)
        .onAppear {
            AnalyticsService.shared.log("AR_Start")
            showHint = true
            controller.setTargetLanguage(settings.targetLanguage)
            controller.setMode(mode)
        }
        .onDisappear {
            controller.stop()
            AnalyticsService.shared.log("AR_End")
        }
        .onChange(of: mode) { value in
            controller.setMode(value)
            if value == .object { demoResult = demoObjectResult() } else { demoResult = nil }
            AnalyticsService.shared.log("AR_Mode_Changed", ["mode": value.rawValue])
        }
        .onChange(of: controller.result) { result in
            if result != nil { consumeQuotaIfNeeded() }
        }
        .sheet(isPresented: $showLanguagePicker) {
            LanguageSelectionSheet(title: "源语言", selection: Binding(get: { settings.sourceLanguage }, set: { settings.sourceLanguage = $0 }), allowsAuto: true)
        }
        .sheet(isPresented: $showTargetPicker) {
            LanguageSelectionSheet(title: "目标语言", selection: Binding(get: { settings.targetLanguage }, set: {
                settings.targetLanguage = $0
                controller.setTargetLanguage($0)
            }), allowsAuto: false)
        }
    }

    private var topBar: some View {
        VStack(spacing: 12) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭")
                Spacer()
                Button {
                    controller.restart()
                    if !controller.isSupported { demoResult = nil }
                    showHint = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("重新开始 AR")
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)

            HStack(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        showLanguagePicker = true
                    } label: {
                        HStack(spacing: 4) {
                            Text(settings.sourceLanguage.flag).font(.system(size: 13))
                            Text(settings.sourceLanguage.displayName).font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    Button {
                        settings.swapLanguages()
                        controller.setTargetLanguage(settings.targetLanguage)
                        Haptics.selection()
                    } label: {
                        Image(systemName: "arrow.left.arrow.right").font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(theme.brand)
                    }
                    .buttonStyle(.plain)
                    Button {
                        showTargetPicker = true
                    } label: {
                        HStack(spacing: 4) {
                            Text(settings.targetLanguage.flag).font(.system(size: 13))
                            Text(settings.targetLanguage.displayName).font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                Spacer()
            }
            .padding(.horizontal, 18)

            modeSegment
                .frame(width: 272)
                .padding(.top, 2)
        }
    }

    private var modeSegment: some View {
        HStack(spacing: 4) {
            ForEach(ARMode.allCases) { item in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { mode = item }
                    Haptics.selection()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: item.systemImage).font(.system(size: 15, weight: .semibold))
                        Text(item.title).font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(mode == item ? theme.contentLabel : .white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(mode == item ? AnyShapeStyle(Color.white.opacity(0.92)) : AnyShapeStyle(Color.clear))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12)))
    }

    private var hintBubble: some View {
        HStack(spacing: 8) {
            if controller.isDetecting {
                ProgressView().tint(.white).scaleEffect(0.7)
            } else {
                Image(systemName: mode == .object ? "cube.transparent" : "text.viewfinder")
                    .font(.system(size: 12, weight: .semibold))
            }
            Text(controller.hint ?? mode.hint)
                .font(.system(size: 11, weight: .medium))
            Button {
                withAnimation { showHint = false }
            } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold))
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.top, 12)
    }

    private func detectionCard(_ result: ARDetectionResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 5) {
                    Text(result.targetLanguage.flag)
                    Text(result.targetLanguage.displayName)
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(theme.contentSecondary)
                Spacer()
                Button {
                    synthesizer.speak(text: result.targetText, language: result.targetLanguage)
                } label: {
                    Image(systemName: "speaker.wave.2.fill").font(.system(size: 13)).foregroundStyle(theme.brand)
                }
                .buttonStyle(.plain)
                Button {
                    if controller.isSupported { controller.clear() } else { demoResult = nil }
                    showHint = true
                } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(theme.contentSecondary)
                }
                .buttonStyle(.plain)
            }
            Text(result.sourceText)
                .font(.system(size: 11))
                .foregroundStyle(theme.contentSecondary)
                .lineLimit(2)
            Text(result.targetText)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(theme.contentLabel)
                .fixedSize(horizontal: false, vertical: true)
            if let transliteration = result.transliteration, !transliteration.isBlank {
                Text(transliteration).font(.system(size: 11)).foregroundStyle(theme.contentTertiary)
            }
            HStack {
                Text("轻点关闭 · 长按复制")
                    .font(.system(size: 9))
                    .foregroundStyle(theme.contentTertiary)
                Spacer()
                if !store.isPro {
                    Text("剩余 \(quota.remaining(.ar)) 次")
                        .font(.system(size: 9))
                        .foregroundStyle(theme.contentTertiary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: 330)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture {
            if controller.isSupported { controller.clear() } else { demoResult = nil }
        }
        .onLongPressGesture {
            UIPasteboard.general.string = result.targetText
            toast = "已复制译文"
            Haptics.light()
        }
    }

    private var bottomBar: some View {
        HStack {
            Button {
                if controller.isSupported { controller.analyzeCurrentFrame() } else { simulateDetection() }
            } label: {
                ZStack {
                    Circle().fill(.white).frame(width: 66, height: 66)
                    Image(systemName: "viewfinder")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(theme.brand)
                    if controller.isDetecting {
                        ProgressView().tint(theme.brand)
                    }
                }
                .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("识别")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    private func simulateDetection() {
        if !consumeQuotaIfNeeded() { return }
        controller.isDetecting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            controller.isDetecting = false
            if mode == .text {
                let candidates: [(String, String, AirLanguage)] = [
                    ("Welcome to the city", "欢迎来到这座城市", AirLanguage.language(for: "en") ?? .auto),
                    ("CAFÉ · OPEN DAILY", "咖啡馆 · 每日营业", AirLanguage.language(for: "en") ?? .auto),
                    ("你好，很高兴见到你", "Hello, nice to meet you", AirLanguage.language(for: "zh-Hans") ?? .auto)
                ]
                let pick = candidates.randomElement() ?? candidates[0]
                demoResult = ARDetectionResult(sourceText: pick.0,
                                               targetText: pick.1,
                                               sourceLanguage: pick.2,
                                               targetLanguage: settings.targetLanguage,
                                               transliteration: settings.targetLanguage.code.hasPrefix("zh") ? "ni hao" : nil)
            } else {
                demoResult = demoObjectResult()
            }
            showHint = false
            Haptics.success()
        }
    }

    private func demoObjectResult() -> ARDetectionResult {
        ARDetectionResult(sourceText: "coffee cup",
                          targetText: settings.targetLanguage.code.hasPrefix("zh") ? "咖啡杯" : "coffee cup",
                          sourceLanguage: AirLanguage.language(for: "en") ?? .auto,
                          targetLanguage: settings.targetLanguage,
                          transliteration: nil)
    }

    @discardableResult
    private func consumeQuotaIfNeeded() -> Bool {
        if quotaConsumed || store.isPro { return true }
        guard quota.isAvailable(.ar) else {
            appState.showPaywall(PaywallContext(source: .quota, featureTitle: "AR 实时翻译"))
            return false
        }
        quota.consume(.ar)
        quotaConsumed = true
        return true
    }
}

// MARK: - 模拟取景

struct SimulatedARCamera: View {
    @EnvironmentObject private var theme: ThemeManager

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "102A43"), Color(hex: "1B3A57"), Color(hex: "0B1F31")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)

            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(hex: "E8DCC8").opacity(0.9))
                    .frame(width: w * 0.55, height: h * 0.18)
                    .overlay(
                        VStack(alignment: .leading, spacing: 5) {
                            Text("CITY CAFÉ").font(.system(size: 18, weight: .bold)).foregroundStyle(Color(hex: "2A2118"))
                            Text("OPEN DAILY · 8:00 – 20:00").font(.system(size: 8)).foregroundStyle(Color(hex: "5A4A3A"))
                        }
                        .padding(10)
                    )
                    .position(x: w * 0.5, y: h * 0.34)

                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(hex: "1F3B2C").opacity(0.85))
                    .frame(width: w * 0.34, height: h * 0.22)
                    .overlay(
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(Color(hex: "D9B382"))
                    )
                    .position(x: w * 0.24, y: h * 0.56)

                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color(hex: "5AC8FA").opacity(0.65), lineWidth: 1.5)
                    .frame(width: w * 0.5, height: h * 0.10)
                    .position(x: w * 0.56, y: h * 0.24)

                Text("模拟 AR 取景")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .position(x: w * 0.5, y: h * 0.72)
            }
        }
    }
}
