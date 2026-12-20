import XCTest
@testable import Baqyat

final class TranslationTests: XCTestCase {
    func testSharedTextUsesCurrentAppVersionAndPreservesContentInEveryLanguage() throws {
        let version = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        XCTAssertFalse(version.isEmpty)
        let source = "مرجع اختبار، الإصدار الأصلي 4.0"
        let fixture = translatedFixture()
        let entry = DhikrEntry(id: fixture.id, categoryIDs: fixture.categoryIDs, title: fixture.title,
                               text: fixture.text, source: source, translations: fixture.translations)
        for language in AppLanguage.allCases {
            let shared = language.sharingText(for: entry, title: "عنوان المشاركة")
            XCTAssertTrue(shared.hasPrefix("عنوان المشاركة\n\n" + entry.readingText))
            XCTAssertTrue(shared.contains(source), "A citation's edition is content, not the app version.")
            XCTAssertTrue(shared.hasSuffix("\(language.appDisplayName) · \(language.text("الإصدار", "Version", "Version")) \(version)"))
            if language.isArabic {
                XCTAssertFalse(shared.contains(fixture.translations!["en"]!))
                XCTAssertFalse(shared.contains(fixture.translations!["fr"]!))
            } else {
                XCTAssertTrue(shared.contains(try XCTUnwrap(entry.translatedText(for: language.code))))
            }
            XCTAssertFalse(shared.contains("Source: Baqyat, original edition"))
            XCTAssertFalse(shared.contains("Source : Baqyat, édition originale"))
            XCTAssertFalse(shared.contains("المصدر: تطبيق الباقيات، الإصدار"))
        }
        let untranslated = DhikrEntry(id: "untranslated", categoryIDs: ["sample"], title: "عنوان", text: "نص اختبار")
        XCTAssertTrue(AppLanguage.en.sharingText(for: untranslated).contains("Translation unavailable; the original Arabic is shown."))
        XCTAssertTrue(AppLanguage.fr.sharingText(for: untranslated).contains("Traduction indisponible ; le texte arabe original est affiché."))
    }

