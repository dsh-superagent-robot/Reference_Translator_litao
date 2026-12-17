// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import UIKit
import ARKit
import RealityKit
import CoreImage

struct RTARCameraView: UIViewRepresentable {
    let rtTargetCode: String
    let rtLanguageName: String
    @Binding var rtStatus: String
    @Binding var rtBlockCount: Int
    @Binding var rtUnsupported: Bool
    @Binding var rtRestartToken: Int

    func makeCoordinator() -> RTARCoordinator {
        RTARCoordinator(
            rtTargetCode: rtTargetCode,
            rtStatus: $rtStatus,
            rtBlockCount: $rtBlockCount,
            rtUnsupported: $rtUnsupported
        )
    }

    func makeUIView(context: Context) -> ARView {
        let rtView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        rtView.backgroundColor = .black
        context.coordinator.rtArView = rtView
        let rtDoubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(RTARCoordinator.rtHandleDoubleTap))
        rtDoubleTap.numberOfTapsRequired = 2
        rtView.addGestureRecognizer(rtDoubleTap)
        context.coordinator.rtStart()
        return rtView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        if context.coordinator.rtTargetCode != rtTargetCode {
            context.coordinator.rtSetTarget(rtTargetCode)
        }
        if context.coordinator.rtLastRestartToken != rtRestartToken {
            context.coordinator.rtLastRestartToken = rtRestartToken
            context.coordinator.rtRestart(status: "已清空，正在重新识别…")
        }
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: RTARCoordinator) {
        coordinator.rtStop()
    }
}

@MainActor
final class RTARCoordinator: NSObject {
    weak var rtArView: ARView?
    var rtTargetCode: String
    var rtLastRestartToken = 0

    private let rtStatus: Binding<String>
    private let rtBlockCount: Binding<Int>
    private let rtUnsupported: Binding<Bool>
    private let rtService = RTARImageService()

    private var rtTimer: Timer?
    private var rtTask: Task<Void, Never>?
    private var rtGeneration = 0
    private var rtAnchors: [AnchorEntity] = []
    private var rtLastObservedTransform: simd_float4x4?
    private var rtLastCapturedTransform: simd_float4x4?
    private var rtStableSince: Date?
    private var rtStableReference: simd_float4x4?
    private var rtImmediatePending = false
    private var rtRunning = false

    init(
        rtTargetCode: String,
        rtStatus: Binding<String>,
        rtBlockCount: Binding<Int>,
        rtUnsupported: Binding<Bool>
    ) {
        self.rtTargetCode = rtTargetCode
        self.rtStatus = rtStatus
        self.rtBlockCount = rtBlockCount
        self.rtUnsupported = rtUnsupported
        super.init()
    }

