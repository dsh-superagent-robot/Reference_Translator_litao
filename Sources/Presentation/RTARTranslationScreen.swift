// Architecture: ModelViewUpdate
// Layer: Presentation
import SwiftUI
import AVFoundation
import ARKit

struct RTARTranslationScreen: View {
    @EnvironmentObject private var rtEnvironment: RTAppEnvironment
    @Environment(\.rtTheme) private var rtTheme
    @Environment(\.dismiss) private var rtDismiss
    @Environment(\.scenePhase) private var rtScenePhase

    @State private var rtStatus = "保持稳定，自动识别并贴合译文；双击重新识别"
    @State private var rtBlockCount = 0
    @State private var rtUnsupported = false
    @State private var rtRestartToken = 0
    @State private var rtShowLanguagePicker = false
    @State private var rtPermissionDenied = false
    @State private var rtAuthorized = false

    private var rtTargetLanguage: RTLanguage {
        RTLanguageCatalog.rtLanguage(rtCode: rtEnvironment.rtPreferences.rtPreferences.rtTargetLanguage)
            ?? RTLanguageCatalog.rtLanguage(rtCode: "zh")!
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if rtAuthorized, !rtUnsupported {
                RTARCameraView(
                    rtTargetCode: rtTargetLanguage.rtCode,
                    rtLanguageName: rtTargetLanguage.rtName,
                    rtStatus: $rtStatus,
                    rtBlockCount: $rtBlockCount,
                    rtUnsupported: $rtUnsupported,
                    rtRestartToken: $rtRestartToken
                )
                .ignoresSafeArea()
                LinearGradient(
                    colors: [.black.opacity(0.6), .clear, .black.opacity(0.65)],
                    startPoint: .top, endPoint: .bottom
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
            } else if rtUnsupported {
                rtUnsupportedOverlay
            } else if rtPermissionDenied {
                rtPermissionOverlay
            } else {
                ProgressView("正在准备实时翻译")
                    .tint(.white)
                    .foregroundStyle(.white)
            }

            VStack {
                rtTopBar
                Spacer()
                if !rtPermissionDenied, !rtUnsupported {
                    rtBottomArea
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 22)
        }
        .statusBarHidden(false)
        .navigationBarHidden(true)
        .sheet(isPresented: $rtShowLanguagePicker) {
            RTLanguagePickerSheet(rtIsSource: false)
                .environmentObject(rtEnvironment)
                .onDisappear {
                    rtRestartToken += 1
                }
        }
        .task {
            if !ARWorldTrackingConfiguration.isSupported {
                rtUnsupported = true
                return
            }
            rtCheckPermission()
        }
        .onChange(of: rtScenePhase) { rtPhase in
            if rtPhase == .active { rtCheckPermission() }
        }
    }

    private var rtTopBar: some View {
        HStack(spacing: 10) {
            Button {
                rtDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.black.opacity(0.36)))
            }
            .accessibilityLabel("关闭实时翻译")
            Spacer()
            Text("实时翻译")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
            Spacer()
            Button {
                rtShowLanguagePicker = true
            } label: {
                HStack(spacing: 5) {
                    Text(rtTargetLanguage.rtFlag)
                    Text(rtTargetLanguage.rtName)
                        .font(.system(size: 12, weight: .semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 40)
                .background(Capsule().fill(.black.opacity(0.36)))
            }
            .accessibilityLabel("选择目标语言")
        }
    }

    private var rtBottomArea: some View {
        VStack(spacing: 10) {
            if rtBlockCount > 0 {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                    Text("已贴合 \(rtBlockCount) 个译文")
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.rtHex("#7BE0C4"))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(.black.opacity(0.42)))
            }
            Text(rtStatus)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.88))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(.black.opacity(0.45))
                )
            HStack(spacing: 10) {
                Button {
                    rtRestartToken += 1
                } label: {
                    Label("重新识别", systemImage: "arrow.clockwise")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 42)
                        .background(Capsule().fill(.black.opacity(0.42)))
                }
                .accessibilityIdentifier("ar.restart")
                Button {
                    rtDismiss()
                } label: {
                    Label("返回拍照", systemImage: "camera.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 42)
                        .background(Capsule().fill(Color.rtHex("#0088FF")))
                }
            }
            Text("双击画面可立即重新识别")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    private var rtUnsupportedOverlay: some View {
        VStack(spacing: 14) {
            Image(systemName: "arkit")
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(.white.opacity(0.7))
            Text("当前设备不支持 AR 相机")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
            Text("实时翻译需要支持 ARKit 世界跟踪的设备，请在支持的 iPhone 真机上使用。")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.62))
                .multilineTextAlignment(.center)
            Button("返回拍照") { rtDismiss() }
                .buttonStyle(RTPrimaryButtonStyle())
                .frame(width: 200)
        }
        .padding(28)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.black.opacity(0.65)))
        .padding(.horizontal, 28)
    }

    private var rtPermissionOverlay: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.metering.unknown")
                .font(.system(size: 42))
                .foregroundStyle(.white.opacity(0.75))
            Text("无相机权限")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
            Text("请在系统设置中允许访问相机，然后返回重试。")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.62))
                .multilineTextAlignment(.center)
            Button("打开系统设置") {
                if let rtURL = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(rtURL)
                }
            }
            .buttonStyle(RTPrimaryButtonStyle())
            .frame(width: 220)
            Button("返回") { rtDismiss() }
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(28)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.black.opacity(0.65)))
        .padding(.horizontal, 28)
    }

    private func rtCheckPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            rtPermissionDenied = false
            rtAuthorized = true
        case .notDetermined:
            Task {
                let rtGranted = await AVCaptureDevice.requestAccess(for: .video)
                await MainActor.run {
                    rtPermissionDenied = !rtGranted
                    rtAuthorized = rtGranted
                }
            }
        default:
            rtPermissionDenied = true
            rtAuthorized = false
        }
    }
}
