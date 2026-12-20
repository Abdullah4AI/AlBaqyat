import XCTest
import CoreText
import UIKit
import UniformTypeIdentifiers
@testable import Baqyat

@MainActor
final class ImageSharingTests: XCTestCase {
    func testShareFooterUsesCurrentAppVersionAndFitsEveryLanguageAndPage() throws {
        let arabic = Array(repeating: "نص تجريبي للتحقق من تذييل المشاركة دون تغيير المحتوى.", count: 24)
            .joined(separator: "\n")
        let source = "مرجع اختبار، الإصدار الأصلي 4.0"
        let entry = fixture(arabic: arabic, source: source)
        let version = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        XCTAssertFalse(version.isEmpty)
        let expectedBranding: [(AppLanguage, String)] = [
            (.ar, "الباقيات الصالحات · الإصدار \(version)"),
            (.en, "AlBaqyat AlSalehat · Version \(version)"),
            (.fr, "AlBaqyat AlSalehat · Version \(version)")
        ]
        for (language, expected) in expectedBranding {
            for format in DhikrImageRenderer.CardFormat.allCases {
                let document = try DhikrImageRenderer.layout(
                    entry: entry, title: "اختبار تذييل المشاركة", languageCode: language.code, format: format)
                XCTAssertGreaterThan(document.pages.count, 1)
                XCTAssertEqual(document.arabicText, arabic)
                XCTAssertEqual(document.sourceText, source)
                XCTAssertTrue(document.fullText.hasSuffix(source), "Source-edition references must remain unchanged.")
                XCTAssertFalse(document.fullText.contains(expected), "App branding must remain outside the source content.")
                try assertContiguousContent(document)
                for index in document.pages.indices {
                    let footer = DhikrImageRenderer.footerLayout(
                        languageCode: language.code, format: format, pageIndex: index, pageCount: document.pages.count)
                    XCTAssertEqual(footer.branding.string, expected)
                    XCTAssertFalse(footer.branding.string.contains("الأصلي"))
                    XCTAssertEqual(footer.pageNumber.string, "\(index + 1) / \(document.pages.count)")
                    try assertFooterFits(footer, format: format, language: language)
                    try autoreleasepool {
                        let image = try DhikrImageRenderer.image(for: document, pageIndex: index)
                        XCTAssertEqual(image.cgImage?.width, Int(format.size.width))
                        XCTAssertEqual(image.cgImage?.height, Int(format.size.height))
                        if index == 0 || index == document.pages.count - 1 {
                            let attachment = XCTAttachment(image: image)
                            attachment.name = String(format: "share-branding-current-%@-%@-page-%03d",
                                                     language.code, format.rawValue, index + 1)
                            attachment.lifetime = .keepAlways
                            add(attachment)
                        }
                    }
                }
                // The renderer permits up to 500 pages; even the longest page label must fit.
                let lastPossibleFooter = DhikrImageRenderer.footerLayout(
                    languageCode: language.code, format: format, pageIndex: 499, pageCount: 500)
                XCTAssertEqual(lastPossibleFooter.branding.string, expected)
                XCTAssertEqual(lastPossibleFooter.pageNumber.string, "500 / 500")
                try assertFooterFits(lastPossibleFooter, format: format, language: language)
            }
        }
    }