    func rtStart() {
        guard let rtArView else { return }
        guard ARWorldTrackingConfiguration.isSupported else {
            rtUnsupported.wrappedValue = true
            rtStatus.wrappedValue = "当前设备不支持 AR 相机"
            return
        }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            rtStatus.wrappedValue = "无相机权限，请在系统设置中开启相机权限"
            return
        }
        let rtConfiguration = ARWorldTrackingConfiguration()
        rtConfiguration.worldAlignment = .gravity
        rtConfiguration.planeDetection = [.horizontal, .vertical]
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            rtConfiguration.sceneReconstruction = .mesh
        }
        rtArView.session.run(rtConfiguration, options: [.resetTracking, .removeExistingAnchors])
        rtRunning = true
        rtStatus.wrappedValue = "保持稳定，自动识别并贴合译文；双击重新识别"
        rtTimer?.invalidate()
        let rtTimer = Timer(timeInterval: 0.35, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.rtTick() }
        }
        RunLoop.main.add(rtTimer, forMode: .common)
        self.rtTimer = rtTimer
    }

    func rtStop() {
        rtRunning = false
        rtTimer?.invalidate()
        rtTimer = nil
        rtTask?.cancel()
        rtTask = nil
        rtGeneration &+= 1
        rtRemoveAnchors()
        rtArView?.session.pause()
        rtStatus.wrappedValue = "实时翻译已暂停"
    }

    func rtSetTarget(_ rtCode: String) {
        rtTargetCode = rtCode
        rtRestart(status: "已切换目标语言，正在重新识别…")
    }

    @objc func rtHandleDoubleTap() {
        rtRestart(status: "已清空，正在重新识别…")
    }

    func rtRestart(status: String) {
        guard rtRunning else { return }
        rtGeneration &+= 1
        rtTask?.cancel()
        rtTask = nil
        rtRemoveAnchors()
        rtLastCapturedTransform = nil
        rtStableSince = nil
        rtStableReference = nil
        rtImmediatePending = true
        rtBlockCount.wrappedValue = 0
        rtStatus.wrappedValue = status
    }

    private func rtTick() {
        guard rtRunning, let rtArView, rtArView.window != nil else { return }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            rtStatus.wrappedValue = "无相机权限，请在系统设置中开启相机权限"
            return
        }
        guard let rtFrame = rtArView.session.currentFrame,
              rtFrame.camera.trackingState == .normal,
              rtArView.bounds.width > 1, rtArView.bounds.height > 1 else {
            rtStableSince = nil
            return
        }
        let rtCurrent = rtFrame.camera.transform
        if let rtLastCapturedTransform {
            let rtDistance = Self.rtTranslationDistance(rtCurrent, rtLastCapturedTransform)
            if rtDistance >= 0.20 {
                rtRestart(status: "相机已移动约 20 厘米，正在重新识别…")
                return
            }
            rtStableSince = nil
            rtLastObservedTransform = rtCurrent
            return
        }
        if rtTask != nil {
            rtStableSince = nil
            rtLastObservedTransform = rtCurrent
            return
        }
        if rtImmediatePending {
            rtImmediatePending = false
            rtCaptureAndTranslate(rtFrame: rtFrame)
            return
        }
        guard let rtPrevious = rtLastObservedTransform else {
            rtLastObservedTransform = rtCurrent
            rtStableSince = Date()
            rtStableReference = rtCurrent
            return
        }
        let rtStepDistance = Self.rtTranslationDistance(rtCurrent, rtPrevious)
        let rtStepAngle = Self.rtRotationAngle(rtCurrent, rtPrevious)
        let rtReferenceDistance = rtStableReference.map { Self.rtTranslationDistance(rtCurrent, $0) } ?? 0
        let rtReferenceAngle = rtStableReference.map { Self.rtRotationAngle(rtCurrent, $0) } ?? 0
        if rtStepDistance > 0.012 || rtStepAngle > 1.5 || rtReferenceDistance > 0.03 || rtReferenceAngle > 4 {
            rtStableSince = Date()
            rtStableReference = rtCurrent
        } else if rtStableSince == nil {
            rtStableSince = Date()
            rtStableReference = rtCurrent
        }
        rtLastObservedTransform = rtCurrent
        if let rtStableSince, Date().timeIntervalSince(rtStableSince) >= 0.8 {
            rtCaptureAndTranslate(rtFrame: rtFrame)
        }
    }

    private func rtCaptureAndTranslate(rtFrame: ARFrame) {
        guard let rtArView, rtTask == nil else { return }
        let rtViewport = rtArView.bounds.size
        let rtOrientation = rtArView.window?.windowScene?.interfaceOrientation ?? .portrait
        let rtDisplayTransform = rtFrame.displayTransform(for: rtOrientation, viewportSize: rtViewport)
        let rtProjection = rtFrame.camera.projectionMatrix(
            for: rtOrientation,
            viewportSize: rtViewport,
            zNear: 0.001,
            zFar: 100
        )
        let rtViewProjection = rtProjection * rtFrame.camera.viewMatrix(for: rtOrientation)
        guard abs(rtViewProjection.determinant) > 0.000001 else { return }
        let rtInverse = rtViewProjection.inverse
        let rtCameraPosition = SIMD3<Float>(
            rtFrame.camera.transform.columns.3.x,
            rtFrame.camera.transform.columns.3.y,
            rtFrame.camera.transform.columns.3.z
        )
        let rtCenter = CGPoint(x: rtViewport.width / 2, y: rtViewport.height / 2)
        guard let rtCenterRay = Self.rtRay(rtViewPoint: rtCenter, rtViewport: rtViewport, rtInverseViewProjection: rtInverse, rtCameraPosition: rtCameraPosition) else { return }
        var rtPlanePoint: SIMD3<Float>? = nil
        var rtPlaneNormal: SIMD3<Float>? = nil
        if let rtHit = rtArView.raycast(from: rtCenter, allowing: .estimatedPlane, alignment: .any).first {
            let rtPoint = SIMD3<Float>(
                rtHit.worldTransform.columns.3.x,
                rtHit.worldTransform.columns.3.y,
                rtHit.worldTransform.columns.3.z
            )
            rtPlanePoint = rtPoint
            let rtNormal = rtCameraPosition - rtPoint
            if simd_length(rtNormal) > 0.0001 { rtPlaneNormal = simd_normalize(rtNormal) }
        }
        let rtContext = RTARCaptureGeometry(
            rtViewportSize: rtViewport,
            rtDisplayTransform: rtDisplayTransform,
            rtInverseViewProjection: rtInverse,
            rtCameraPosition: rtCameraPosition,
            rtOrientation: rtOrientation,
            rtPlanePoint: rtPlanePoint ?? (rtCameraPosition + rtCenterRay.direction * 0.5),
            rtPlaneNormal: rtPlaneNormal ?? -rtCenterRay.direction,
            rtCameraTransform: rtFrame.camera.transform,
            rtViewProjection: rtViewProjection
        )
        guard let rtPixelBuffer = Optional(rtFrame.capturedImage),
              let rtCGImage = Self.rtCGImage(from: rtPixelBuffer) else {
            rtStatus.wrappedValue = "无法捕获当前 AR 画面"
            return
        }
        guard let rtJPEG = UIImage(cgImage: rtCGImage, scale: 1, orientation: .up).jpegData(compressionQuality: 0.9) else {
            rtStatus.wrappedValue = "无法捕获当前 AR 画面"
            return
        }
        rtLastCapturedTransform = rtFrame.camera.transform
        rtStableSince = nil
        let rtGeneration = self.rtGeneration
        let rtRequestTarget = rtTargetCode
        rtStatus.wrappedValue = "正在识别并翻译…"
        rtTask = Task {
            let rtCompressed = await Task.detached(priority: .userInitiated) {
                RTCameraImageProcessor.rtARCompress(rtData: rtJPEG)
            }.value
            guard !Task.isCancelled, rtGeneration == self.rtGeneration else { return }
            guard let rtCompressed else {
                self.rtTask = nil
                self.rtStatus.wrappedValue = "图片过大，无法完成识别"
                return
            }
            do {
                let rtPayload = try await self.rtService.rtTranslateForAR(rtCompressed, rtTarget: rtRequestTarget)
                guard !Task.isCancelled, rtGeneration == self.rtGeneration, let rtArView = self.rtArView else { return }
                let rtCurrentViewport = rtArView.bounds.size
                let rtCurrentOrientation = rtArView.window?.windowScene?.interfaceOrientation ?? .portrait
                guard abs(rtCurrentViewport.width - rtContext.rtViewportSize.width) < 0.5,
                      abs(rtCurrentViewport.height - rtContext.rtViewportSize.height) < 0.5,
                      rtCurrentOrientation == rtContext.rtOrientation else {
                    self.rtTask = nil
                    self.rtRestart(status: "画面尺寸已变化，正在重新识别…")
                    return
                }
                let rtApplied = self.rtApply(payload: rtPayload, rtContext: rtContext)
                self.rtTask = nil
                self.rtBlockCount.wrappedValue = rtApplied
                if rtApplied > 0 {
                    self.rtStatus.wrappedValue = "已贴合 \(rtApplied) 个译文；移动约 20 厘米或双击后重新识别"
                } else {
                    self.rtStatus.wrappedValue = "未找到可贴合的译文区域"
                }
            } catch {
                self.rtTask = nil
                guard !Task.isCancelled, rtGeneration == self.rtGeneration else { return }
                if let rtAppError = error as? RTAppError {
                    self.rtStatus.wrappedValue = "AR 翻译失败：\(rtAppError.localizedDescription)"
                } else {
                    self.rtStatus.wrappedValue = "AR 翻译失败，请重试"
                }
            }
        }
    }

    private func rtApply(payload: RTARTranslationPayload, rtContext: RTARCaptureGeometry) -> Int {
        guard let rtArView = rtArView else { return 0 }
        let rtUploadedSize = CGSize(width: payload.rtUploadedImage.rtWidth, height: payload.rtUploadedImage.rtHeight)
        guard rtUploadedSize.width > 0, rtUploadedSize.height > 0 else { return 0 }
        let rtUploadedCG = UIImage(data: payload.rtUploadedImage.rtData)?.cgImage
        var rtApplied = 0
        for rtBlock in payload.rtBlocks {
            guard rtBlock.rtPoints.count == 4 else { continue }
            let rtViewPoints = rtBlock.rtPoints.map { rtPoint -> CGPoint in
                let rtNormalized = CGPoint(x: rtPoint.x / rtUploadedSize.width, y: rtPoint.y / rtUploadedSize.height)
                let rtTransformed = rtNormalized.applying(rtContext.rtDisplayTransform)
                return CGPoint(
                    x: rtTransformed.x * rtContext.rtViewportSize.width,
                    y: rtTransformed.y * rtContext.rtViewportSize.height
                )
            }
            let rtSorted = Self.rtSortQuad(rtViewPoints)
            guard rtSorted.count == 4, Self.rtArea(rtSorted) > 1 else { continue }
            var rtWorldPoints: [SIMD3<Float>] = []
            var rtFailed = false
            for rtPoint in rtSorted {
                guard let rtRay = Self.rtRay(
                    rtViewPoint: rtPoint,
                    rtViewport: rtContext.rtViewportSize,
                    rtInverseViewProjection: rtContext.rtInverseViewProjection,
                    rtCameraPosition: rtContext.rtCameraPosition
                ) else {
                    rtFailed = true
                    break
                }
                let rtDenominator = simd_dot(rtRay.direction, rtContext.rtPlaneNormal)
                guard abs(rtDenominator) > 0.0001 else {
                    rtFailed = true
                    break
                }
                let rtDistance = simd_dot(rtContext.rtPlanePoint - rtRay.origin, rtContext.rtPlaneNormal) / rtDenominator
                guard rtDistance > 0.05, rtDistance < 30 else {
                    rtFailed = true
                    break
                }
                rtWorldPoints.append(rtRay.origin + rtRay.direction * rtDistance)
            }
            guard !rtFailed, rtWorldPoints.count == 4 else { continue }
            let rtCenter = (rtWorldPoints[0] + rtWorldPoints[1] + rtWorldPoints[2] + rtWorldPoints[3]) / 4
            guard let rtTexture = rtTexture(for: rtBlock, rtUploadedCG: rtUploadedCG) else { continue }
            guard let rtEntity = rtMakeQuadEntity(
                rtWorldPoints: rtWorldPoints,
                rtCenter: rtCenter,
                rtCameraPosition: rtContext.rtCameraPosition,
                rtTexture: rtTexture
            ) else { continue }
            let rtAnchor = AnchorEntity(world: rtCenter)
            rtAnchor.addChild(rtEntity)
            rtArView.scene.addAnchor(rtAnchor)
            rtAnchors.append(rtAnchor)
            rtApplied += 1
        }
        return rtApplied
    }

    private func rtMakeQuadEntity(
        rtWorldPoints: [SIMD3<Float>],
        rtCenter: SIMD3<Float>,
        rtCameraPosition: SIMD3<Float>,
        rtTexture: TextureResource
    ) -> ModelEntity? {
        let rtLocal = rtWorldPoints.map { $0 - rtCenter }
        let rtToCamera = simd_normalize(rtCameraPosition - rtCenter)
        let rtNormal = simd_cross(rtLocal[1] - rtLocal[0], rtLocal[2] - rtLocal[0])
        let rtFlip = simd_dot(rtNormal, rtToCamera) < 0
        var rtDescriptor = MeshDescriptor(name: "rt.ar.quad")
        rtDescriptor[MeshBuffers.positions] = MeshBuffer(rtLocal)
        rtDescriptor[MeshBuffers.textureCoordinates] = MeshBuffer([
            SIMD2<Float>(0, 1), SIMD2<Float>(1, 1), SIMD2<Float>(1, 0), SIMD2<Float>(0, 0)
        ])
        rtDescriptor.primitives = .triangles(rtFlip ? [0, 2, 1, 0, 3, 2] : [0, 1, 2, 0, 2, 3])
        guard let rtMesh = try? MeshResource.generate(from: [rtDescriptor]) else { return nil }
        var rtMaterial = UnlitMaterial()
        rtMaterial.color = .init(tint: .white, texture: .init(rtTexture))
        rtMaterial.blending = .transparent(opacity: .init(floatLiteral: 1))
        let rtEntity = ModelEntity(mesh: rtMesh, materials: [rtMaterial])
        rtEntity.position = .zero
        return rtEntity
    }

    private func rtTexture(for rtBlock: RTARTranslationBlock, rtUploadedCG: CGImage?) -> TextureResource? {
        let rtImage: UIImage
        if let rtPaste = rtBlock.rtPasteImageData, let rtPastedImage = UIImage(data: rtPaste) {
            rtImage = Self.rtRotate90(rtPastedImage)
        } else {
            let rtBackground = rtUploadedCG.flatMap { Self.rtSampleColor($0, rtBlockPoints: rtBlock.rtPoints, rtBackground: true) } ?? UIColor(white: 0.96, alpha: 1)
            let rtForeground = Self.rtContrastColor(rtBackground)
            rtImage = Self.rtTextTexture(
                rtText: rtBlock.rtTranslatedText,
                rtLineCount: rtBlock.rtLineCount,
                rtBackground: rtBackground,
                rtForeground: rtForeground
            )
        }
        guard let rtCG = rtImage.cgImage else { return nil }
        return try? TextureResource.generate(from: rtCG, options: .init(semantic: .color))
    }

    private func rtRemoveAnchors() {
        guard let rtArView else {
            rtAnchors.removeAll()
            return
        }
        for rtAnchor in rtAnchors {
            rtArView.scene.removeAnchor(rtAnchor)
        }
        rtAnchors.removeAll()
    }

    private static func rtTranslationDistance(_ rtA: simd_float4x4, _ rtB: simd_float4x4) -> Float {
        let rtDelta = SIMD3<Float>(
            rtA.columns.3.x - rtB.columns.3.x,
            rtA.columns.3.y - rtB.columns.3.y,
            rtA.columns.3.z - rtB.columns.3.z
        )
        return simd_length(rtDelta)
    }

    private static func rtRotationAngle(_ rtA: simd_float4x4, _ rtB: simd_float4x4) -> Float {
        let rtForwardA = -SIMD3<Float>(rtA.columns.2.x, rtA.columns.2.y, rtA.columns.2.z)
        let rtForwardB = -SIMD3<Float>(rtB.columns.2.x, rtB.columns.2.y, rtB.columns.2.z)
        let rtDot = simd_dot(simd_normalize(rtForwardA), simd_normalize(rtForwardB))
        return acos(min(max(rtDot, -1), 1)) * 180 / .pi
    }

    private static func rtRay(
        rtViewPoint: CGPoint,
        rtViewport: CGSize,
        rtInverseViewProjection: simd_float4x4,
        rtCameraPosition: SIMD3<Float>
    ) -> (origin: SIMD3<Float>, direction: SIMD3<Float>)? {
        guard rtViewport.width > 0, rtViewport.height > 0 else { return nil }
        let rtX = Float(rtViewPoint.x / rtViewport.width * 2 - 1)
        let rtY = Float(1 - rtViewPoint.y / rtViewport.height * 2)
        let rtFar = rtInverseViewProjection * SIMD4<Float>(rtX, rtY, 1, 1)
        guard abs(rtFar.w) > 0.00001 else { return nil }
        let rtWorld = SIMD3<Float>(rtFar.x / rtFar.w, rtFar.y / rtFar.w, rtFar.z / rtFar.w)
        let rtDirection = rtWorld - rtCameraPosition
        guard simd_length(rtDirection) > 0.0001 else { return nil }
        return (rtCameraPosition, simd_normalize(rtDirection))
    }

    private static func rtSortQuad(_ rtPoints: [CGPoint]) -> [CGPoint] {
        guard rtPoints.count == 4 else { return [] }
        let rtCenter = CGPoint(
            x: rtPoints.map(\.x).reduce(0, +) / 4,
            y: rtPoints.map(\.y).reduce(0, +) / 4
        )
        var rtSorted = rtPoints.sorted {
            atan2($0.y - rtCenter.y, $0.x - rtCenter.x) < atan2($1.y - rtCenter.y, $1.x - rtCenter.x)
        }
        func rtSignedArea(_ rtValues: [CGPoint]) -> CGFloat {
            var rtSum: CGFloat = 0
            for rtIndex in 0..<rtValues.count {
                let rtNext = (rtIndex + 1) % rtValues.count
                rtSum += rtValues[rtIndex].x * rtValues[rtNext].y - rtValues[rtNext].x * rtValues[rtIndex].y
            }
            return rtSum / 2
        }
        if rtSignedArea(rtSorted) < 0 {
            rtSorted = [rtSorted[0], rtSorted[3], rtSorted[2], rtSorted[1]]
        }
        var rtTopLeftIndex = 0
        var rtTopLeftScore = CGFloat.infinity
        for (rtIndex, rtPoint) in rtSorted.enumerated() {
            let rtScore = rtPoint.x + rtPoint.y
            if rtScore < rtTopLeftScore || (rtScore == rtTopLeftScore && rtPoint.y < rtSorted[rtTopLeftIndex].y) {
                rtTopLeftScore = rtScore
                rtTopLeftIndex = rtIndex
            }
        }
        return (0..<4).map { rtSorted[(rtTopLeftIndex + $0) % 4] }
    }

    private static func rtArea(_ rtPoints: [CGPoint]) -> CGFloat {
        var rtSum: CGFloat = 0
        for rtIndex in 0..<rtPoints.count {
            let rtNext = (rtIndex + 1) % rtPoints.count
            rtSum += rtPoints[rtIndex].x * rtPoints[rtNext].y - rtPoints[rtNext].x * rtPoints[rtIndex].y
        }
        return abs(rtSum / 2)
    }

    private static func rtCGImage(from rtPixelBuffer: CVPixelBuffer) -> CGImage? {
        let rtImage = CIImage(cvPixelBuffer: rtPixelBuffer)
        let rtContext = CIContext(options: [.cacheIntermediates: false])
        return rtContext.createCGImage(rtImage, from: rtImage.extent)
    }

    private static func rtSampleColor(_ rtCGImage: CGImage, rtBlockPoints: [CGPoint], rtBackground: Bool) -> UIColor? {
        let rtWidth = CGFloat(rtCGImage.width)
        let rtHeight = CGFloat(rtCGImage.height)
        guard rtWidth > 2, rtHeight > 2 else { return nil }
        let rtBounding = CGRect(
            x: rtBlockPoints.map(\.x).min() ?? 0,
            y: rtBlockPoints.map(\.y).min() ?? 0,
            width: max(1, (rtBlockPoints.map(\.x).max() ?? 0) - (rtBlockPoints.map(\.x).min() ?? 0)),
            height: max(1, (rtBlockPoints.map(\.y).max() ?? 0) - (rtBlockPoints.map(\.y).min() ?? 0))
        ).intersection(CGRect(x: 0, y: 0, width: rtWidth, height: rtHeight))
        guard rtBounding.width > 1, rtBounding.height > 1 else { return nil }
        let rtRect: CGRect
        if rtBackground {
            let rtInset = max(2, min(rtBounding.width, rtBounding.height) * 0.08)
            rtRect = rtBounding.insetBy(dx: rtInset, dy: rtInset)
        } else {
            rtRect = CGRect(
                x: rtBounding.midX - rtBounding.width * 0.25,
                y: rtBounding.midY - rtBounding.height * 0.25,
                width: max(1, rtBounding.width * 0.5),
                height: max(1, rtBounding.height * 0.5)
            )
        }
        let rtCI = CIImage(cgImage: rtCGImage)
        let rtYFlipped = CGRect(x: rtRect.minX, y: rtHeight - rtRect.maxY, width: rtRect.width, height: rtRect.height)
        guard let rtFilter = CIFilter(name: "CIAreaAverage") else { return nil }
        rtFilter.setValue(rtCI, forKey: kCIInputImageKey)
        rtFilter.setValue(CIVector(cgRect: rtYFlipped), forKey: kCIInputExtentKey)
        guard let rtOutput = rtFilter.outputImage else { return nil }
        var rtPixel = [UInt8](repeating: 0, count: 4)
        let rtContext = CIContext(options: [.cacheIntermediates: false])
        rtPixel.withUnsafeMutableBytes { rtBuffer in
            if let rtBase = rtBuffer.baseAddress {
                rtContext.render(
                    rtOutput,
                    toBitmap: rtBase,
                    rowBytes: 4,
                    bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                    format: .RGBA8,
                    colorSpace: CGColorSpaceCreateDeviceRGB()
                )
            }
        }
        return UIColor(
            red: CGFloat(rtPixel[0]) / 255,
            green: CGFloat(rtPixel[1]) / 255,
            blue: CGFloat(rtPixel[2]) / 255,
            alpha: 1
        )
    }

    private static func rtContrastColor(_ rtColor: UIColor) -> UIColor {
        var rtRed: CGFloat = 0, rtGreen: CGFloat = 0, rtBlue: CGFloat = 0, rtAlpha: CGFloat = 0
        rtColor.getRed(&rtRed, green: &rtGreen, blue: &rtBlue, alpha: &rtAlpha)
        let rtLuminance = 0.2126 * rtRed + 0.7152 * rtGreen + 0.0722 * rtBlue
        return rtLuminance > 0.55 ? UIColor.black : UIColor.white
    }

    private static func rtTextTexture(
        rtText: String,
        rtLineCount: Int,
        rtBackground: UIColor,
        rtForeground: UIColor
    ) -> UIImage {
        let rtHeight: CGFloat = 256
        let rtWidth = min(max(rtHeight * 2.2, 96), 2048)
        let rtSize = CGSize(width: rtWidth, height: rtHeight)
        let rtFormat = UIGraphicsImageRendererFormat()
        rtFormat.scale = 1
        rtFormat.opaque = false
        let rtRenderer = UIGraphicsImageRenderer(size: rtSize, format: rtFormat)
        return rtRenderer.image { rtContext in
            let rtCG = rtContext.cgContext
            rtBackground.setFill()
            rtCG.fill(CGRect(origin: .zero, size: rtSize))
            let rtParagraph = NSMutableParagraphStyle()
            rtParagraph.alignment = .center
            rtParagraph.lineBreakMode = .byWordWrapping
            var rtFontSize: CGFloat = min(rtHeight * 0.62 / CGFloat(max(rtLineCount, 1)), 150)
            var rtAttributes: [NSAttributedString.Key: Any] = [:]
            var rtTextRect = CGRect.zero
            repeat {
                rtAttributes = [
                    .font: UIFont.systemFont(ofSize: rtFontSize, weight: .semibold),
                    .foregroundColor: rtForeground,
                    .paragraphStyle: rtParagraph
                ]
                let rtBounding = (rtText as NSString).boundingRect(
                    with: CGSize(width: rtSize.width * 0.92, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: rtAttributes,
                    context: nil
                )
                rtTextRect = CGRect(
                    x: rtSize.width * 0.04,
                    y: (rtSize.height - rtBounding.height) / 2,
                    width: rtSize.width * 0.92,
                    height: rtBounding.height
                )
                if rtTextRect.height <= rtSize.height * 0.92 { break }
                rtFontSize -= 2
            } while rtFontSize > 10
            (rtText as NSString).draw(in: rtTextRect, withAttributes: rtAttributes)
        }
    }

    private static func rtRotate90(_ rtImage: UIImage) -> UIImage {
        let rtFormat = UIGraphicsImageRendererFormat()
        rtFormat.scale = 1
        rtFormat.opaque = false
        let rtSize = CGSize(width: rtImage.size.height, height: rtImage.size.width)
        let rtRenderer = UIGraphicsImageRenderer(size: rtSize, format: rtFormat)
        return rtRenderer.image { rtContext in
            let rtCG = rtContext.cgContext
            rtCG.translateBy(x: rtSize.width / 2, y: rtSize.height / 2)
            rtCG.rotate(by: .pi / 2)
            rtImage.draw(in: CGRect(
                x: -rtImage.size.width / 2,
                y: -rtImage.size.height / 2,
                width: rtImage.size.width,
                height: rtImage.size.height
            ))
        }
    }
}

struct RTARCaptureGeometry {
    let rtViewportSize: CGSize
    let rtDisplayTransform: CGAffineTransform
    let rtInverseViewProjection: simd_float4x4
    let rtCameraPosition: SIMD3<Float>
    let rtOrientation: UIInterfaceOrientation
    let rtPlanePoint: SIMD3<Float>
    let rtPlaneNormal: SIMD3<Float>
    let rtCameraTransform: simd_float4x4
    let rtViewProjection: simd_float4x4
}
