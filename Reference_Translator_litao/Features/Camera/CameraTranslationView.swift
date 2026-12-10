import SwiftUI
import PhotosUI
import UIKit

// MARK: - 相机取景

struct CameraTranslationView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var network: NetworkMonitor
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var camera = CameraController()
    @State private var cropImage: IdentifiableImage?
    @State private var resultImage: IdentifiableImage?
    @State private var photoItem: PhotosPickerItem?
    @State private var toast: String?
    @State private var showPhotoPicker = false
    @State private var showInterruption = false
    @State private var isCapturing = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.ignoresSafeArea()
                if camera.state == .ready {
                    CameraPreviewView(session: camera.session)
                        .ignoresSafeArea()
                } else {
                    noCameraBackground
                }

                LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.7)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar(safeTop: proxy.safeAreaInsets.top)
                    Spacer()
                    if camera.state == .ready, !showInterruption {
                        framingGuide
                    }
                    Spacer()
                    bottomBar
                }
                .padding(.bottom, 8)

                if camera.state == .accessDenied {
                    permissionOverlay
                }

                if showInterruption || scenePhase != .active {
                    interruptionOverlay
                }
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .airToast($toast)
        .onAppear {
            AnalyticsService.shared.log("Camera_Start")
            Task { await camera.prepare() }
        }
        .onDisappear {
            camera.stop()
            AnalyticsService.shared.log("Camera_End")
        }
        .onChange(of: scenePhase) { phase in
            showInterruption = phase != .active
            if phase == .active, camera.state == .ready {
                camera.start()
            } else {
                camera.stop()
            }
        }
        .onChange(of: photoItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    await MainActor.run {
                        cropImage = IdentifiableImage(image: image.fixedOrientation())
                    }
                } else {
                    await MainActor.run { toast = "无法读取所选图片" }
                }
                await MainActor.run { photoItem = nil }
            }
        }
        .fullScreenCover(item: $cropImage) { item in
            CropView(image: item.image) { cropped in
                cropImage = nil
                resultImage = IdentifiableImage(image: cropped)
            }
        }
        .sheet(item: $resultImage) { item in
            CameraResultView(image: item.image)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .cameraSheetCornerRadius(34)
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
    }

    private func topBar(safeTop: CGFloat) -> some View {
        HStack(spacing: 14) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")

            Spacer()

            if camera.state == .ready {
                Button {
                    camera.cycleFlash()
                } label: {
                    Image(systemName: camera.flashSystemImage)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(camera.flashTitle)

                Button {
                    camera.flipCamera()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("切换摄像头")
            }

            Button {
                appState.open(.ar)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arkit").font(.system(size: 13, weight: .semibold))
                    Text("AR").font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .frame(height: 40)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("AR 实时翻译")
        }
        .padding(.horizontal, 18)
        .padding(.top, safeTop > 0 ? safeTop + 4 : 18)
    }

    private var framingGuide: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "viewfinder")
                Text("将文字放入取景框")
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.white.opacity(0.8))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 18) {
            HStack {
                Button {
                    showPhotoPicker = true
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "photo.on.rectangle").font(.system(size: 19, weight: .semibold))
                        Text("相册").font(.system(size: 9))
                    }
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 56)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)

                Spacer()

                shutterButton

                Spacer()

                VStack(spacing: 4) {
                    Image(systemName: settings.sourceLanguage.isAuto ? "globe" : "character.bubble")
                        .font(.system(size: 19, weight: .semibold))
                    Text(settings.sourceLanguage.displayName)
                        .font(.system(size: 9))
                        .lineLimit(1)
                }
                .foregroundStyle(.white)
                .frame(width: 62, height: 56)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.horizontal, 28)

            Text("拍摄或选择图片后，调整四角并点击翻译")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(.bottom, 12)
    }

    private var shutterButton: some View {
        Button {
            guard !isCapturing else { return }
            isCapturing = true
            Haptics.medium()
            if camera.state == .ready {
                camera.capturePhoto { image in
                    Task { @MainActor in
                        isCapturing = false
                        if let image {
                            cropImage = IdentifiableImage(image: image)
                        } else {
                            toast = "拍摄失败，请重试或从相册导入"
                        }
                    }
                }
            } else {
                isCapturing = false
                showPhotoPicker = true
            }
        } label: {
            ZStack {
                Circle().strokeBorder(.white.opacity(0.75), lineWidth: 3).frame(width: 78, height: 78)
                Circle().fill(.white).frame(width: 64, height: 64)
                if isCapturing {
                    ProgressView().tint(.black)
                }
            }
            .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("拍摄")
    }

    private var noCameraBackground: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "07131F"), Color(hex: "0A2D4D"), Color(hex: "061A2E")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle()
                .fill(theme.brand.opacity(0.14))
                .frame(width: 260, height: 260)
                .blur(radius: 30)
            VStack(spacing: 12) {
                Image(systemName: "camera.metering.unknown")
                    .font(.system(size: 42, weight: .light))
                    .foregroundStyle(.white.opacity(0.7))
                Text("相机预览")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                Text("模拟器或当前设备没有可用相机。\n可以从相册导入图片体验拍照翻译。")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                Button {
                    showPhotoPicker = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle").font(.system(size: 13, weight: .semibold))
                        Text("从相册导入").font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(theme.brand, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var permissionOverlay: some View {
        ZStack {
            Color.black.opacity(0.8).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(theme.brand)
                Text("需要相机权限")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                Text("用于拍摄需要翻译的文字或画面。你可以在系统设置中开启，也可以直接从相册选择图片。")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                Button("前往设置") { camera.openSettings() }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(theme.brand, in: Capsule())
                Button("从相册选择") { showPhotoPicker = true }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.brand)
                Button("返回") { dismiss() }
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(28)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .padding(.horizontal, 32)
        }
    }

    private var unavailableOverlay: some View {
        VStack(spacing: 9) {
            Image(systemName: "camera.fill")
                .font(.system(size: 44, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
            Text("相机不可用")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
            Text("当前设备没有可用的后置相机，可以从相册导入图片。")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.center)
            Button("从相册选择") { showPhotoPicker = true }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(theme.brand, in: Capsule())
                .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.55).ignoresSafeArea())
    }

    private var interruptionOverlay: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 9) {
                Image(systemName: "rectangle.expand.vertical")
                    .font(.system(size: 44, weight: .medium))
                    .foregroundStyle(theme.brand)
                Text("需要全屏使用")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                Text("请将应用展开至全屏以使用相机")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(.horizontal, 48)
        }
        .ignoresSafeArea()
    }
}