    func testBundledArabicEnglishFrenchCardsExportReviewablePNGs() async throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json"))
        let catalog = try Catalog.load(from: url)
        let entry = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-19" })
        for code in ["ar", "en", "fr"] {
            for format in DhikrImageRenderer.CardFormat.allCases {
                let document = try DhikrImageRenderer.layout(entry: entry, title: entry.title,
                                                            languageCode: code, format: format)
                XCTAssertEqual(document.arabicText, entry.readingText)
                XCTAssertEqual(document.sourceText, entry.source)
                XCTAssertTrue(document.fullText.hasPrefix(entry.title + "\n" + entry.readingText))
                XCTAssertFalse(document.fullText.contains("النص العربي"))
                if code != "ar" {
                    XCTAssertNotNil(document.translationText)
                    XCTAssertEqual(document.translationText, entry.translatedText(for: code))
                }
                try assertContiguousContent(document)
                let exported = try await DhikrImageRenderer.export(document)
                defer { exported.removeTemporaryFiles() }
                XCTAssertEqual(exported.urls.count, document.pages.count)
                for (index, url) in exported.urls.enumerated() {
                    let image = try XCTUnwrap(UIImage(contentsOfFile: url.path))
                    XCTAssertEqual(image.cgImage?.width, Int(format.size.width))
                    XCTAssertEqual(image.cgImage?.height, Int(format.size.height))
                    let attachment = XCTAttachment(image: image)
                    attachment.name = String(format: "share-real-export-%@-%@-page-%03d",
                                             code, format.rawValue, index + 1)
                    attachment.lifetime = .keepAlways
                    add(attachment)
                }
            }
        }
    }

    func testSplitComponentsShareOnlyTheirSelectedReadingAndExportReviewablePNGs() async throws {
        let catalogURL = try XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json"))
        let catalog = try Catalog.load(from: catalogURL)
        let version = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        XCTAssertFalse(version.isEmpty)
        XCTAssertEqual(catalog.entries.count, 887, "Presentation components must not replace the original corpus.")
        let source = "أخرجه النسائي في الكبرى (10588)."
        var exportedImageCount = 0

        for parentID in ["zekr-493", "zekr-494"] {
            let parent = try XCTUnwrap(catalog.entries.first { $0.id == parentID })
            let originalLines = parent.readingText.components(separatedBy: "\n")
            XCTAssertEqual(originalLines.count, 4)
            let triadReading = originalLines.prefix(3).joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let tahlilReading = try XCTUnwrap(originalLines.last)
            let triad = try XCTUnwrap(catalog.availableEntries.first { $0.id == parentID + "-triad" })

            for part in ["triad", "tahlil"] {
                let entry = try XCTUnwrap(catalog.availableEntries.first { $0.id == parentID + "-" + part })
                let isTriad = part == "triad"
                XCTAssertEqual(entry.splitComponentRole, isTriad ? .triad : .tahlil)
                XCTAssertEqual(entry.targetCount, 100)
                let expectedArabic = isTriad ? triadReading : tahlilReading

                for language in AppLanguage.allCases {
                    let triadInstruction = try XCTUnwrap(language.splitCountingInstruction(for: triad))
                    let expectedTranslation: String?
                    if language.isArabic {
                        expectedTranslation = nil
                    } else {
                        let originalTranslation = try XCTUnwrap(parent.translatedText(for: language.code))
                        let translatedReadings = Array(originalTranslation.components(separatedBy: "\n").suffix(4))
                        XCTAssertEqual(translatedReadings.count, 4)
                        expectedTranslation = isTriad
                            ? translatedReadings.prefix(3).joined(separator: "\n")
                            : translatedReadings.last
                    }

                    for format in DhikrImageRenderer.CardFormat.allCases {
                        let document = try DhikrImageRenderer.layout(
                            entry: entry, title: entry.title, languageCode: language.code, format: format)
                        XCTAssertEqual(document.arabicText, expectedArabic)
                        XCTAssertEqual(document.translationText, expectedTranslation)
                        XCTAssertEqual(document.sourceText, source)
                        XCTAssertTrue(document.fullText.hasSuffix(source))
                        XCTAssertFalse(document.fullText.contains(parent.readingText),
                                       "An image must not recombine the original four-formula bundle.")
                        XCTAssertFalse(document.fullText.contains(parent.text))
                        if isTriad {
                            XCTAssertFalse(document.fullText.contains(tahlilReading))
                            XCTAssertEqual(document.fullText.components(separatedBy: triadInstruction).count - 1, 1)
                        } else {
                            // Compare each complete formula; tahlil legitimately contains 'له الحمد'.
                            for formula in originalLines.prefix(3) {
                                XCTAssertFalse(document.fullText.contains(formula.trimmingCharacters(in: .whitespaces)))
                            }
                            XCTAssertNil(language.splitCountingInstruction(for: entry))
                            XCTAssertFalse(document.fullText.contains(triadInstruction))
                        }
                        if !language.isArabic {
                            XCTAssertTrue(document.fullText.contains(try XCTUnwrap(expectedTranslation)))
                            XCTAssertFalse(document.fullText.contains(try XCTUnwrap(parent.translatedText(for: language.code))))
                        }
                        try assertContiguousContent(document)
                        XCTAssertEqual(document.pages.count, 1, "These reviewed component readings must fit a complete share card.")
                        let footer = DhikrImageRenderer.footerLayout(
                            languageCode: language.code, format: format, pageIndex: 0, pageCount: document.pages.count)
                        XCTAssertEqual(footer.branding.string,
                                       "\(language.appDisplayName) · \(language.text("الإصدار", "Version", "Version")) \(version)")
                        try assertFooterFits(footer, format: format, language: language)

                        // Export and decode the actual files for both morning parts in all six layouts.
                        guard parentID == "zekr-493" else { continue }
                        let exported = try await DhikrImageRenderer.export(document)
                        defer { exported.removeTemporaryFiles() }
                        XCTAssertEqual(exported.urls.count, document.pages.count)
                        for (index, url) in exported.urls.enumerated() {
                            let data = try Data(contentsOf: url)
                            XCTAssertEqual(Array(data.prefix(8)), [137, 80, 78, 71, 13, 10, 26, 10])
                            let image = try XCTUnwrap(UIImage(data: data))
                            XCTAssertEqual(image.cgImage?.width, Int(format.size.width))
                            XCTAssertEqual(image.cgImage?.height, Int(format.size.height))
                            let attachment = XCTAttachment(image: image)
                            attachment.name = String(format: "split-share-%@-%@-%@-page-%03d",
                                                     part, language.code, format.rawValue, index + 1)
                            attachment.lifetime = .keepAlways
                            add(attachment)
                            exportedImageCount += 1
                        }
                    }
                }
            }
        }
        XCTAssertEqual(exportedImageCount, 12)
    }

    func testSelectedEntriesProduceDistinctCompleteArabicCardsWithoutHelperCaptions() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json"))
        let catalog = try Catalog.load(from: url)
        let entries = try ["zekr-19", "zekr-95"].map { id in
            try XCTUnwrap(catalog.entries.first { $0.id == id })
        }
        var documents: [DhikrImageRenderer.Document] = []
        var renderedCards: [Data] = []
        for entry in entries {
            let source = try XCTUnwrap(entry.source)
            let document = try DhikrImageRenderer.layout(entry: entry, title: entry.title, languageCode: "ar")
            XCTAssertTrue(document.fullText.hasPrefix(entry.title + "\n" + entry.readingText))
            XCTAssertTrue(document.fullText.hasSuffix(source))
            XCTAssertEqual(document.arabicText, entry.readingText)
            XCTAssertEqual(document.sourceText, source)
            XCTAssertFalse(document.fullText.contains("النص العربي"))
            XCTAssertEqual(document.pages.count, 1)
            try assertContiguousContent(document)
            let image = try DhikrImageRenderer.image(for: document, pageIndex: 0)
            renderedCards.append(try XCTUnwrap(image.pngData()))
            documents.append(document)
        }
        XCTAssertNotEqual(documents[0].arabicText, documents[1].arabicText)
        XCTAssertNotEqual(documents[0].sourceText, documents[1].sourceText)
        XCTAssertNotEqual(documents[0].fullText, documents[1].fullText)
        XCTAssertNotEqual(renderedCards[0], renderedCards[1])
    }

    func testLongestBundledEntryAndItsSourceAreCompleteOnEveryPage() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json"))
        let catalog = try Catalog.load(from: url)
        let entry = try XCTUnwrap(catalog.entries.max {
            $0.readingText.utf16.count + ($0.source?.utf16.count ?? 0)
                < $1.readingText.utf16.count + ($1.source?.utf16.count ?? 0)
        })
        let document = try DhikrImageRenderer.layout(entry: entry, title: entry.title, languageCode: "ar")
        XCTAssertEqual(document.arabicText, entry.readingText)
        XCTAssertTrue(document.fullText.contains(entry.readingText))
        if let source = entry.source, !source.isEmpty { XCTAssertTrue(document.fullText.contains(source)) }
        try assertContiguousContent(document)
        for index in document.pages.indices {
            try autoreleasepool {
                let image = try DhikrImageRenderer.image(for: document, pageIndex: index)
                if index == 0 || index == document.pages.count - 1 {
                    let attachment = XCTAttachment(image: image)
                    attachment.name = String(format: "share-longest-%@-page-%03d", entry.id, index + 1)
                    attachment.lifetime = .keepAlways
                    add(attachment)
                }
            }
        }
    }

    // Synthetic prose tests typography without fabricating devotional quotations.
    func testLongArabicAndCitationAreFullyPaginated() throws {
        let arabic = Array(repeating: "هٰذَا نَصٌّ تَجْرِيبِيٌّ لِفَحْصِ تَنْسِيقِ الْعَرَبِيَّةِ وَاتِّصَالِ الْحُرُوفِ.\n", count: 90).joined()
        let source = Array(repeating: "مرجع اختبار طويل: الكتاب التجريبي، الصفحة ١٢٣، الإصدار الثاني.\n", count: 35).joined()
        let entry = fixture(arabic: arabic, source: source)
        for format in DhikrImageRenderer.CardFormat.allCases {
            let document = try DhikrImageRenderer.layout(entry: entry, title: "عنوان اختبار",
                                                       languageCode: "ar", format: format)

            XCTAssertGreaterThan(document.pages.count, 3)
            XCTAssertEqual(document.arabicText, arabic)
            XCTAssertEqual(document.sourceText, source)
            XCTAssertTrue(document.fullText.hasPrefix("عنوان اختبار\n" + arabic))
            XCTAssertTrue(document.fullText.hasSuffix(source))
            XCTAssertFalse(document.fullText.contains("النص العربي"))
            try assertContiguousContent(document)
            // Render every page as a second validation of its measured Core Text range.
            for index in document.pages.indices {
                try autoreleasepool {
                    let image = try DhikrImageRenderer.image(for: document, pageIndex: index)
                    XCTAssertEqual(image.cgImage?.width, Int(format.size.width))
                    XCTAssertEqual(image.cgImage?.height, Int(format.size.height))
                }
            }
        }
    }

    func testEnglishAndFrenchAccentsAndArabicRemainUnchanged() throws {
        let english = Array(repeating: "A complete test sentence with café, naïve, coöperate and résumé.\n", count: 45).joined()
        let french = Array(repeating: "Texte d’essai : l’été, déjà, cœur, français, où, Noël et élève.\n", count: 45).joined()
        let arabic = "نَصٌّ عَرَبِيٌّ تَجْرِيبِيٌّ بِالتَّشْكِيلِ."
        let entry = fixture(arabic: arabic, source: "مرجع اختبار فقط", translations: ["en": english, "fr": french])

        for (code, expected) in [("en-US", english), ("fr_FR", french)] {
            let document = try DhikrImageRenderer.layout(entry: entry, title: "اختبار", languageCode: code, format: .story)
            XCTAssertEqual(document.arabicText, arabic)
            XCTAssertEqual(document.translationText, expected)
            XCTAssertTrue(document.includesTranslation)
            XCTAssertFalse(document.requestedTranslationUnavailable)
            XCTAssertTrue(document.fullText.contains(arabic))
            XCTAssertTrue(document.fullText.contains(expected))
            try assertContiguousContent(document)
            let lastImage = try DhikrImageRenderer.image(for: document, pageIndex: document.pages.count - 1)
            XCTAssertEqual(lastImage.cgImage?.width, 1080)
            XCTAssertEqual(lastImage.cgImage?.height, 1920)
        }
    }

    func testUnavailableTranslationFallsBackExplicitlyToArabic() throws {
        let document = try DhikrImageRenderer.layout(entry: fixture(arabic: "نص للاختبار", source: nil),
                                                   title: "اختبار", languageCode: "fr")
        XCTAssertNil(document.translationText)
        XCTAssertFalse(document.includesTranslation)
        XCTAssertTrue(document.requestedTranslationUnavailable)
        XCTAssertEqual(document.arabicText, "نص للاختبار")
        XCTAssertTrue(document.fullText.hasPrefix("اختبار\nنص للاختبار"))
        XCTAssertFalse(document.fullText.contains("النص العربي"))
        XCTAssertTrue(document.fullText.contains("Aucune référence supplémentaire"))
        try assertContiguousContent(document)
    }

    func testSourceLabelAndMissingSourceSentenceFollowTheImageLanguage() throws {
        let labels = ["ar": "المصدر", "en": "Source", "fr": "Source"]
        let missing = [
            "ar": "لا يوجد مرجع إضافي في بيانات المصدر.",
            "en": "No additional citation was supplied in the original content.",
            "fr": "Aucune référence supplémentaire ne figure dans le contenu original."
        ]
        let sourceText = "مرجع اختبار فقط"
        for code in ["ar", "en", "fr"] {
            let withSource = try DhikrImageRenderer.layout(entry: fixture(arabic: "نص للاختبار", source: sourceText),
                                                           title: "اختبار", languageCode: code)
            let lines = withSource.fullText.components(separatedBy: "\n")
            XCTAssertTrue(lines.contains(labels[code]!), "label of \(code)")
            XCTAssertTrue(withSource.fullText.hasSuffix(sourceText), "source ends \(code)")
            XCTAssertFalse(withSource.fullText.contains(missing[code]!), "no sentence \(code)")

            let withoutSource = try DhikrImageRenderer.layout(entry: fixture(arabic: "نص للاختبار", source: nil),
                                                              title: "اختبار", languageCode: code)
            XCTAssertTrue(withoutSource.fullText.hasSuffix(missing[code]!), "sentence ends \(code)")
            if code != "ar" {
                XCTAssertFalse(withoutSource.fullText.contains("لا يوجد مرجع إضافي"), "Arabic leaked \(code)")
                XCTAssertFalse(withSource.fullText.contains("المصدر"), "Arabic label leaked \(code)")
            }
        }
    }

    func testCombiningMarksEmojiAndLongUnbrokenTextAreNotLost() throws {
        let text = Array(repeating: "e\u{301} 👨‍👩‍👧‍👦 " + String(repeating: "W", count: 250) + "\n\n", count: 12).joined()
        let document = try DhikrImageRenderer.layout(entry: fixture(arabic: "نص تجريبي", source: "مرجع"),
                                                   title: text, languageCode: "ar")
        XCTAssertTrue(document.fullText.contains(text))
        try assertContiguousContent(document)
    }

    func testExportWritesActualPNGFilesAndCleansThemUp() async throws {
        let document = try DhikrImageRenderer.layout(entry: fixture(arabic: "نص تجريبي قصير", source: "مرجع اختبار"),
                                                   title: "اختبار المشاركة", languageCode: "ar")
        let exported = try await DhikrImageRenderer.export(document)
        defer { exported.removeTemporaryFiles() }
        XCTAssertEqual(exported.urls.count, document.pages.count)
        for url in exported.urls {
            let data = try Data(contentsOf: url)
            XCTAssertEqual(Array(data.prefix(8)), [137, 80, 78, 71, 13, 10, 26, 10])
            let image = try XCTUnwrap(UIImage(data: data))
            XCTAssertEqual(image.cgImage?.width, 1080)
            XCTAssertEqual(image.cgImage?.height, 1350)
        }
        exported.removeTemporaryFiles()
        XCTAssertFalse(FileManager.default.fileExists(atPath: exported.directory.path))
    }

    func testEmptyInputFailsInsteadOfSharingAnEmptyCard() {
        XCTAssertThrowsError(try DhikrImageRenderer.layout(entry: fixture(arabic: "  \n", source: nil),
                                                          title: "اختبار", languageCode: "ar"))
    }

    func testActivityPayloadProvidesTheActualImageAndKeepsEachExportIndependent() async throws {
        let firstDocument = try DhikrImageRenderer.layout(
            entry: fixture(arabic: "نَصُّ اخْتِبَارٍ أَوَّلُ", source: "مرجع اختبار أول"),
            title: "الصورة الأولى", languageCode: "ar")
        let secondDocument = try DhikrImageRenderer.layout(
            entry: fixture(arabic: "نَصُّ اخْتِبَارٍ ثَانٍ مُخْتَلِفٌ", source: "مرجع اختبار ثان"),
            title: "الصورة الثانية", languageCode: "ar", format: .story)
        let first = try await DhikrImageRenderer.export(firstDocument)
        let second = try await DhikrImageRenderer.export(secondDocument)
        defer { first.removeTemporaryFiles(); second.removeTemporaryFiles() }
        XCTAssertNotEqual(first.directory, second.directory)
        let controller = UIActivityViewController(activityItems: [], applicationActivities: nil)
        var payloads: [Data] = []
        for (exported, title, height) in [(first, "الصورة الأولى", 1350), (second, "الصورة الثانية", 1920)] {
            let url = try XCTUnwrap(exported.urls.first)
            let item = DhikrImageActivityItem(url: url, title: title)
            XCTAssertTrue(item.activityViewControllerPlaceholderItem(controller) is UIImage)
            XCTAssertEqual(item.activityViewController(controller, dataTypeIdentifierForActivityType: .saveToCameraRoll), UTType.png.identifier)
            for activity: UIActivity.ActivityType? in [nil, .saveToCameraRoll, .copyToPasteboard] {
                let image = try XCTUnwrap(item.activityViewController(controller, itemForActivityType: activity) as? UIImage)
                XCTAssertEqual(image.cgImage?.width, 1080)
                XCTAssertEqual(image.cgImage?.height, height)
                XCTAssertEqual(image.pngData(), UIImage(contentsOfFile: url.path)?.pngData())
            }
            let metadata = try XCTUnwrap(item.activityViewControllerLinkMetadata(controller))
            XCTAssertEqual(metadata.title, title)
            XCTAssertNotNil(metadata.imageProvider)
            payloads.append(try Data(contentsOf: url))
        }
        XCTAssertNotEqual(payloads[0], payloads[1])
        second.removeTemporaryFiles()
        XCTAssertNotNil(UIImage(contentsOfFile: try XCTUnwrap(first.urls.first).path),
                        "Cleaning a later export must not invalidate an earlier activity's image.")
    }

    func testPhotosUsageDescriptionRequestsAdditionOnly() {
        XCTAssertNotNil(Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryAddUsageDescription") as? String)
        XCTAssertNil(Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryUsageDescription"),
                     "Image sharing does not need to read the user's photo library.")
    }

    func testActivityRetainsItsExactFilesUntilItsLastConsumerReleasesThem() async throws {
        let document = try DhikrImageRenderer.layout(
            entry: fixture(arabic: "نص تجريبي لاختبار بقاء الملف", source: nil),
            title: "اختبار", languageCode: "ar")
        let exported = try await DhikrImageRenderer.export(document)
        let url = try XCTUnwrap(exported.urls.first)
        var presentation: SharedDhikrImages? = SharedDhikrImages(exported: exported, title: "اختبار")
        var item: DhikrImageActivityItem? = DhikrImageActivityItem(url: url, title: "اختبار", lifetime: presentation)
        presentation = nil
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let controller = UIActivityViewController(activityItems: [], applicationActivities: nil)
        XCTAssertNotNil(item?.activityViewController(controller, itemForActivityType: .saveToCameraRoll) as? UIImage)
        item = nil
        XCTAssertFalse(FileManager.default.fileExists(atPath: exported.directory.path))
    }

    private func assertFooterFits(_ footer: DhikrImageRenderer.FooterLayout,
                                  format: DhikrImageRenderer.CardFormat, language: AppLanguage,
                                  file: StaticString = #filePath, line: UInt = #line) throws {
        let canvas = CGRect(origin: .zero, size: format.size)
        XCTAssertTrue(canvas.contains(footer.brandingRect), file: file, line: line)
        XCTAssertTrue(canvas.contains(footer.pageNumberRect), file: file, line: line)
        XCTAssertFalse(footer.brandingRect.intersects(footer.pageNumberRect), file: file, line: line)
        let gap = language.isArabic ? footer.brandingRect.minX - footer.pageNumberRect.maxX
            : footer.pageNumberRect.minX - footer.brandingRect.maxX
        XCTAssertGreaterThanOrEqual(gap, 24, file: file, line: line)
        let brandParagraph = try XCTUnwrap(footer.branding.attribute(.paragraphStyle, at: 0, effectiveRange: nil)
            as? NSParagraphStyle, file: file, line: line)
        XCTAssertEqual(brandParagraph.baseWritingDirection, language.isArabic ? .rightToLeft : .leftToRight,
                       file: file, line: line)
        let pageParagraph = try XCTUnwrap(footer.pageNumber.attribute(.paragraphStyle, at: 0, effectiveRange: nil)
            as? NSParagraphStyle, file: file, line: line)
        XCTAssertEqual(pageParagraph.baseWritingDirection, .leftToRight, file: file, line: line)
        for (text, rect) in [(footer.branding, footer.brandingRect), (footer.pageNumber, footer.pageNumberRect)] {
            let framesetter = CTFramesetterCreateWithAttributedString(text)
            let path = CGPath(rect: CGRect(origin: .zero, size: rect.size), transform: nil)
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil)
            XCTAssertEqual(CTFrameGetVisibleStringRange(frame).length, text.length,
                           "Every footer character must fit without clipping.", file: file, line: line)
            XCTAssertEqual(CFArrayGetCount(CTFrameGetLines(frame)), 1,
                           "Footer labels must fit on one line.", file: file, line: line)
        }
    }

    private func assertContiguousContent(_ document: DhikrImageRenderer.Document,
                                         file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(document.pages.map(\.text).joined(), document.fullText, file: file, line: line)
        let text = document.fullText as NSString
        var nextOffset = 0
        for page in document.pages {
            XCTAssertEqual(page.range.location, nextOffset, file: file, line: line)
            XCTAssertGreaterThan(page.range.length, 0, file: file, line: line)
            XCTAssertEqual(text.substring(with: page.range), page.text, file: file, line: line)
            let end = NSMaxRange(page.range)
            let finalCluster = text.rangeOfComposedCharacterSequence(at: end - 1)
            XCTAssertLessThanOrEqual(NSMaxRange(finalCluster), end, file: file, line: line)
            nextOffset = end
        }
        XCTAssertEqual(nextOffset, text.length, file: file, line: line)
    }

    private func fixture(arabic: String, source: String?, translations: [String: String]? = nil) -> DhikrEntry {
        DhikrEntry(id: "test.images", categoryIDs: ["test"], title: "نص تجريبي",
                   text: arabic, source: source, translations: translations)
    }
}
