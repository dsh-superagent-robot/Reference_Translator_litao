// Architecture: ModelViewUpdate
// Layer: Presentation
import Foundation
import UIKit

enum RTPDFExporter {
    static func rtMakePDF(rtRecords: [RTRecord], rtLanguagePairTitle: String) -> URL? {
        guard !rtRecords.isEmpty else { return nil }
        let rtPage = CGRect(x: 0, y: 0, width: 595, height: 842)
        let rtFormat = UIGraphicsPDFRendererFormat()
        rtFormat.documentInfo = [
            kCGPDFContextCreator as String: "翻译软件",
            kCGPDFContextAuthor as String: "翻译软件",
            kCGPDFContextTitle as String: rtLanguagePairTitle
        ]
        let rtRenderer = UIGraphicsPDFRenderer(bounds: rtPage, format: rtFormat)
        let rtData = rtRenderer.pdfData { rtContext in
            rtContext.beginPage()
            var rtY: CGFloat = 56
            let rtTitleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .bold),
                .foregroundColor: UIColor.label
            ]
            rtLanguagePairTitle.draw(at: CGPoint(x: 44, y: rtY), withAttributes: rtTitleAttributes)
            rtY += 46
            let rtSourceAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel
            ]
            let rtTargetAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 15, weight: .regular),
                .foregroundColor: UIColor.label
            ]
            for (rtIndex, rtRecord) in rtRecords.enumerated() {
                let rtSourceRect = (rtRecord.rtSourceText as NSString).boundingRect(
                    with: CGSize(width: rtPage.width - 88, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: rtSourceAttributes,
                    context: nil
                )
                let rtTargetRect = (rtRecord.rtTargetText as NSString).boundingRect(
                    with: CGSize(width: rtPage.width - 88, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: rtTargetAttributes,
                    context: nil
                )
                let rtNeeded = rtSourceRect.height + rtTargetRect.height + 64
                if rtY + rtNeeded > rtPage.height - 56 {
                    rtContext.beginPage()
                    rtY = 56
                }
                let rtIndexLabel = "\(rtIndex + 1). \(RTLanguageCatalog.rtName(rtCode: rtRecord.rtSourceLanguage)) → \(RTLanguageCatalog.rtName(rtCode: rtRecord.rtTargetLanguage))"
                rtIndexLabel.draw(at: CGPoint(x: 44, y: rtY), withAttributes: rtSourceAttributes)
                rtY += 22
                (rtRecord.rtSourceText as NSString).draw(
                    with: CGRect(x: 44, y: rtY, width: rtPage.width - 88, height: rtSourceRect.height),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: rtSourceAttributes,
                    context: nil
                )
                rtY += rtSourceRect.height + 8
                (rtRecord.rtTargetText as NSString).draw(
                    with: CGRect(x: 44, y: rtY, width: rtPage.width - 88, height: rtTargetRect.height),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: rtTargetAttributes,
                    context: nil
                )
                rtY += rtTargetRect.height + 26
            }
        }
        let rtFolder = FileManager.default.temporaryDirectory.appendingPathComponent("TranslationPDFs", isDirectory: true)
        try? FileManager.default.createDirectory(at: rtFolder, withIntermediateDirectories: true)
        let rtSafeName = rtLanguagePairTitle.replacingOccurrences(of: "/", with: "-")
        let rtURL = rtFolder.appendingPathComponent("\(rtSafeName).pdf")
        do {
            try rtData.write(to: rtURL, options: .atomic)
            return rtURL
        } catch {
            return nil
        }
    }
}
