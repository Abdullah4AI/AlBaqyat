import CoreText
import UIKit

/// A fixed-size card never shrinks devotional text to make it fit. Core Text
/// supplies consecutive UTF-16 ranges, so long text and citations continue on
/// additional pages without ellipses or a lossy character-count approximation.
@MainActor
enum DhikrImageRenderer {
    enum CardFormat: String, CaseIterable, Identifiable {
        case portrait, story

        var id: String { rawValue }
        var size: CGSize { CGSize(width: 1080, height: self == .portrait ? 1350 : 1920) }
        var dimensions: String { self == .portrait ? "1080 × 1350" : "1080 × 1920" }
    }

    struct Page: Identifiable {
        let id: Int
        let range: NSRange
        /// Exact text represented by this page, also used for accessible previews.
        let text: String
    }

    struct Document {
        let format: CardFormat
        let languageCode: String
        let arabicText: String
        let translationText: String?
        let sourceText: String?
        let requestedTranslationUnavailable: Bool
        let pages: [Page]
        fileprivate let attributedText: NSAttributedString

        var fullText: String { attributedText.string }
        var pixelSize: CGSize { format.size }
        var includesTranslation: Bool { translationText != nil }
    }

    struct FooterLayout {
        let branding: NSAttributedString
        let brandingRect: CGRect
        let pageNumber: NSAttributedString
        let pageNumberRect: CGRect
    }

    struct ExportedImages: Identifiable {
        let id = UUID()
        let directory: URL
        let urls: [URL]

