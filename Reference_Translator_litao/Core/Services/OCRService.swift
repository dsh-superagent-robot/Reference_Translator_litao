import Foundation
import UIKit
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins

// MARK: - OCR

struct OCRResult {
    let text: String
    let confidence: Double
    let lines: [String]
}

enum OCRError: Int, CaseIterable, LocalizedError {
    case network = 0
    case noResult
    case invalidImage
    case languageNotAvailable
    case cameraPresetNotSupported
    case requestFailed
    case serializationError
    case timeout
    case permissionDenied
    case unknown

    var errorDescription: String? {
        switch self {
        case .network: return "网络不可用，无法完成识别。"
        case .noResult: return "未识别到文字，请调整拍摄范围。"
        case .invalidImage: return "图片无效，请重新选择。"
        case .languageNotAvailable: return "该语言暂不支持图片识别。"
        case .cameraPresetNotSupported: return "当前相机画质不可用，请更换后重试。"
        case .requestFailed: return "识别请求失败，请重试。"
        case .serializationError: return "识别结果解析失败。"
        case .timeout: return "识别超时，请重试。"
        case .permissionDenied: return "请允许访问相机与照片后重试。"
        case .unknown: return "识别失败，请重试。"
        }
    }
}

final class OCRService {
    static let shared = OCRService()
    private init() {}

    private let context = CIContext()

    func recognize(image: UIImage, language: AirLanguage?) async throws -> OCRResult {
        guard let cgImage = image.cgImage else { throw OCRError.invalidImage }
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if error != nil {
                    continuation.resume(throwing: OCRError.requestFailed)
                    return
                }
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let sorted = observations.sorted { lhs, rhs in
                    if abs(lhs.boundingBox.midY - rhs.boundingBox.midY) > 0.02 {
                        return lhs.boundingBox.midY > rhs.boundingBox.midY
                    }
                    return lhs.boundingBox.minX < rhs.boundingBox.minX
                }
                let candidates = sorted.compactMap { $0.topCandidates(1).first }
                let lines = candidates.map(\.string).filter { !$0.trimmed.isEmpty }
                guard !lines.isEmpty else {
                    continuation.resume(throwing: OCRError.noResult)
                    return
                }
                let confidence = candidates.map(\.confidence).reduce(0, +) / Float(max(candidates.count, 1))
                continuation.resume(returning: OCRResult(text: lines.joined(separator: "\n"),
                                                       confidence: Double(confidence),
                                                       lines: lines))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            if let language, !language.isAuto {
                request.recognitionLanguages = [SpeechSynthesizer.localeIdentifier(for: language.code)]
            }
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: CGImagePropertyOrientation(image.imageOrientation))
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: OCRError.requestFailed)
            }
        }
    }

    /// 任意四边形裁剪：使用 Core Image + CIPerspectiveCorrection，不使用 CGImage.cropping(to:)。
    func crop(image: UIImage, normalizedQuad points: [CGPoint]) -> UIImage {
        guard points.count == 4, let ciImage = CIImage(image: image) else { return image }
        let extent = ciImage.extent
        func pixel(_ point: CGPoint) -> CGPoint {
            CGPoint(x: extent.minX + point.x * extent.width,
                    y: extent.minY + (1 - point.y) * extent.height)
        }
        let tl = pixel(points[0])
        let tr = pixel(points[1])
        let br = pixel(points[2])
        let bl = pixel(points[3])

        // 退化条件：宽或高 ≤ 10 pt 时不使用四边形。
        let widthTop = hypot(tr.x - tl.x, tr.y - tl.y)
        let widthBottom = hypot(br.x - bl.x, br.y - bl.y)
        let heightLeft = hypot(bl.x - tl.x, bl.y - tl.y)
        let heightRight = hypot(br.x - tr.x, br.y - tr.y)
        if min(widthTop, widthBottom) <= 10 || min(heightLeft, heightRight) <= 10 {
            return image
        }

        let filter = CIFilter.perspectiveCorrection()
        filter.inputImage = ciImage
        filter.topLeft = tl
        filter.topRight = tr
        filter.bottomRight = br
        filter.bottomLeft = bl
        guard let output = filter.outputImage, let cgImage = context.createCGImage(output, from: output.extent) else {
            return image
        }
        let cropped = UIImage(cgImage: cgImage, scale: image.scale, orientation: .up)
        return cropped.scaledToMaxDimension(500)
    }
}

extension UIImage {
    func scaledToMaxDimension(_ maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0 else { return self }
        let ratio = maxDimension / longest
        let newSize = CGSize(width: size.width * ratio, height: size.height * ratio)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    func fixedOrientation() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
