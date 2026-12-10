import Foundation
import AVFoundation
import UIKit
import SwiftUI

@MainActor
final class CameraController: NSObject, ObservableObject {
    enum CameraState: Int {
        case ready = 0
        case accessDenied = 1
        case noDeviceFound = 2
        case notDetermined = 3
    }

    @Published private(set) var state: CameraState = .notDetermined
    @Published private(set) var isRunning = false
    @Published var flashMode: AVCaptureDevice.FlashMode = .off
    @Published private(set) var isUsingFrontCamera = false
    @Published var errorMessage: String?

    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private var currentInput: AVCaptureDeviceInput?
    private var captureCompletion: ((UIImage?) -> Void)?
    private var isConfigured = false

    func prepare() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            state = .notDetermined
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted {
                configure()
            } else {
                state = .accessDenied
            }
        case .denied, .restricted:
            state = .accessDenied
        @unknown default:
            state = .accessDenied
        }
    }

    private func configure() {
        guard !isConfigured else { return }
        guard let device = bestDevice(front: isUsingFrontCamera) else {
            state = .noDeviceFound
            return
        }
        do {
            session.beginConfiguration()
            session.sessionPreset = .photo
            let input = try AVCaptureDeviceInput(device: device)
            guard session.canAddInput(input), session.canAddOutput(photoOutput) else {
                session.commitConfiguration()
                state = .noDeviceFound
                return
            }
            session.addInput(input)
            session.addOutput(photoOutput)
            currentInput = input
            session.commitConfiguration()
            isConfigured = true
            state = .ready
            start()
        } catch {
            state = .noDeviceFound
            errorMessage = error.localizedDescription
        }
    }

    private func bestDevice(front: Bool) -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType] = [.builtInWideAngleCamera, .builtInDualCamera]
        let discovery = AVCaptureDevice.DiscoverySession(deviceTypes: types,
                                                         mediaType: .video,
                                                         position: front ? .front : .back)
        return discovery.devices.first
    }

    func start() {
        guard isConfigured, !session.isRunning else { return }
        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
            Task { @MainActor in self.isRunning = true }
        }
    }

    func stop() {
        guard session.isRunning else { return }
        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async {
            session.stopRunning()
            Task { @MainActor in self.isRunning = false }
        }
    }

    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        guard isConfigured, session.isRunning else {
            completion(nil)
            return
        }
        captureCompletion = completion
        let settings = AVCapturePhotoSettings()
        if currentInput?.device.hasFlash == true, photoOutput.supportedFlashModes.contains(flashMode) {
            settings.flashMode = flashMode
        } else {
            settings.flashMode = .off
        }
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    func cycleFlash() {
        switch flashMode {
        case .off: flashMode = .on
        case .on: flashMode = .auto
        case .auto: flashMode = .off
        @unknown default: flashMode = .off
        }
        Haptics.selection()
    }

    var flashSystemImage: String {
        switch flashMode {
        case .on: return "bolt.fill"
        case .auto: return "bolt.badge.a.fill"
        default: return "bolt.slash.fill"
        }
    }

    var flashTitle: String {
        switch flashMode {
        case .on: return "闪光灯开"
        case .auto: return "闪光灯自动"
        default: return "闪光灯关"
        }
    }

    func flipCamera() {
        guard isConfigured, let current = currentInput else { return }
        isUsingFrontCamera.toggle()
        guard let newDevice = bestDevice(front: isUsingFrontCamera) else {
            isUsingFrontCamera.toggle()
            return
        }
        session.beginConfiguration()
        session.removeInput(current)
        do {
            let newInput = try AVCaptureDeviceInput(device: newDevice)
            if session.canAddInput(newInput) {
                session.addInput(newInput)
                currentInput = newInput
            } else {
                session.addInput(current)
            }
        } catch {
            session.addInput(current)
        }
        session.commitConfiguration()
        Haptics.light()
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(_ output: AVCapturePhotoOutput,
                                 didFinishProcessingPhoto photo: AVCapturePhoto,
                                 error: Error?) {
        let image: UIImage? = {
            guard error == nil, let data = photo.fileDataRepresentation(), let raw = UIImage(data: data) else { return nil }
            return raw.fixedOrientation()
        }()
        Task { @MainActor in
            let completion = self.captureCompletion
            self.captureCompletion = nil
            completion?(image)
        }
    }
}

// MARK: - 预览层

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        uiView.previewLayer.session = session
    }
}

struct IdentifiableImage: Identifiable {
    let id = UUID()
    let image: UIImage
}