// MARK: - 裁剪

struct CropView: View {
    let image: UIImage
    var onCrop: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore

    @State private var quad: [CGPoint] = [
        CGPoint(x: 0.10, y: 0.12),
        CGPoint(x: 0.90, y: 0.12),
        CGPoint(x: 0.90, y: 0.88),
        CGPoint(x: 0.10, y: 0.88)
    ]
    @State private var isProcessing = false
    @State private var toast: String?
    @State private var showSourcePicker = false
    @State private var showTargetPicker = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 0) {
                    languageBar
                    GeometryReader { imageProxy in
                        let imageRect = aspectFitRect(imageSize: image.size, in: imageProxy.size)
                        ZStack {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(width: imageProxy.size.width, height: imageProxy.size.height)
                            QuadOverlay(imageRect: imageRect, points: $quad)
                                .frame(width: imageProxy.size.width, height: imageProxy.size.height)
                            if isProcessing {
                                ProgressView()
                                    .tint(.white)
                                    .scaleEffect(1.3)
                            }
                        }
                    }
                    bottomBar
                }
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .airToast($toast)
        .sheet(isPresented: $showSourcePicker) {
            LanguageSelectionSheet(title: "源语言", selection: Binding(get: { settings.sourceLanguage }, set: { settings.sourceLanguage = $0 }), allowsAuto: true)
        }
        .sheet(isPresented: $showTargetPicker) {
            LanguageSelectionSheet(title: "目标语言", selection: Binding(get: { settings.targetLanguage }, set: { settings.targetLanguage = $0 }), allowsAuto: false)
        }
    }

    private var languageBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            Spacer()
            HStack(spacing: 10) {
                Button {
                    showSourcePicker = true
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
                    Haptics.selection()
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 11, weight: .semibold))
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
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.ultraThinMaterial, in: Capsule())
            Spacer()
            Color.clear.frame(width: 38, height: 38)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 6)
    }

    private var bottomBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.backward").font(.system(size: 12, weight: .bold))
                    Text("返回").font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                cropAndFinish()
            } label: {
                HStack(spacing: 6) {
                    if isProcessing { ProgressView().tint(.white).scaleEffect(0.8) }
                    Text("翻译").font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 30)
                .padding(.vertical, 13)
                .background(Color(hex: "0088FF"), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isProcessing)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 18)
        .padding(.top, 8)
    }

    private func cropAndFinish() {
        isProcessing = true
        let cropped = OCRService.shared.crop(image: image, normalizedQuad: quad)
        isProcessing = false
        Haptics.success()
        onCrop(cropped)
        dismiss()
    }

    private func aspectFitRect(imageSize: CGSize, in container: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, container.width > 0, container.height > 0 else { return .zero }
        let ratio = min(container.width / imageSize.width, container.height / imageSize.height)
        let size = CGSize(width: imageSize.width * ratio, height: imageSize.height * ratio)
        return CGRect(x: (container.width - size.width) / 2,
                      y: (container.height - size.height) / 2,
                      width: size.width,
                      height: size.height)
    }
}

