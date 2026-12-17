// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import AVFoundation
import UIKit
import PhotosUI

private struct RTCapturedImage: Identifiable {
    let id = UUID()
    let rtData: Data
}

enum RTCameraAccess: Equatable {
    case rtNotDetermined
    case rtAuthorized
    case rtDenied
    case rtUnavailable
}

@MainActor
final class RTCameraController: ObservableObject {
    @Published private(set) var rtAccess: RTCameraAccess = .rtNotDetermined
    @Published private(set) var rtIsReady = false
    @Published private(set) var rtFlashIndex = 0
    @Published private(set) var rtQualityIndex = 2
    @Published private(set) var rtPosition: AVCaptureDevice.Position = .back

    let rtPipeline = RTCameraPipeline()
    var rtOnPhoto: (@MainActor (Data) -> Void)?

    private var rtStarted = false

    var rtFlashTitle: String {
        switch rtFlashIndex {
        case 1: "闪光灯开"
        case 2: "自动闪光"
        default: "闪光灯关"
        }
    }

    var rtQualityTitle: String {
        switch rtQualityIndex {
        case 0: "低画质"
        case 1: "中画质"
        default: "高画质"
        }
    }

    func rtPrepare() async {
        guard !rtStarted else { return }
        let rtStatus = AVCaptureDevice.authorizationStatus(for: .video)
        switch rtStatus {
        case .authorized:
            rtAccess = .rtAuthorized
            rtStart()
        case .notDetermined:
            let rtGranted = await AVCaptureDevice.requestAccess(for: .video)
            rtAccess = rtGranted ? .rtAuthorized : .rtDenied
            if rtGranted { rtStart() }
        default:
            rtAccess = .rtDenied
        }
    }

    func rtStart() {
        guard !rtStarted else { return }
        rtStarted = true
        rtPipeline.rtOnPhoto = { [weak self] rtData in
            Task { @MainActor in
                self?.rtOnPhoto?(rtData)
            }
        }
        rtPipeline.rtConfigure(rtPosition: rtPosition, rtPreset: rtPreset) { [weak self] rtSuccess in
            Task { @MainActor in
                guard let self else { return }
                self.rtAccess = rtSuccess ? .rtAuthorized : (AVCaptureDevice.authorizationStatus(for: .video) == .authorized ? .rtUnavailable : .rtDenied)
                self.rtIsReady = rtSuccess
                if rtSuccess {
                    self.rtPipeline.rtSetFlash(self.rtFlashMode)
                }
            }
        }
    }

    func rtStop() async {
        guard rtStarted else { return }
        rtStarted = false
        rtIsReady = false
        await rtPipeline.rtStop()
    }

    func rtCapture() {
        guard rtIsReady else { return }
        rtPipeline.rtCapture(rtFlashMode: rtFlashMode)
    }

    func rtCycleFlash() {
        rtFlashIndex = (rtFlashIndex + 1) % 3
        rtPipeline.rtSetFlash(rtFlashMode)
    }

    func rtCycleQuality() {
        rtQualityIndex = (rtQualityIndex + 1) % 3
        rtPipeline.rtSetPreset(rtPreset)
    }

    func rtSwitchCamera() {
        rtPosition = rtPosition == .back ? .front : .back
        rtIsReady = false
        rtPipeline.rtSwitch(rtPosition: rtPosition, rtPreset: rtPreset) { [weak self] rtSuccess in
            Task { @MainActor in
                guard let self else { return }
                self.rtIsReady = rtSuccess
            }
        }
    }

    private var rtFlashMode: AVCaptureDevice.FlashMode {
        switch rtFlashIndex {
        case 1: .on
        case 2: .auto
        default: .off
        }
    }

    private var rtPreset: AVCaptureSession.Preset {
        switch rtQualityIndex {
        case 0: .medium
        case 1: .high
        default: .photo
        }
    }
}