        func removeTemporaryFiles() {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    enum RenderingError: LocalizedError {
        case emptyText, tooMuchText, cannotLayOutText, invalidPage, cannotEncodeImage

        var errorDescription: String? {
            switch self {
            case .emptyText: return "لا يوجد نص صالح للمشاركة."
            case .tooMuchText: return "النص طويل جدًا لإنشاء الصور دفعة واحدة. لم يُختصر أي نص."
            case .cannotLayOutText: return "تعذّر توزيع النص كاملًا على الصور. لم تُنشأ صور ناقصة."
            case .invalidPage: return "تعذّر عرض هذه الصفحة."
            case .cannotEncodeImage: return "تعذّر حفظ الصورة. حاول مرة أخرى."
            }
        }
    }

    private static let margin: CGFloat = 76
    private static let topInset: CGFloat = 110
    private static let bottomInset: CGFloat = 100
    private static let ink = UIColor(red: 0.09, green: 0.15, blue: 0.14, alpha: 1)
    private static let teal = UIColor(red: 0.06, green: 0.34, blue: 0.29, alpha: 1)
    private static let paper = UIColor(red: 0.98, green: 0.97, blue: 0.94, alpha: 1)

    static func normalizedLanguageCode(_ code: String) -> String {
        code.replacingOccurrences(of: "_", with: "-").split(separator: "-").first.map(String.init)?.lowercased() ?? "ar"
    }

    static func layout(entry: DhikrEntry, title: String, languageCode: String,
                       format: CardFormat = .portrait) throws -> Document {
        let arabic = entry.readingText
        guard !arabic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RenderingError.emptyText
        }
        let code = normalizedLanguageCode(languageCode)
        let translation = entry.translatedText(for: code)
        let unavailable = code != "ar" && translation == nil
        let content = NSMutableAttributedString(string: "")
        let actualTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? entry.title : title
        append(actualTitle, to: content, font: .systemFont(ofSize: 48, weight: .bold),
               direction: .natural, color: teal, separator: "\n")
        append(arabic, to: content, font: .systemFont(ofSize: 44), direction: .rightToLeft)
        if let translation {
            append(code == "fr" ? "Traduction française" : "English translation", to: content,
                   font: .systemFont(ofSize: 27, weight: .semibold), direction: .leftToRight, color: teal)
            append(translation, to: content, font: .systemFont(ofSize: 37), direction: .leftToRight)
        }
        let language = AppLanguage(rawValue: code) ?? .ar
        if let instruction = language.splitCountingInstruction(for: entry) {
            append(instruction, to: content, font: .systemFont(ofSize: 28),
                   direction: language.isArabic ? .rightToLeft : .leftToRight, color: teal)
        }
        let textDirection: NSWritingDirection = language.isArabic ? .rightToLeft : .leftToRight
        append(language.text("المصدر", "Source", "Source"), to: content,
               font: .systemFont(ofSize: 27, weight: .semibold), direction: textDirection, color: teal)
        let source = entry.source.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        if let source {
            append(source, to: content, font: .systemFont(ofSize: 31), direction: .rightToLeft, separator: "")
        } else {
            append(language.text("لا يوجد مرجع إضافي في بيانات المصدر.",
                                 "No additional citation was supplied in the original content.",
                                 "Aucune référence supplémentaire ne figure dans le contenu original."),
                   to: content, font: .systemFont(ofSize: 31), direction: textDirection, separator: "")
        }

        // Fail explicitly on pathological input instead of silently discarding pages.
        guard content.length <= 1_000_000 else { throw RenderingError.tooMuchText }
        let framesetter = CTFramesetterCreateWithAttributedString(content)
        let path = CGPath(rect: CGRect(origin: .zero, size: bodyRect(for: format).size), transform: nil)
        var pages: [Page] = []
        var offset = 0
        let plainText = content.string as NSString
        while offset < content.length {
            guard pages.count < 500 else { throw RenderingError.tooMuchText }
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: offset, length: 0), path, nil)
            let visible = CTFrameGetVisibleStringRange(frame)
            guard visible.location == offset, visible.length > 0 else { throw RenderingError.cannotLayOutText }
            var end = min(offset + visible.length, content.length)
            // Guard against splitting a surrogate/combining cluster at the page boundary.
            let cluster = plainText.rangeOfComposedCharacterSequence(at: end - 1)
            if NSMaxRange(cluster) > end { end = cluster.location }
            guard end > offset else { throw RenderingError.cannotLayOutText }
            let range = NSRange(location: offset, length: end - offset)
            pages.append(Page(id: pages.count, range: range, text: plainText.substring(with: range)))
            offset = end
        }
        return Document(format: format, languageCode: code,
                        arabicText: arabic, translationText: translation, sourceText: source,
                        requestedTranslationUnavailable: unavailable, pages: pages,
                        attributedText: NSAttributedString(attributedString: content))
    }

    static func image(for document: Document, pageIndex: Int) throws -> UIImage {
        guard document.pages.indices.contains(pageIndex) else { throw RenderingError.invalidPage }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1 // The canvas dimensions are actual exported pixels, independent of the device.
        format.opaque = true
        format.preferredRange = .standard
        let size = document.pixelSize
        let body = bodyRect(for: document.format)
        let page = document.pages[pageIndex]
        let framesetter = CTFramesetterCreateWithAttributedString(document.attributedText)
        let path = CGPath(rect: CGRect(origin: .zero, size: body.size), transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter,
            CFRange(location: page.range.location, length: page.range.length), path, nil)
        let visible = CTFrameGetVisibleStringRange(frame)
        guard visible.location == page.range.location, visible.length == page.range.length else {
            throw RenderingError.cannotLayOutText
        }
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            paper.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            teal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: size.width, height: 12))

            let brandName = (AppLanguage(rawValue: document.languageCode) ?? .ar).appDisplayName
            drawLabel(brandName, in: CGRect(x: margin, y: 42, width: size.width - margin * 2, height: 44),
                      font: .systemFont(ofSize: 34, weight: .bold), color: teal, alignment: .right)
            context.saveGState()
            context.translateBy(x: body.minX, y: body.maxY)
            context.scaleBy(x: 1, y: -1)
            context.textMatrix = .identity
            CTFrameDraw(frame, context)
            context.restoreGState()

            teal.withAlphaComponent(0.30).setFill()
            context.fill(CGRect(x: margin, y: size.height - 72, width: size.width - margin * 2, height: 1))
            let footer = footerLayout(languageCode: document.languageCode, format: document.format,
                                      pageIndex: pageIndex, pageCount: document.pages.count)
            footer.branding.draw(in: footer.brandingRect)
            footer.pageNumber.draw(in: footer.pageNumberRect)
        }
    }

    static func footerLayout(languageCode: String, format: CardFormat,
                             pageIndex: Int, pageCount: Int) -> FooterLayout {
        let language = AppLanguage(rawValue: normalizedLanguageCode(languageCode)) ?? .ar
        let pageWidth: CGFloat = 160
        let gap: CGFloat = 24
        let brandWidth = format.size.width - margin * 2 - pageWidth - gap
        let y = format.size.height - 57
        let brandingRect = CGRect(x: language.isArabic ? margin + pageWidth + gap : margin,
                                  y: y, width: brandWidth, height: 35)
        let pageNumberRect = CGRect(x: language.isArabic ? margin : format.size.width - margin - pageWidth,
                                    y: y, width: pageWidth, height: 35)
        let brandParagraph = NSMutableParagraphStyle()
        brandParagraph.baseWritingDirection = language.isArabic ? .rightToLeft : .leftToRight
        brandParagraph.alignment = language.isArabic ? .right : .left
        let branding = NSAttributedString(
            string: language.shareAttribution(),
            attributes: [.font: UIFont.systemFont(ofSize: 25, weight: .medium),
                         .foregroundColor: teal, .paragraphStyle: brandParagraph])
        let pageParagraph = NSMutableParagraphStyle()
        pageParagraph.baseWritingDirection = .leftToRight
        pageParagraph.alignment = language.isArabic ? .left : .right
        let pageNumber = NSAttributedString(
            string: "\(pageIndex + 1) / \(pageCount)",
            attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 25, weight: .medium),
                         .foregroundColor: ink, .paragraphStyle: pageParagraph])
        return FooterLayout(branding: branding, brandingRect: brandingRect,
                            pageNumber: pageNumber, pageNumberRect: pageNumberRect)
    }

    /// Encode and write one image at a time; do not keep a potentially large
    /// document's full-resolution bitmaps alive for the activity sheet.
    static func export(_ document: Document) async throws -> ExportedImages {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BaqyatImages-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            var urls: [URL] = []
            for index in document.pages.indices {
                try Task.checkCancellation()
                let url = directory.appendingPathComponent(String(format: "AlBaqyat AlSalehat-%03d.png", index + 1))
                try autoreleasepool {
                    let image = try image(for: document, pageIndex: index)
                    guard let data = image.pngData() else { throw RenderingError.cannotEncodeImage }
                    try data.write(to: url, options: .atomic)
                }
                urls.append(url)
                await Task.yield()
            }
            try Task.checkCancellation()
            return ExportedImages(directory: directory, urls: urls)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }

    private static func bodyRect(for format: CardFormat) -> CGRect {
        CGRect(x: margin, y: topInset, width: format.size.width - 2 * margin,
               height: format.size.height - topInset - bottomInset)
    }

    private static func append(_ text: String, to content: NSMutableAttributedString, font: UIFont,
                               direction: NSWritingDirection, color: UIColor? = nil, separator: String = "\n\n") {
        let paragraph = NSMutableParagraphStyle()
        paragraph.baseWritingDirection = direction
        paragraph.alignment = direction == .leftToRight ? .left : (direction == .rightToLeft ? .right : .natural)
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = 10
        paragraph.paragraphSpacing = 12
        content.append(NSAttributedString(string: text + separator, attributes: [
            .font: font, .foregroundColor: color ?? ink, .paragraphStyle: paragraph
        ]))
    }

    private static func drawLabel(_ text: String, in rect: CGRect, font: UIFont,
                                  color: UIColor, alignment: NSTextAlignment) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.baseWritingDirection = .natural
        (text as NSString).draw(in: rect, withAttributes: [
            .font: font, .foregroundColor: color, .paragraphStyle: paragraph
        ])
    }
}