// MARK: - 四边形

struct QuadOverlay: View {
    let imageRect: CGRect
    @Binding var points: [CGPoint]

    var body: some View {
        ZStack {
            Path { path in
                guard points.count == 4 else { return }
                let converted = points.map { convert($0) }
                path.move(to: converted[0])
                for point in converted.dropFirst() { path.addLine(to: point) }
                path.closeSubpath()
            }
            .fill(Color.white.opacity(0.04))

            Path { path in
                guard points.count == 4 else { return }
                let converted = points.map { convert($0) }
                path.move(to: converted[0])
                for point in converted.dropFirst() { path.addLine(to: point) }
                path.closeSubpath()
            }
            .stroke(Color(hex: "0088FF"), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            ForEach(0..<4, id: \.self) { index in
                let position = convert(points[index])
                ZStack {
                    Circle().fill(.white).frame(width: 22, height: 22)
                    Circle().fill(Color(hex: "0088FF")).frame(width: 12, height: 12)
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .position(position)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            guard imageRect.width > 0, imageRect.height > 0 else { return }
                            let x = (value.location.x - imageRect.minX) / imageRect.width
                            let y = (value.location.y - imageRect.minY) / imageRect.height
                            points[index] = CGPoint(x: min(max(x, 0.02), 0.98), y: min(max(y, 0.02), 0.98))
                        }
                )
            }

            Circle()
                .stroke(Color(hex: "0088FF").opacity(0.7), lineWidth: 1)
                .frame(width: 18, height: 18)
                .position(center)
        }
        .accessibilityLabel("裁剪四角")
    }

    private var center: CGPoint {
        guard points.count == 4 else { return .zero }
        let converted = points.map { convert($0) }
        let x = converted.map(\.x).reduce(0, +) / 4
        let y = converted.map(\.y).reduce(0, +) / 4
        return CGPoint(x: x, y: y)
    }

    private func convert(_ point: CGPoint) -> CGPoint {
        CGPoint(x: imageRect.minX + point.x * imageRect.width,
                y: imageRect.minY + point.y * imageRect.height)
    }
}

// MARK: - 相机结果

struct CameraResultView: View {
    let image: UIImage

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var theme: ThemeManager
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var history: HistoryStore
    @EnvironmentObject private var synthesizer: SpeechSynthesizer
    @EnvironmentObject private var appState: AppState

    @State private var recognizedText = ""
    @State private var output: TranslationOutput?
    @State private var sourceLanguage: AirLanguage = .auto
    @State private var targetLanguage: AirLanguage = AirLanguage.language(for: "zh-Hans") ?? .auto
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var didSave = false