/// AVFoundation 采集对象统一由内部串行队列持有；对外只暴露可安全跨隔离传递的完成回调。
final class RTCameraPipeline: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    let rtSession = AVCaptureSession()
    var rtOnPhoto: (@Sendable (Data) -> Void)?

    private let rtQueue = DispatchQueue(label: "rt.camera.session")
    private let rtPhotoOutput = AVCapturePhotoOutput()
    private var rtVideoInput: AVCaptureDeviceInput?
    private var rtConfiguration = AVCapturePhotoSettings()
    private var rtFlashMode: AVCaptureDevice.FlashMode = .off

    func rtConfigure(rtPosition: AVCaptureDevice.Position, rtPreset: AVCaptureSession.Preset, rtCompletion: @escaping @Sendable (Bool) -> Void) {
        rtQueue.async { [weak self] in
            guard let self else { return }
            self.rtSession.beginConfiguration()
            self.rtSession.sessionPreset = rtPreset
            for rtInput in self.rtSession.inputs {
                self.rtSession.removeInput(rtInput)
            }
            guard let rtDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: rtPosition),
                  let rtInput = try? AVCaptureDeviceInput(device: rtDevice),
                  self.rtSession.canAddInput(rtInput) else {
                self.rtSession.commitConfiguration()
                rtCompletion(false)
                return
            }
            self.rtSession.addInput(rtInput)
            self.rtVideoInput = rtInput
            if self.rtSession.outputs.isEmpty, self.rtSession.canAddOutput(self.rtPhotoOutput) {
                self.rtSession.addOutput(self.rtPhotoOutput)
            }
            self.rtSession.commitConfiguration()
            self.rtSession.startRunning()
            rtCompletion(true)
        }
    }

    func rtStop() async {
        await withCheckedContinuation { (rtContinuation: CheckedContinuation<Void, Never>) in
            rtQueue.async { [weak self] in
                if let self, self.rtSession.isRunning {
                    self.rtSession.stopRunning()
                }
                rtContinuation.resume()
            }
        }
    }

    func rtCapture(rtFlashMode: AVCaptureDevice.FlashMode) {
        rtQueue.async { [weak self] in
            guard let self, self.rtSession.isRunning else { return }
            let rtSettings = AVCapturePhotoSettings()
            if self.rtPhotoOutput.supportedFlashModes.contains(rtFlashMode) {
                rtSettings.flashMode = rtFlashMode
            }
            self.rtPhotoOutput.capturePhoto(with: rtSettings, delegate: self)
        }
    }

    func rtSetFlash(_ rtMode: AVCaptureDevice.FlashMode) {
        rtQueue.async { [weak self] in
            guard let self, let rtDevice = self.rtVideoInput?.device, rtDevice.hasTorch else { return }
            do {
                try rtDevice.lockForConfiguration()
                rtDevice.torchMode = rtMode == .on ? .on : .off
                rtDevice.unlockForConfiguration()
            } catch {
                // 闪光灯不可用时保持当前模式，不阻断拍摄。
            }
        }
    }

    func rtSetPreset(_ rtPreset: AVCaptureSession.Preset) {
        rtQueue.async { [weak self] in
            guard let self, self.rtSession.canSetSessionPreset(rtPreset) else { return }
            self.rtSession.beginConfiguration()
            self.rtSession.sessionPreset = rtPreset
            self.rtSession.commitConfiguration()
        }
    }

    func rtSwitch(rtPosition: AVCaptureDevice.Position, rtPreset: AVCaptureSession.Preset, rtCompletion: @escaping @Sendable (Bool) -> Void) {
        rtQueue.async { [weak self] in
            guard let self else { return }
            self.rtSession.beginConfiguration()
            for rtInput in self.rtSession.inputs {
                self.rtSession.removeInput(rtInput)
            }
            guard let rtDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: rtPosition),
                  let rtInput = try? AVCaptureDeviceInput(device: rtDevice),
                  self.rtSession.canAddInput(rtInput) else {
                self.rtSession.commitConfiguration()
                rtCompletion(false)
                return
            }
            self.rtSession.addInput(rtInput)
            self.rtVideoInput = rtInput
            self.rtSession.commitConfiguration()
            rtCompletion(true)
        }
    }

    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let rtData = photo.fileDataRepresentation() else { return }
        rtOnPhoto?(rtData)
    }
}

private final class RTCameraPreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var rtPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

private struct RTCameraPreview: UIViewRepresentable {
    let rtSession: AVCaptureSession