    func testShareAttributionTracksBundleVersionAndDoesNotInventMissingVersion() throws {
        for version: String? in ["2.3.4", "12.34.567", nil, " \n "] {
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent("BaqyatVersionTest-\(UUID().uuidString).bundle", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: directory) }
            var info: [String: Any] = ["CFBundleIdentifier": "test.baqyat.\(UUID().uuidString)",
                                       "CFBundlePackageType": "BNDL", "CFBundleVersion": "987"]
            info["CFBundleShortVersionString"] = version
            let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            try data.write(to: directory.appendingPathComponent("Info.plist"))
            let bundle = try XCTUnwrap(Bundle(url: directory))
            for language in AppLanguage.allCases {
                let actual = language.shareAttribution(bundle: bundle)
                if let version, !version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    XCTAssertEqual(actual, "\(language.appDisplayName) · \(language.text("الإصدار", "Version", "Version")) \(version)")
                } else {
                    XCTAssertEqual(actual, language.appDisplayName, "Missing metadata must not become a stale or invented version.")
                }
                XCTAssertFalse(actual.contains("987"), "The marketing version is distinct from the build number.")
                XCTAssertTrue(language.sharingText(for: translatedFixture(), bundle: bundle).hasSuffix(actual))
            }
        }
    }

    func testLegacyCatalogDecodesWithoutTranslationFields() throws {
        let legacy = Data("""
        {"schemaVersion":1,"categories":[{"id":"sample","title":"اختبار"}],
         "entries":[{"id":"entry","categoryIDs":["sample"],"title":"عنوان اختبار","text":"نص تجريبي"}]}
        """.utf8)
        let catalog = try JSONDecoder().decode(Catalog.self, from: legacy)
        try catalog.validate()
        XCTAssertNil(catalog.categories[0].translations)
        XCTAssertNil(catalog.entries[0].translations)
        XCTAssertEqual(catalog.categories[0].title(for: "en"), "اختبار")
        XCTAssertNil(catalog.entries[0].translatedText(for: "fr"))
    }

    func testTranslationLookupHandlesRegionalCodesAndMissingText() {
        let entry = translatedFixture()
        XCTAssertEqual(entry.translatedText(for: "en-US"), entry.translations?["en"])
        XCTAssertEqual(entry.translatedText(for: " FR_fr "), entry.translations?["fr"])
        XCTAssertNil(entry.translatedText(for: "ar-SA"), "Arabic remains the separate original reading text.")
        XCTAssertNil(entry.translatedText(for: "de"), "A missing translation must not be substituted or invented.")
        XCTAssertNil(entry.translatedText(for: ""))

        let empty = DhikrEntry(id: "blank", categoryIDs: ["sample"], title: "اختبار", text: "نص تجريبي",
                               translations: ["en": " \n "])
        XCTAssertNil(empty.translatedText(for: "en"))
        let category = DhikrCategory(id: "sample", title: "المكتبة", translations: ["en": "Library", "fr": "Bibliothèque"])
        XCTAssertEqual(category.title(for: "en_GB"), "Library")
        XCTAssertEqual(category.title(for: "fr-FR"), "Bibliothèque")
        XCTAssertEqual(category.title(for: "ar"), "المكتبة")
        XCTAssertEqual(category.title(for: "de"), "المكتبة")
    }

    func testTranslationsRoundTripWithoutChangingOriginalOrTranslation() throws {
        let entry = translatedFixture()
        let encoded = try JSONEncoder().encode(entry)
        let decoded = try JSONDecoder().decode(DhikrEntry.self, from: encoded)
        XCTAssertEqual(decoded, entry)
        XCTAssertEqual(decoded.text, "نَصُّ اخْتِبَارٍ")
        XCTAssertEqual(decoded.readingText, "نَصُّ اخْتِبَارٍ")
        XCTAssertEqual(decoded.translatedText(for: "fr"), "La bibliothèque est ouverte.\nUn exemple : café, cœur et œil.")
        XCTAssertFalse(decoded.sharingText.contains("bibliothèque"), "Existing Arabic sharing does not silently add a language.")
    }

    func testCatalogRejectsUnsupportedOrBlankPresentTranslations() {
        let category = DhikrCategory(id: "sample", title: "اختبار")
        for translations in [["en": " \n "], ["de": "Beispiel"], ["en-US": "Sample"]] {
            let entry = DhikrEntry(id: "sample.entry", categoryIDs: ["sample"], title: "اختبار", text: "نص تجريبي",
                                   translations: translations)
            let catalog = Catalog(schemaVersion: 1, categories: [category], entries: [entry])
            XCTAssertThrowsError(try catalog.validate(), "Stored language keys are canonical en/fr and values must be available.")
        }
        let invalidCategory = DhikrCategory(id: "sample", title: "اختبار", translations: ["fr": ""])
        let catalog = Catalog(schemaVersion: 1, categories: [invalidCategory], entries: [translatedFixture()])
        XCTAssertThrowsError(try catalog.validate())
    }

    func testSearchFindsTranslatedTextAndPreservesAuthoredCategoryOrder() {
        let translated = translatedFixture()
        let second = DhikrEntry(id: "second", categoryIDs: ["sample"], title: "الثاني", text: "اختبار ثان")
        let category = DhikrCategory(id: "sample", title: "اختبار", entryIDs: ["second", translated.id],
                                     translations: ["en": "Test", "fr": "Essai"])
        let catalog = Catalog(schemaVersion: 1, categories: [category], entries: [translated, second])
        XCTAssertEqual(catalog.search("library").map(\.id), [translated.id])
        XCTAssertEqual(catalog.search("BIBLIOTHEQUE").map(\.id), [translated.id])
        XCTAssertEqual(catalog.search("cafe").map(\.id), [translated.id])
        XCTAssertEqual(catalog.search("نص اختبار").map(\.id), [translated.id])
        XCTAssertTrue(catalog.search(" \n ").isEmpty)
        XCTAssertEqual(catalog.entries(in: "sample").map(\.id), ["second", translated.id])
        XCTAssertEqual(translated.translatedText(for: "fr"), catalog.entries[0].translatedText(for: "fr"))
    }

    func testBundledTranslationsMatchRecoveredCoverageAndKeepSourceGaps() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json"))
        let catalog = try Catalog.load(from: url)
        XCTAssertEqual(catalog.categories.count, 608)
        XCTAssertEqual(catalog.entries.count, 887)
        XCTAssertEqual(catalog.entries.filter { $0.translatedText(for: "en") != nil }.count, 831)
        XCTAssertEqual(catalog.entries.filter { $0.translatedText(for: "fr") != nil }.count, 832)
        XCTAssertEqual(catalog.categories.filter { $0.translations?["en"] != nil }.count, 608)
        XCTAssertEqual(catalog.categories.filter { $0.translations?["fr"] != nil }.count, 608)
        XCTAssertEqual(catalog.category(id: "category-137")?.title(for: "en"), "The morning")
        XCTAssertEqual(catalog.category(id: "category-137")?.title(for: "fr"), "Le matin")
        let untranslated = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-3013" })
        XCTAssertNil(untranslated.translatedText(for: "en"))
        XCTAssertNil(untranslated.translatedText(for: "fr"))
        XCTAssertFalse(untranslated.readingText.isEmpty)
    }

    func testSplitReadingTranslationsMatchTheirOwnPublisherReadingTails() throws {
        let catalog = try splitCatalog()
        for parentID in ["zekr-493", "zekr-494"] {
            let parent = try XCTUnwrap(catalog.entries.first { $0.id == parentID })
            for role in ["triad", "tahlil"] {
                let entry = try XCTUnwrap(catalog.availableEntries.first { $0.id == "\(parentID)-\(role)" })
                XCTAssertEqual(entry.categoryIDs, parent.categoryIDs)
                XCTAssertEqual(entry.targetCount, 100)
                XCTAssertEqual(entry.source, "أخرجه النسائي في الكبرى (10588).")
                XCTAssertEqual(entry.source, parent.source)
                XCTAssertEqual(entry.readingText, try publisherComponentReading(parent, role: role, language: .ar))
                XCTAssertTrue(parent.text.contains(entry.text))
                for language in [AppLanguage.en, .fr] {
                    let expected = try publisherComponentReading(parent, role: role, language: language)
                    XCTAssertEqual(entry.translatedText(for: language.code), expected,
                                   "\(entry.id) must keep its own parent's exact \(language.code) reading, including publisher spelling.")
                    XCTAssertNotEqual(entry.translatedText(for: language.code), parent.translatedText(for: language.code))
                }
                XCTAssertNil(entry.translatedText(for: "ar"))
            }
        }
    }

    func testEverySplitTextShareContainsOnlyItsSelectedReadingAndOwnCitationInAllLanguages() throws {
        let catalog = try splitCatalog()
        let unrelatedSources = try ["zekr-95", "zekr-93"].map { id in
            try XCTUnwrap(catalog.entries.first { $0.id == id }?.source)
        }
        for parentID in ["zekr-493", "zekr-494"] {
            let parent = try XCTUnwrap(catalog.entries.first { $0.id == parentID })
            for role in ["triad", "tahlil"] {
                let entry = try XCTUnwrap(catalog.availableEntries.first { $0.id == "\(parentID)-\(role)" })
                let oppositeRole = role == "triad" ? "tahlil" : "triad"
                let arabic = try publisherComponentReading(parent, role: role, language: .ar)
                let oppositeArabic = try publisherComponentReading(parent, role: oppositeRole, language: .ar)
                let citation = try XCTUnwrap(parent.source)
                for language in AppLanguage.allCases {
                    let shared = language.sharingText(for: entry)
                    let sections = shared.components(separatedBy: "\n\n")
                    XCTAssertTrue(shared.hasPrefix(entry.title + "\n\n" + arabic))
                    XCTAssertEqual(sections.filter { $0 == arabic }.count, 1)
                    XCTAssertEqual(sections.filter { $0 == citation }.count, 1)
                    XCTAssertFalse(shared.contains(oppositeArabic),
                                   "Check the complete opposite formula; tahlil legitimately contains praise within its own wording.")
                    XCTAssertFalse(shared.contains(parent.readingText))
                    for source in unrelatedSources { XCTAssertFalse(shared.contains(source)) }
                    if language.isArabic {
                        for foreignLanguage in [AppLanguage.en, .fr] {
                            let translation = try publisherComponentReading(parent, role: role, language: foreignLanguage)
                            XCTAssertFalse(shared.contains(translation))
                        }
                    } else {
                        let selected = try publisherComponentReading(parent, role: role, language: language)
                        let opposite = try publisherComponentReading(parent, role: oppositeRole, language: language)
                        XCTAssertEqual(sections.filter { $0 == selected }.count, 1)
                        XCTAssertFalse(shared.contains(opposite))
                        XCTAssertFalse(shared.contains(try XCTUnwrap(parent.translatedText(for: language.code))))
                    }
                    XCTAssertTrue(shared.hasSuffix(language.shareAttribution()))
                }
            }
        }
    }

    func testSplitCountingInstructionExplainsHundredEachOnlyOnTriadShares() throws {
        let catalog = try splitCatalog()
        for parentID in ["zekr-493", "zekr-494"] {
            let parent = try XCTUnwrap(catalog.entries.first { $0.id == parentID })
            let triad = try XCTUnwrap(catalog.availableEntries.first { $0.id == "\(parentID)-triad" })
            let tahlil = try XCTUnwrap(catalog.availableEntries.first { $0.id == "\(parentID)-tahlil" })
            for language in AppLanguage.allCases {
                let instruction = try XCTUnwrap(language.splitCountingInstruction(for: triad))
                XCTAssertTrue(instruction.contains(100.formatted(.number.locale(language.locale))))
                XCTAssertTrue(instruction.contains(language.text("كل صيغة", "each formula", "chaque formule")))
                XCTAssertTrue(instruction.contains(language.text("الصيغ الثلاث", "all three", "les trois")))
                let triadSections = language.sharingText(for: triad).components(separatedBy: "\n\n")
                XCTAssertEqual(triadSections.filter { $0 == instruction }.count, 1)
                XCTAssertNil(language.splitCountingInstruction(for: tahlil))
                XCTAssertFalse(language.sharingText(for: tahlil).contains(instruction))
                XCTAssertNil(language.splitCountingInstruction(for: parent))
                let originalShare = language.sharingText(for: parent)
                XCTAssertTrue(originalShare.contains(parent.readingText))
                XCTAssertFalse(originalShare.contains(instruction))
                if !language.isArabic {
                    XCTAssertTrue(originalShare.contains(try XCTUnwrap(parent.translatedText(for: language.code))))
                }
            }
        }
    }

    func testSplitCountingInstructionWritesTargetInAppLanguageDigits() throws {
        let triad = DhikrEntry(id: "zekr-493-triad", categoryIDs: ["sample"], title: "عنوان اختبار",
                               text: "نص اختبار", targetCount: 1000)
        for language in AppLanguage.allCases {
            let instruction = try XCTUnwrap(language.splitCountingInstruction(for: triad))
            XCTAssertTrue(instruction.contains(1000.formatted(.number.locale(language.locale))),
                          "\(language.code): \(instruction)")
        }
    }

    private func splitCatalog() throws -> Catalog {
        try Catalog.load(from: XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json")))
    }

    /// An independent oracle from the unchanged publisher record, not the derived definitions.
    private func publisherComponentReading(_ parent: DhikrEntry, role: String, language: AppLanguage) throws -> String {
        let readingLines: [String]
        if language.isArabic {
            readingLines = parent.readingText.components(separatedBy: "\n")
            XCTAssertEqual(readingLines.count, 4)
        } else {
            let original = try XCTUnwrap(parent.translations?[language.code])
            let lines = original.components(separatedBy: "\n")
            XCTAssertGreaterThan(lines.count, 4, "The full narration precedes its four final reading lines.")
            readingLines = Array(lines.suffix(4))
        }
        let selected: String
        if role == "triad" {
            selected = readingLines.prefix(3).joined(separator: "\n")
        } else {
            selected = try XCTUnwrap(readingLines.last)
        }
        return selected.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Synthetic ordinary prose: no invented devotional content in test fixtures.
    private func translatedFixture() -> DhikrEntry {
        DhikrEntry(id: "translated", categoryIDs: ["sample"], title: "عنوان اختبار", text: "نَصُّ اخْتِبَارٍ",
                   source: "مصدر اختبار", translations: [
                    "en": "The sample library is open.\nRead a book.",
                    "fr": "La bibliothèque est ouverte.\nUn exemple : café, cœur et œil."
                   ])
    }
}