    var body: some View {
        ZStack {
            Color.clear.background(.ultraThinMaterial)
            LinearGradient(colors: [Color(hex: "0B1B2B").opacity(0.96), Color(hex: "0D2034").opacity(0.96)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 12) {
                HStack {
                    HStack(spacing: 6) {
                        Text(targetLanguage.flag).font(.system(size: 16))
                        Text("\(sourceLanguage.displayName) → \(targetLanguage.displayName)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Button {
                        if let output {
                            if synthesizer.isSpeaking { synthesizer.stop() }
                            else { synthesizer.speak(text: output.targetText, language: targetLanguage) }
                        }
                    } label: {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 25))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("朗读译文")
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.15), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭")
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        if isLoading {
                            VStack(spacing: 12) {
                                ProgressView().tint(.white)
                                Text("正在识别并翻译…")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 30)
                        } else if let output {
                            Text(output.targetText)
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                            if let transliteration = output.transliteration, !transliteration.isBlank {
                                Text(transliteration)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            HStack(spacing: 10) {
                                Button("复制") {
                                    UIPasteboard.general.string = output.targetText
                                    Haptics.light()
                                }
                                Button("分享") {
                                    shareText = "\(output.sourceText)\n\n\(output.targetText)\n\n\(sourceLanguage.displayName) → \(targetLanguage.displayName)"
                                    showShare = true
                                }
                                Button("查看完整结果") {
                                    settings.sourceLanguageCode = output.sourceLanguage.code
                                    settings.targetLanguageCode = output.targetLanguage.code
                                    if let record = history.records.first(where: { $0.sourceText == output.sourceText && $0.targetText == output.targetText }) {
                                        dismiss()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                            appState.open(.expandedTranslation(record.id))
                                        }
                                    }
                                }
                                Spacer()
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                            .padding(.top, 4)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("识别到的原文").font(.system(size: 10, weight: .semibold)).foregroundStyle(.white.opacity(0.4))
                                Text(output.sourceText).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6))
                            }
                            .padding(.top, 10)
                        } else if let errorMessage {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(errorMessage)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.white.opacity(0.8))
                                Button("重试") { Task { await recognizeAndTranslate() } }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(theme.brand)
                            }
                            .padding(.top, 16)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
                .onTapGesture { dismiss() }
            }
        }
        .airToast($toast)
        .airSheetShare($showShare, items: [shareText])
        .onAppear {
            Task { await recognizeAndTranslate() }
        }
    }

    @State private var toast: String?
    @State private var shareText = ""
    @State private var showShare = false

    private func recognizeAndTranslate() async {
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }
        do {
            let ocr = try await OCRService.shared.recognize(image: image, language: settings.sourceLanguage)
            let text = ocr.text
            let detected = AirLanguage.detect(text) ?? (settings.sourceLanguage.isAuto ? (AirLanguage.language(for: "en") ?? .auto) : settings.sourceLanguage)
            var target = settings.targetLanguage
            if target.code == detected.code {
                target = detected.code.hasPrefix("zh") ? (AirLanguage.language(for: "en") ?? target) : (AirLanguage.language(for: "zh-Hans") ?? target)
            }
            let output = try await TranslationEngine.shared.translate(text: text,
                                                                       source: detected,
                                                                       target: target,
                                                                       model: .all[0])
            await MainActor.run {
                recognizedText = text
                sourceLanguage = output.sourceLanguage
                targetLanguage = output.targetLanguage
                self.output = output
                isLoading = false
                if !didSave {
                    history.add(sourceText: output.sourceText,
                                targetText: output.targetText,
                                sourceLanguageCode: output.sourceLanguage.code,
                                targetLanguageCode: output.targetLanguage.code,
                                targetTransliteration: output.transliteration,
                                source: "camera",
                                category: "camera")
                    didSave = true
                }
                Haptics.success()
            }
        } catch {
            await MainActor.run {
                isLoading = false
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "识别失败，请重试。"
                Haptics.error()
            }
        }
    }
}

// MARK: - 辅助

extension View {
    @ViewBuilder
    func cameraSheetCornerRadius(_ radius: CGFloat) -> some View {
        if #available(iOS 16.4, *) {
            self.presentationCornerRadius(radius)
        } else {
            self
        }
    }

    @ViewBuilder
    func airSheetShare(_ isPresented: Binding<Bool>, items: [Any]) -> some View {
        self.sheet(isPresented: isPresented) {
            ShareSheet(items: items)
        }
    }
}