    func makeUIView(context: Context) -> RTCameraPreviewView {
        let rtView = RTCameraPreviewView()
        rtView.rtPreviewLayer.session = rtSession
        rtView.rtPreviewLayer.videoGravity = .resizeAspectFill
        return rtView
    }

    func updateUIView(_ uiView: RTCameraPreviewView, context: Context) {
        if uiView.rtPreviewLayer.session !== rtSession {
            uiView.rtPreviewLayer.session = rtSession
        }
    }
}

struct RTCameraScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    @Environment(\.scenePhase) private var rtScenePhase
    @StateObject private var rtCamera = RTCameraController()
    @State private var rtPendingImage: RTCapturedImage?
    @State private var rtPhotoItem: PhotosPickerItem?
    @State private var rtShowAR = false
    @State private var rtARPermitted = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if rtCamera.rtAccess == .rtAuthorized {
                RTCameraPreview(rtSession: rtCamera.rtPipeline.rtSession)
                    .ignoresSafeArea()
                LinearGradient(
                    colors: [.black.opacity(0.55), .clear, .black.opacity(0.6)],
                    startPoint: .top, endPoint: .bottom
                )
                .ignoresSafeArea()
            }

            VStack {
                rtTopBar
                if rtCamera.rtAccess == .rtAuthorized {
                    Spacer()
                    rtStatusHint
                    rtBottomBar
                } else {
                    Spacer()
                    rtPermissionView
                    Spacer()
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .navigationBarHidden(true)
        .statusBarHidden(false)
        .task {
            await rtCamera.rtPrepare()
            rtCamera.rtOnPhoto = { rtData in
                rtPendingImage = RTCapturedImage(rtData: rtData)
            }
        }
        .onDisappear {
            Task { await rtCamera.rtStop() }
        }
        .onChange(of: rtScenePhase) { rtPhase in
            if rtPhase == .active, rtCamera.rtAccess == .rtAuthorized {
                rtCamera.rtStart()
            } else if rtPhase != .active {
                Task { await rtCamera.rtStop() }
            }
        }
        .onChange(of: rtPhotoItem) { rtItem in
            guard let rtItem else { return }
            Task {
                if let rtData = try? await rtItem.loadTransferable(type: Data.self) {
                    rtPendingImage = RTCapturedImage(rtData: rtData)
                }
                rtPhotoItem = nil
            }
        }
        .fullScreenCover(item: $rtPendingImage) { rtImage in
            RTCropScreen(rtImageData: rtImage.rtData)
                .environmentObject(rtEnvironment)
        }
        .fullScreenCover(isPresented: $rtShowAR, onDismiss: {
            Task { await rtCamera.rtPrepare() }
        }) {
            RTARTranslationScreen()
                .environmentObject(rtEnvironment)
        }
    }

    private var rtTopBar: some View {
        HStack {
            Button {
                rtDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.black.opacity(0.32)))
            }
            .accessibilityLabel("关闭相机")
            Spacer()
            Text("拍照翻译")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            Button {
                Task {
                    await rtCamera.rtStop()
                    rtShowAR = true
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arkit")
                    Text("实时")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 40)
                .background(Capsule().fill(.black.opacity(0.32)))
            }
            .accessibilityLabel("实时翻译")
            .accessibilityIdentifier("camera.ar")
            Button {
                rtCamera.rtCycleFlash()
            } label: {
                Image(systemName: rtCamera.rtFlashIndex == 0 ? "bolt.slash.fill" : "bolt.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.black.opacity(0.32)))
            }
            .accessibilityLabel(rtCamera.rtFlashTitle)
        }
    }

    private var rtStatusHint: some View {
        VStack(spacing: 4) {
            Text("将文字置于取景框内，拍摄后框选需要翻译的区域")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
            Text("\(RTLanguageCatalog.rtName(rtCode: rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage)) · \(rtCamera.rtQualityTitle)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.bottom, 18)
    }

    private var rtBottomBar: some View {
        HStack {
            PhotosPicker(selection: $rtPhotoItem, matching: .images) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(.black.opacity(0.32)))
            }
            .accessibilityLabel("从相册选择图片")

            Spacer()

            Button {
                rtCamera.rtCapture()
            } label: {
                ZStack {
                    Circle()
                        .strokeBorder(.white.opacity(0.9), lineWidth: 4)
                        .frame(width: 78, height: 78)
                    Circle()
                        .fill(.white)
                        .frame(width: 64, height: 64)
                }
                .contentShape(Circle())
            }
            .accessibilityLabel("拍摄")
            .disabled(!rtCamera.rtIsReady)

            Spacer()

            Button {
                rtCamera.rtSwitchCamera()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(.black.opacity(0.32)))
            }
            .accessibilityLabel("切换前后摄像头")
        }
        .padding(.horizontal, 10)
    }

    private var rtPermissionView: some View {
        VStack(spacing: 14) {
            Image(systemName: rtCamera.rtAccess == .rtUnavailable ? "camera.metering.unknown" : "camera.fill")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.white.opacity(0.75))
            Text(rtCamera.rtAccess == .rtUnavailable ? "相机不可用" : (rtCamera.rtAccess == .rtDenied ? "相机权限已关闭" : "需要相机权限"))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
            Text(rtCamera.rtAccess == .rtUnavailable
                 ? "当前设备没有可用的广角摄像头，请更换设备后重试。"
                 : "请在系统设置中允许访问相机，然后返回重试。")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.66))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            if rtCamera.rtAccess == .rtDenied {
                Button("打开系统设置") {
                    if let rtURL = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(rtURL)
                    }
                }
                .buttonStyle(RTPrimaryButtonStyle())
                .frame(width: 220)
            }
            Button("关闭") { rtDismiss() }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.72))
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.black.opacity(0.55))
        )
        .padding(.horizontal, 10)
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTCropScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    let rtImageData: Data

    @State private var rtPoints: [CGPoint] = [
        CGPoint(x: 0.08, y: 0.12),
        CGPoint(x: 0.92, y: 0.12),
        CGPoint(x: 0.92, y: 0.88),
        CGPoint(x: 0.08, y: 0.88)
    ]
    @State private var rtDraggingIndex: Int?
    @State private var rtBusy = false
    @State private var rtError: String?
    @State private var rtResult: RTImageTranslationResult?
    @State private var rtShowResult = false
    @State private var rtSpeechText = ""

    private var rtSourceImage: UIImage? { UIImage(data: rtImageData) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                rtTopBar
                GeometryReader { rtProxy in
                    if let rtSourceImage {
                        let rtFrame = rtImageFrame(rtImage: rtSourceImage, rtSize: rtProxy.size)
                        ZStack {
                            Image(uiImage: rtSourceImage)
                                .resizable()
                                .scaledToFit()
                                .frame(width: rtFrame.width, height: rtFrame.height)
                                .position(x: rtProxy.size.width / 2, y: rtProxy.size.height / 2)
                            RTCropQuadOverlay(
                                rtPoints: $rtPoints,
                                rtDraggingIndex: $rtDraggingIndex,
                                rtFrame: rtFrame
                            )
                        }
                        .frame(width: rtProxy.size.width, height: rtProxy.size.height)
                    }
                }
                rtBottomBar
            }
            if rtBusy {
                Color.black.opacity(0.45).ignoresSafeArea()
                VStack(spacing: 10) {
                    ProgressView().tint(.white)
                    Text("正在识别并翻译…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                }
                .padding(24)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.black.opacity(0.7)))
            }
        }
        .sheet(isPresented: $rtShowResult) {
            if let rtResult {
                RTImageResultSheet(rtResult: rtResult)
                    .environmentObject(rtEnvironment)
            }
        }
    }

    private var rtTopBar: some View {
        VStack(spacing: 8) {
            HStack {
                Button {
                    rtDismiss()
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(.white.opacity(0.14)))
                }
                .accessibilityLabel("返回")
                Spacer()
                VStack(spacing: 2) {
                    Text("框选翻译区域")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("拖动四个角点，仅翻译框内文字")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Color.clear.frame(width: 40, height: 40)
            }
            HStack(spacing: 8) {
                Image(systemName: "arrow.right")
                    .font(.system(size: 10, weight: .bold))
                Text("翻译为 \(RTLanguageCatalog.rtName(rtCode: rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage))")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(.white.opacity(0.8))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(.white.opacity(0.1)))
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }

    private var rtBottomBar: some View {
        VStack(spacing: 10) {
            if let rtError {
                Text(rtError)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.rtHex("#FFB4AB"))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            HStack(spacing: 12) {
                Button {
                    rtDismiss()
                } label: {
                    Text("取消")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(minWidth: 96, minHeight: 50)
                        .background(Capsule().fill(.white.opacity(0.12)))
                }
                Button {
                    rtTranslateCrop()
                } label: {
                    HStack(spacing: 7) {
                        if rtBusy { ProgressView().tint(.white).scaleEffect(0.8) }
                        Text("翻译")
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Capsule().fill(Color.rtHex("#0088FF")))
                }
                .disabled(rtBusy)
            }
            .padding(.horizontal, 22)
        }
        .padding(.bottom, 22)
        .padding(.top, 10)
    }

    private func rtImageFrame(rtImage: UIImage, rtSize: CGSize) -> CGRect {
        let rtRatio = min(rtSize.width / rtImage.size.width, rtSize.height / rtImage.size.height)
        let rtWidth = rtImage.size.width * rtRatio
        let rtHeight = rtImage.size.height * rtRatio
        return CGRect(
            x: (rtSize.width - rtWidth) / 2,
            y: (rtSize.height - rtHeight) / 2,
            width: rtWidth,
            height: rtHeight
        )
    }

    private func rtTranslateCrop() {
        rtError = nil
        rtBusy = true
        let rtImageData = self.rtImageData
        let rtPoints = self.rtPoints
        let rtTarget = rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage
        Task {
            let rtPayload = await Task.detached(priority: .userInitiated) {
                RTCameraImageProcessor.rtCropPerspective(rtData: rtImageData, rtNormalizedPoints: rtPoints)
            }.value
            guard let rtPayload else {
                await MainActor.run {
                    rtError = "无法裁剪所选区域，请重新框选"
                    rtBusy = false
                }
                return
            }
            do {
                let rtResult = try await rtEnvironment.rtBaidu.rtTranslateImage(rtPayload, rtTarget: rtTarget)
                let rtRecord = RTRecord(
                    rtSourceText: rtResult.rtSourceText,
                    rtTargetText: rtResult.rtTargetText,
                    rtSourceLanguage: rtResult.rtSourceCode ?? RTLanguageCatalog.rtAutoCode,
                    rtTargetLanguage: rtTarget,
                    rtOrigin: .rtCamera
                )
                await MainActor.run {
                    self.rtResult = rtResult
                    self.rtBusy = false
                    self.rtShowResult = true
                    rtEnvironment.rtSaveRecord(rtRecord)
                    if rtEnvironment.rtPreferences.rtPreferences.rtAI.rtContextualization,
                       let rtLanguage = RTLanguageCatalog.rtLanguage(rtCode: rtTarget) {
                        Task {
                            if let rtTransliteration = try? await rtEnvironment.rtAI.rtTransliteration(
                                rtText: rtResult.rtTargetText, rtTargetLanguage: rtLanguage
                            ) {
                                await MainActor.run { self.rtSpeechText = rtTransliteration }
                            }
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    rtError = error.localizedDescription
                    rtBusy = false
                }
            }
        }
    }
}

private struct RTCropQuadOverlay: View {
    @Binding var rtPoints: [CGPoint]
    @Binding var rtDraggingIndex: Int?
    let rtFrame: CGRect

    var body: some View {
        ZStack {
            Path { rtPath in
                guard rtPoints.count == 4 else { return }
                rtPath.move(to: rtScreenPoint(rtPoints[0]))
                for rtIndex in 1..<4 {
                    rtPath.addLine(to: rtScreenPoint(rtPoints[rtIndex]))
                }
                rtPath.closeSubpath()
            }
            .fill(Color.rtHex("#0088FF").opacity(0.12))

            Path { rtPath in
                guard rtPoints.count == 4 else { return }
                rtPath.move(to: rtScreenPoint(rtPoints[0]))
                for rtIndex in 1..<4 {
                    rtPath.addLine(to: rtScreenPoint(rtPoints[rtIndex]))
                }
                rtPath.closeSubpath()
            }
            .stroke(Color.white, lineWidth: 2)

            ForEach(0..<4, id: \.self) { rtIndex in
                Circle()
                    .fill(Color.white)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().strokeBorder(Color.rtHex("#0088FF"), lineWidth: 3))
                    .position(rtScreenPoint(rtPoints[rtIndex]))
                    .gesture(
                        DragGesture()
                            .onChanged { rtValue in
                                rtDraggingIndex = rtIndex
                                let rtX = min(max((rtValue.location.x - rtFrame.minX) / rtFrame.width, 0.02), 0.98)
                                let rtY = min(max((rtValue.location.y - rtFrame.minY) / rtFrame.height, 0.02), 0.98)
                                rtPoints[rtIndex] = CGPoint(x: rtX, y: rtY)
                            }
                            .onEnded { _ in rtDraggingIndex = nil }
                    )
                    .accessibilityLabel("裁剪角点 \(rtIndex + 1)")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func rtScreenPoint(_ rtNormalized: CGPoint) -> CGPoint {
        CGPoint(
            x: rtFrame.minX + rtNormalized.x * rtFrame.width,
            y: rtFrame.minY + rtNormalized.y * rtFrame.height
        )
    }
}

// Architecture: ModelViewUpdate
// Layer: Presentation
struct RTImageResultSheet: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    let rtResult: RTImageTranslationResult
    @State private var rtTransliteration: String?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.rtHex("#121A24"), Color.rtHex("#1C2A3A")],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Capsule().fill(.white.opacity(0.32))
                    .frame(width: 38, height: 5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                HStack(spacing: 8) {
                    Text(RTLanguageCatalog.rtName(rtCode: rtResult.rtTargetCode ?? "zh"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.82))
                    Spacer()
                    Button {
                        rtEnvironment.rtTTS.rtSpeak(rtResult.rtTargetText, rtLanguageCode: rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(.white.opacity(0.14)))
                    }
                    .accessibilityLabel("朗读译文")
                    Button {
                        rtDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(.white.opacity(0.14)))
                    }
                    .accessibilityLabel("关闭")
                }
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(rtResult.rtTargetText)
                            .font(.system(size: 22))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        if let rtTransliteration {
                            Text(rtTransliteration)
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.56))
                        }
                        Divider().overlay(.white.opacity(0.14))
                        Text("原文")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.42))
                        Text(rtResult.rtSourceText)
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.72))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.07)))
                }
                HStack(spacing: 10) {
                    Button {
                        UIPasteboard.general.string = rtResult.rtTargetText
                        rtEnvironment.rtShowToast("已复制译文")
                    } label: {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(RTExpandedActionStyle())
                    Button {
                        let rtRecord = RTRecord(
                            rtSourceText: rtResult.rtSourceText,
                            rtTargetText: rtResult.rtTargetText,
                            rtSourceLanguage: rtResult.rtSourceCode ?? "auto",
                            rtTargetLanguage: rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage,
                            rtOrigin: .rtCamera
                        )
                        if let rtURL = RTPDFExporter.rtMakePDF(
                            rtRecords: [rtRecord],
                            rtLanguagePairTitle: "\(RTLanguageCatalog.rtName(rtCode: rtResult.rtSourceCode ?? "auto")) - \(RTLanguageCatalog.rtName(rtCode: rtResult.rtTargetCode ?? "zh"))"
                        ) {
                            rtEnvironment.rtShowToast("PDF 已生成：\(rtURL.lastPathComponent)")
                        }
                    } label: {
                        Label("导出 PDF", systemImage: "doc.richtext")
                    }
                    .buttonStyle(RTExpandedActionStyle())
                }
                .padding(.bottom, 10)
            }
            .padding(.horizontal, 20)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .task {
            if rtEnvironment.rtPreferences.rtPreferences.rtAI.rtContextualization,
               let rtLanguage = RTLanguageCatalog.rtLanguage(rtCode: rtResult.rtTargetCode ?? rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage) {
                rtTransliteration = try? await rtEnvironment.rtAI.rtTransliteration(
                    rtText: rtResult.rtTargetText, rtTargetLanguage: rtLanguage
                )
            }
        }
    }
}
