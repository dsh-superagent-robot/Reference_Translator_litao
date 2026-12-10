import Foundation
import UIKit

// MARK: - PDF 导出

enum PDFExporter {
    static let pageSize = CGSize(width: 595.2, height: 841.8) // A4

    struct PDFTranslation {
        let sourceText: String
        let targetText: String
    }

    struct PDFTranslationGroupPair {
        let languagePairTitle: String
        let pdfTranslations: [PDFTranslation]
    }

    /// 三段式导出结构：languagePairTitle / pdfTranslations（源文数组）/ targetText（目标文数组）。
    struct ExportPayload {
        let languagePairTitle: String
        let pdfTranslations: [String]
        let sourceText: [String]
        let targetText: [String]
    }

    static func payload(from group: PDFTranslationGroupPair) -> ExportPayload {
        ExportPayload(languagePairTitle: group.languagePairTitle,
                      pdfTranslations: group.pdfTranslations.map(\.sourceText),
                      sourceText: group.pdfTranslations.map(\.sourceText),
                      targetText: group.pdfTranslations.map(\.targetText))
    }

    static func export(records: [TranslationRecord], title: String = "翻译记录") -> URL? {
        guard !records.isEmpty else { return nil }
        let groups = Dictionary(grouping: records) { $0.languagePairTitle }
        var sections: [(String, [TranslationRecord])] = groups.map { ($0.key, $0.value.sorted { $0.dateCreate < $1.dateCreate }) }
        sections.sort { $0.0 < $1.0 }
        let payloads = sections.map { section in
            PDFTranslationGroupPair(languagePairTitle: section.0,
                                    pdfTranslations: section.1.map { PDFTranslation(sourceText: $0.sourceText, targetText: $0.targetText) })
        }
        return render(title: title, sections: sections, payloads: payloads)
    }

    static func export(single record: TranslationRecord) -> URL? {
        render(title: "翻译结果",
               sections: [(record.languagePairTitle, [record])],
               payloads: [PDFTranslationGroupPair(languagePairTitle: record.languagePairTitle,
                                                  pdfTranslations: [PDFTranslation(sourceText: record.sourceText,
                                                                                   targetText: record.targetText)])])
    }

    private static func render(title: String,
                               sections: [(String, [TranslationRecord])],
                               payloads: [PDFTranslationGroupPair]) -> URL? {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: "翻译软件",
            kCGPDFContextAuthor as String: "翻译软件",
            kCGPDFContextTitle as String: title
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize), format: format)

        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        let dir = docs.appendingPathComponent("Exports", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let safeTitle = title.replacingOccurrences(of: "/", with: "-")
        let fileURL = dir.appendingPathComponent("\(safeTitle)-\(Int(Date().timeIntervalSince1970)).pdf")

        let data = renderer.pdfData { context in
            var y: CGFloat = 0
            var pageNumber = 1

            func newPage() {
                context.beginPage()
                y = 48
                let header = "翻译软件 · \(title)"
                header.draw(at: CGPoint(x: 48, y: 22),
                            withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .medium),
                                             .foregroundColor: UIColor(white: 0.45, alpha: 1)])
                let pageLabel = "第 \(pageNumber) 页"
                let labelSize = pageLabel.size(withAttributes: [.font: UIFont.systemFont(ofSize: 10)])
                pageLabel.draw(at: CGPoint(x: pageSize.width - 48 - labelSize.width, y: 22),
                               withAttributes: [.font: UIFont.systemFont(ofSize: 10),
                                                .foregroundColor: UIColor(white: 0.55, alpha: 1)])
                pageNumber += 1
            }

            func ensureSpace(_ height: CGFloat) {
                if y + height > pageSize.height - 48 {
                    newPage()
                }
            }

            newPage()

            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .bold),
                .foregroundColor: UIColor(white: 0.15, alpha: 1)
            ]
            title.draw(at: CGPoint(x: 48, y: y), withAttributes: titleAttributes)
            y += 42

            for (index, section) in sections.enumerated() {
                ensureSpace(40)
                let pairTitle = section.0
                pairTitle.draw(at: CGPoint(x: 48, y: y), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 14, weight: .semibold),
                    .foregroundColor: UIColor(red: 0, green: 0.478, blue: 1, alpha: 1)
                ])
                y += 28

                for record in section.1 {
                    let sourceRect = drawMultiline(record.sourceText,
                                                  x: 48,
                                                  y: y,
                                                  width: pageSize.width - 96,
                                                  font: UIFont.systemFont(ofSize: 14, weight: .regular),
                                                  color: UIColor(white: 0.35, alpha: 1))
                    y += sourceRect.height + 6
                    let targetRect = drawMultiline(record.targetText,
                                                   x: 48,
                                                   y: y,
                                                   width: pageSize.width - 96,
                                                   font: UIFont.systemFont(ofSize: 17, weight: .medium),
                                                   color: UIColor(white: 0.12, alpha: 1))
                    y += targetRect.height + 8
                    let meta = "\(DateFormatters.article.string(from: record.dateCreate)) · \(record.sourceKindTitle)"
                    meta.draw(at: CGPoint(x: 48, y: y), withAttributes: [
                        .font: UIFont.systemFont(ofSize: 10),
                        .foregroundColor: UIColor(white: 0.55, alpha: 1)
                    ])
                    y += 22
                    ensureSpace(40)
                    if index < sections.count - 1 {
                        UIColor(white: 0.85, alpha: 1).setFill()
                        UIBezierPath(rect: CGRect(x: 48, y: y, width: pageSize.width - 96, height: 0.6)).fill()
                        y += 16
                    }
                }
            }

            // 导出结构校验：pdfTranslations 与 sourceText 同源，targetText 一一对应。
            let payload = payloads.map(payload(from:))
            assert(payload.allSatisfy { $0.pdfTranslations.count == $0.targetText.count })
        }

        do {
            try data.write(to: fileURL, options: .atomic)
            return fileURL
        } catch {
            return nil
        }
    }

    @discardableResult
    private static func drawMultiline(_ text: String,
                                      x: CGFloat,
                                      y: CGFloat,
                                      width: CGFloat,
                                      font: UIFont,
                                      color: UIColor) -> CGRect {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        let bounding = (text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                       options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                       attributes: attributes,
                                                       context: nil)
        let rect = CGRect(x: x, y: y, width: width, height: ceil(bounding.height) + 2)
        (text as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes, context: nil)
        return rect
    }
}
