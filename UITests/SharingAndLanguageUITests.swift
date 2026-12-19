import XCTest
import UIKit
import Vision

final class SharingAndLanguageUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testDailySplitCountersAndOnePartFavoritePersistIndependently() throws {
        let app = launchFreshApp()
        defer { app.terminate() }
        let morningTriad = "zekr-493-triad"
        let morningTahlil = "zekr-493-tahlil"

        openEntry(morningTriad, query: "أذكار الصباح", language: .arabic, in: app)
        assertSplitRecitation(morningTriad, isTriad: true, in: app)
        let favorite = app.buttons["favorite_\(morningTriad)"]
        reveal(favorite, in: reader(in: app), direction: .down)
        XCTAssertEqual(favorite.label, "إضافة إلى المفضلة")
        favorite.tap()
        XCTAssertEqual(favorite.label, "إزالة من المفضلة")
        let triadCounter = app.buttons["increment_\(morningTriad)"]
        reveal(triadCounter, in: reader(in: app), direction: .up)
        XCTAssertEqual(numbers(in: triadCounter.value), [0, 100])
        for expected in 1...2 {
            triadCounter.tap()
            XCTAssertEqual(numbers(in: triadCounter.value), [expected, 100])
        }
        attachScreenshot("Morning triad has its own 2 of 100 counter", app: app)

        relaunchPreservingState(app)
        openEntry(morningTahlil, query: "أذكار الصباح", language: .arabic, in: app)
        assertSplitRecitation(morningTahlil, isTriad: false, in: app)
        let tahlilFavorite = app.buttons["favorite_\(morningTahlil)"]
        reveal(tahlilFavorite, in: reader(in: app), direction: .down)
        XCTAssertEqual(tahlilFavorite.label, "إضافة إلى المفضلة",
                       "Favoriting the new triad must not favorite its sibling.")
        let tahlilCounter = app.buttons["increment_\(morningTahlil)"]
        reveal(tahlilCounter, in: reader(in: app), direction: .up)
        XCTAssertEqual(numbers(in: tahlilCounter.value), [0, 100])
        tahlilCounter.tap()
        XCTAssertEqual(numbers(in: tahlilCounter.value), [1, 100])

        for id in ["zekr-494-triad", "zekr-494-tahlil"] {
            relaunchPreservingState(app)
            openEntry(id, query: "أذكار المساء", language: .arabic, in: app)
            assertSplitRecitation(id, isTriad: id.hasSuffix("-triad"), in: app)
            let eveningCounter = app.buttons["increment_\(id)"]
            reveal(eveningCounter, in: reader(in: app), direction: .up)
            XCTAssertEqual(numbers(in: eveningCounter.value), [0, 100],
                           "Morning progress must not change the evening occasion.")
        }

        for (id, expected, expectedFavorite) in [
            (morningTriad, 2, "إزالة من المفضلة"),
            (morningTahlil, 1, "إضافة إلى المفضلة")
        ] {
            relaunchPreservingState(app)
            openEntry(id, query: "أذكار الصباح", language: .arabic, in: app)
            let restoredFavorite = app.buttons["favorite_\(id)"]
            reveal(restoredFavorite, in: reader(in: app), direction: .down)
            XCTAssertEqual(restoredFavorite.label, expectedFavorite)
            let counter = app.buttons["increment_\(id)"]
            reveal(counter, in: reader(in: app), direction: .up)
            XCTAssertEqual(numbers(in: counter.value), [expected, 100])
            attachScreenshot("Independent split progress restored: \(id)", app: app)
        }

        relaunchPreservingState(app)
        let favoritesFilter = app.switches["favoritesFilter"]
        reveal(favoritesFilter, in: app, direction: .down)
        // The Arabic switch thumb is on the leading physical edge.
        favoritesFilter.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["searchResult_\(morningTriad)"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["searchResult_\(morningTahlil)"].exists)
        XCTAssertFalse(app.buttons["searchResult_zekr-493"].exists,
                       "A new child favorite must not create a legacy bundle favorite.")
        attachScreenshot("Only the selected split card appears in Favorites", app: app)
    }

    @MainActor
    func testSplitCardsKeepTheirSourceAndSelectedShareContentInArabicAndEnglish() throws {
        let app = launchFreshApp()
        defer { app.terminate() }
        let version = try XCTUnwrap(Bundle(for: SharingAndLanguageUITests.self)
            .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        var currentLanguage = Language.arabic

        for language in [Language.arabic, .english] {
            if language != currentLanguage {
                selectLanguage(language, from: currentLanguage, in: app)
                currentLanguage = language
            }
            for (index, id) in ["zekr-493-triad", "zekr-493-tahlil"].enumerated() {
                relaunchPreservingState(app)
                openEntry(id, query: "أذكار الصباح", language: language, in: app)
                let isTriad = id.hasSuffix("-triad")
                assertSplitRecitation(id, isTriad: isTriad, in: app)
                if language == .english {
                    let translation = element("translationText_\(id)", in: app)
                    reveal(translation, in: reader(in: app), direction: .up)
                    assertSelectedTranslation(translation.label, isTriad: isTriad)
                }

                let source = app.buttons["source_\(id)"]
                reveal(source, in: reader(in: app), direction: .up)
                source.tap()
                let citation = element("sourceText_\(id)", in: app)
                XCTAssertTrue(citation.waitForExistence(timeout: 5))
                XCTAssertTrue(citation.label.contains("النسائي"))
                XCTAssertTrue(numbers(in: citation.label).contains(10588))
                let narration = element("sourceNarration_\(id)", in: app)
                let sourceScroll = app.scrollViews.containing(.any, identifier: "sourceText_\(id)").firstMatch
                reveal(narration, in: sourceScroll, direction: .up)
                assertSelectedArabic(narration.label, isTriad: isTriad)
                attachScreenshot("Each split card shows its own source excerpt: \(language.code) \(id)", app: app)
                let completeSource = element("sourceOriginal_\(id)", in: app)
                reveal(completeSource, in: sourceScroll, direction: .up)
                completeSource.tap()
                let fullOriginalShown = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    sourceScroll.staticTexts.allElementsBoundByIndex.contains { item in
                        let text = self.unvowelledArabic(item.label)
                        return text.contains("سبحان الله") && text.contains("لا إله إلا الله وحده")
                    }
                }, object: nil)
                XCTAssertEqual(XCTWaiter.wait(for: [fullOriginalShown], timeout: 5), .completed,
                               "The explicitly expanded original must retain both parts of the source narration.")
                let sourceClose = app.buttons["sourceClose_\(id)"]
                reveal(sourceClose, in: sourceScroll, direction: .down)
                sourceClose.tap()

                // Open and dismiss the actual text-share sheet without choosing
                // a destination. Unit tests assert its complete text payload;
                // the native preview may truncate that text in accessibility.
                let shareMenu = app.buttons["shareMenu_\(id)"]
                reveal(shareMenu, in: reader(in: app), direction: .up)
                shareMenu.tap()
                let textShare = app.buttons["shareText_\(id)"]
                XCTAssertTrue(textShare.waitForExistence(timeout: 5))
                textShare.tap()
                XCTAssertTrue(element("ActivityListView", in: app).waitForExistence(timeout: 15))
                attachScreenshot("Selected split text-share sheet: \(language.code) \(id)", app: app)
                let nativeClose = app.buttons["header.closeButton"]
                if nativeClose.exists && nativeClose.isHittable {
                    nativeClose.tap()
                } else {
                    // iOS 27 can present text sharing as a compact card with
                    // no close button. Dismiss by tapping the dimmed area above it.
                    let activity = element("ActivityListView", in: app)
                    XCTAssertGreaterThan(activity.frame.minY, app.frame.height * 0.15)
                    app.coordinate(withNormalizedOffset: .zero)
                        .withOffset(CGVector(dx: app.frame.width * 0.5, dy: activity.frame.minY * 0.5)).tap()
                }
                assertNativeShareDismissed(in: app)

                openImagePreview(for: id, in: app)
                let previewText = try allImagePreviewText(in: app)
                assertSelectedArabic(previewText, isTriad: isTriad)
                if language == .english { assertSelectedTranslation(previewText, isTriad: isTriad) }
                XCTAssertTrue(previewText.contains("النسائي"))
                XCTAssertTrue(numbers(in: previewText).contains(10588))
                XCTAssertFalse(element("share.imageError", in: app).exists)
                if index == 0 { try assertPreviewFooterVersion(version, language: language.code, in: app) }
                attachScreenshot("Selected split image content: \(language.code) \(id)", app: app)
                let close = element("share.imageClose", in: app)
                reveal(close, in: imagePreviewScroll(in: app), direction: .down)
                close.tap()
            }
        }
    }

    @MainActor
    private func assertSplitRecitation(_ id: String, isTriad: Bool, in app: XCUIApplication) {
        let text = element("dhikrText_\(id)", in: app)
        reveal(text, in: reader(in: app), direction: .up)
        assertSelectedArabic(text.label, isTriad: isTriad)
        XCTAssertEqual(text.label.split(whereSeparator: \.isNewline).count, isTriad ? 3 : 1)
    }

    private func assertSelectedArabic(_ value: String, isTriad: Bool,
                                      file: StaticString = #filePath, line: UInt = #line) {
        let text = unvowelledArabic(value)
        if isTriad {
            for formula in ["سبحان الله", "الحمد لله", "الله أكبر"] {
                XCTAssertTrue(text.contains(formula), file: file, line: line)
            }
            XCTAssertFalse(text.contains("لا إله إلا الله"), file: file, line: line)
        } else {
            XCTAssertTrue(text.contains("لا إله إلا الله وحده"), file: file, line: line)
            XCTAssertTrue(text.contains("وهو على كل شيء قدير"), file: file, line: line)
            XCTAssertFalse(text.contains("سبحان الله"), file: file, line: line)
            XCTAssertFalse(text.contains("الله أكبر"), file: file, line: line)
        }
    }

    private func assertSelectedTranslation(_ value: String, isTriad: Bool,
                                          file: StaticString = #filePath, line: UInt = #line) {
        if isTriad {
            XCTAssertTrue(value.localizedCaseInsensitiveContains("Subẖâna Allâh"), file: file, line: line)
            XCTAssertTrue(value.localizedCaseInsensitiveContains("praise is due to Allah"), file: file, line: line)
            XCTAssertTrue(value.localizedCaseInsensitiveContains("Allah is the Greatest"), file: file, line: line)
            XCTAssertFalse(value.localizedCaseInsensitiveContains("There is no god but Allah"), file: file, line: line)
        } else {
            XCTAssertTrue(value.localizedCaseInsensitiveContains("There is no god but Allah"), file: file, line: line)
            XCTAssertFalse(value.localizedCaseInsensitiveContains("Allah is the Greatest"), file: file, line: line)
            XCTAssertFalse(value.localizedCaseInsensitiveContains("praise is due to Allah"), file: file, line: line)
        }
    }

    private func unvowelledArabic(_ value: String) -> String {
        String(String.UnicodeScalarView(value.unicodeScalars.filter {
            ![Unicode.GeneralCategory.nonspacingMark, .spacingMark, .enclosingMark].contains($0.properties.generalCategory)
        })).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    @MainActor
    private func allImagePreviewText(in app: XCUIApplication) throws -> String {
        let preview = element("share.imagePreview", in: app)
        let pageCount = element("share.imagePageCount", in: app)
        let scroll = imagePreviewScroll(in: app)
        reveal(pageCount, in: scroll, direction: .up)
        let total = try XCTUnwrap(numbers(in: pageCount.value).last)
        XCTAssertTrue((1...8).contains(total), "A split component must have a bounded share-preview page count.")
        guard (1...8).contains(total) else { return "" }
        var pages = [try XCTUnwrap(preview.value as? String)]
        if total > 1 {
            for page in 2...total {
                let next = app.buttons["share.imageNextPage"]
                reveal(next, in: scroll, direction: .up)
                XCTAssertTrue(next.isEnabled)
                next.tap()
                let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    self.numbers(in: pageCount.value).first == page
                }, object: nil)
                XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed)
                pages.append(try XCTUnwrap(preview.value as? String))
            }
        }
        return pages.joined(separator: "\n")
    }

    @MainActor
    func testSevenRepetitionCounterPersistsAndSharePreviewsUseCurrentVersion() throws {
        let app = launchFreshApp()
        defer { app.terminate() }
        let id = "zekr-3024"
        let query = "حسبي الله لا إله إلا هو"
        // This test target and the app receive the same MARKETING_VERSION.
        // The runner's own wrapper bundle is not the application under test.
        let version = try XCTUnwrap(Bundle(for: SharingAndLanguageUITests.self)
            .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        XCTAssertFalse(version.isEmpty)

        openEntry(id, query: query, language: .arabic, in: app)
        let counter = app.buttons["increment_\(id)"]
        reveal(counter, in: reader(in: app), direction: .up, maximumSwipes: 60)
        XCTAssertEqual(numbers(in: counter.value), [0, 7])
        XCTAssertTrue(counter.isEnabled)
        attachScreenshot("Seven-count entry starts at 0 of 7", app: app)
        counter.tap()
        XCTAssertEqual(numbers(in: counter.value), [1, 7])
        XCTAssertTrue(counter.isEnabled)

        relaunchPreservingState(app)
        openEntry(id, query: query, language: .arabic, in: app)
        let restoredCounter = app.buttons["increment_\(id)"]
        reveal(restoredCounter, in: reader(in: app), direction: .up, maximumSwipes: 60)
        XCTAssertEqual(numbers(in: restoredCounter.value), [1, 7])
        attachScreenshot("Seven-count entry restores 1 of 7 after relaunch", app: app)
        for expected in 2...7 {
            XCTAssertTrue(restoredCounter.isEnabled)
            restoredCounter.tap()
            XCTAssertEqual(numbers(in: restoredCounter.value), [expected, 7])
        }
        XCTAssertFalse(restoredCounter.isEnabled)
        attachScreenshot("Seven-count entry completes at 7 and disables increment", app: app)

        // Completion advances the reader to the next entry. Select this exact
        // completed entry again before inspecting its share preview.
        relaunchPreservingState(app)
        openEntry(id, query: query, language: .arabic, in: app)
        openImagePreview(for: id, in: app)
        try assertPreviewFooterVersion(version, language: "ar", in: app)
        let close = element("share.imageClose", in: app)
        reveal(close, in: imagePreviewScroll(in: app), direction: .down)
        close.tap()

        selectLanguage(.english, from: .arabic, in: app)
        relaunchPreservingState(app)
        openEntry(id, query: query, language: .english, in: app)
        let englishCounter = app.buttons["increment_\(id)"]
        reveal(englishCounter, in: reader(in: app), direction: .up, maximumSwipes: 60)
        XCTAssertEqual(numbers(in: englishCounter.value), [7, 7])
        XCTAssertFalse(englishCounter.isEnabled)
        openImagePreview(for: id, in: app)
        try assertPreviewFooterVersion(version, language: "en", in: app)
        // Preview only: no activity sheet, external destination or Photos access.
    }

    @MainActor
    private func assertPreviewFooterVersion(_ version: String, language: String,
                                            in app: XCUIApplication) throws {
        let preview = element("share.imagePreview", in: app)
        XCTAssertFalse(element("share.imageError", in: app).exists)
        reveal(element("share.imagePageCount", in: app), in: imagePreviewScroll(in: app), direction: .up)
        let screenshot = preview.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "Share preview footer \(language), expected app version \(version)"
        attachment.lifetime = .keepAlways
        add(attachment)
        attachScreenshot("Current-version share preview \(language)", app: app)
        let image = try XCTUnwrap(UIImage(data: screenshot.pngRepresentation)?.cgImage)
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        let supportedLanguages = try request.supportedRecognitionLanguages()
        request.recognitionLanguages = language == "ar" && supportedLanguages.contains("ar-SA")
            ? ["ar-SA", "en-US"] : ["en-US"]
        request.automaticallyDetectsLanguage = true
        request.usesLanguageCorrection = false
        request.regionOfInterest = CGRect(x: 0, y: 0, width: 1, height: 0.12)
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let footer = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        let recognized = XCTAttachment(string: footer)
        recognized.name = "Recognized share footer \(language)"
        recognized.lifetime = .keepAlways
        add(recognized)
        XCTAssertTrue(footer.contains(version), "Visible \(language) image footer must contain current app version \(version). OCR: \(footer)")
    }

    @MainActor
    func testVisibleCopyCleanupAcrossAllTabsAndLanguages() throws {
        let app = launchFreshApp()
        defer { app.terminate() }
        var currentLanguage = Language.arabic

        // Every language is selected through Settings, including Arabic at the end.
        for language in [Language.english, .french, .arabic] {
            selectLanguage(language, from: currentLanguage, in: app)
            currentLanguage = language
            showSettingsForm(language: language, in: app)

            selectCopyTab(language.libraryTab, in: app)
            for identifier in ["catalogSearchField", "favoritesFilter", "category_category-137"] {
                reveal(element(identifier, in: app), in: app, direction: .up)
                assertRemovedCopyAbsent(.library, language: language, in: app)
            }
            reveal(element("catalogSearchField", in: app), in: app, direction: .down)
            attachScreenshot("Copy cleanup \(language.code) library", app: app)

            selectCopyTab(language.tasbihTab, in: app)
            let counter = app.buttons["tasbihIncrement"]
            reveal(counter, in: app, direction: .down)
            XCTAssertTrue(counter.isEnabled)
            XCTAssertEqual(numbers(in: counter.value).first, 0)
            assertRemovedCopyAbsent(.tasbih, language: language, in: app)
            attachScreenshot("Copy cleanup \(language.code) tasbih", app: app)
            for identifier in ["tasbihGoal", "tasbihReset"] {
                reveal(element(identifier, in: app), in: app, direction: .up)
                assertRemovedCopyAbsent(.tasbih, language: language, in: app)
            }

            selectCopyTab(language.progressTab, in: app)
            let firstMetric = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", language.progressMetricTitles[0])).firstMatch
            reveal(firstMetric, in: app, direction: .down)
            for title in language.progressMetricTitles {
                let metric = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
                reveal(metric, in: app, direction: .up)
                assertRemovedCopyAbsent(.progress, language: language, in: app)
            }
            let weeklyTitle = app.staticTexts[language.weeklyProgressTitle]
            reveal(weeklyTitle, in: app, direction: .up)
            assertRemovedCopyAbsent(.progress, language: language, in: app)
            attachScreenshot("Copy cleanup \(language.code) progress", app: app)

            selectCopyTab(language.settingsTab, in: app)
            showSettingsForm(language: language, in: app)
            let settings = element("settingsScreen", in: app)
            let picker = element("languagePicker", in: app)
            reveal(picker, in: settings, direction: .down)
            XCTAssertTrue(picker.isEnabled)
            reveal(element("readingPreview", in: app), in: settings, direction: .up)
            assertRemovedCopyAbsent(.settings, language: language, in: app)
            attachScreenshot("Copy cleanup \(language.code) settings", app: app)
            for identifier in ["textSizeSlider", "diacriticsToggle", "appearancePicker", "hapticsToggle", "developerAccountLink"] {
                let control = element(identifier, in: app)
                reveal(control, in: settings, direction: .up)
                XCTAssertTrue(control.isEnabled, "Settings control remains usable: \(identifier)")
                assertRemovedCopyAbsent(.settings, language: language, in: app)
            }
            // Return to the language control before the next actual Settings selection.
            reveal(picker, in: settings, direction: .down)
        }
    }

    @MainActor
    func testEnglishAndFrenchTranslationsPersistAndMissingTranslationIsExplicit() throws {
        let app = launchFreshApp()
        defer { app.terminate() }

        selectLanguage(.english, from: .arabic, in: app)
        relaunchPreservingState(app)
        XCTAssertTrue(app.buttons[Language.english.settingsTab].waitForExistence(timeout: 5))
        openEntry("zekr-19", query: "الذكر قبل الوضوء", language: .english, in: app)
        let englishTranslation = element("translationText_zekr-19", in: app)
        reveal(englishTranslation, in: reader(in: app), direction: .up)
        XCTAssertTrue(englishTranslation.label.localizedCaseInsensitiveContains("valid ablution"),
                      "The English text must come from the recovered original translation.")
        attachScreenshot("English original-edition translation", app: app)

        selectLanguage(.french, from: .english, in: app)
        relaunchPreservingState(app)
        XCTAssertTrue(app.buttons[Language.french.settingsTab].waitForExistence(timeout: 5))
        openEntry("zekr-19", query: "الذكر قبل الوضوء", language: .french, in: app)
        let frenchTranslation = element("translationText_zekr-19", in: app)
        reveal(frenchTranslation, in: reader(in: app), direction: .up)
        XCTAssertTrue(frenchTranslation.label.localizedCaseInsensitiveContains("ablutions"),
                      "The French text must come from the recovered original translation.")
        attachScreenshot("French original-edition translation", app: app)

        // A new process keeps the chosen language but resets transient navigation,
        // making the compact sidebar available without relying on its back-button label.
        relaunchPreservingState(app)
        openEntry("zekr-3013", query: "محمد بن أبي بن كعب", language: .french, in: app)
        let fallback = element("translationFallback_zekr-3013", in: app)
        reveal(fallback, in: reader(in: app), direction: .up, maximumSwipes: 60)
        XCTAssertTrue(fallback.label.contains("Traduction indisponible"))
        XCTAssertFalse(element("translationText_zekr-3013", in: app).exists,
                       "An unavailable translation must not be fabricated.")
        XCTAssertTrue(element("dhikrText_zekr-3013", in: app).exists)
        attachScreenshot("French missing-translation notice with original Arabic", app: app)
    }

    @MainActor
    func testNativePhotoSavingRepeatSharingAndDifferentEntryStayFresh() throws {
        let app = launchFreshApp()
        defer { app.terminate() }
        openEntry("zekr-19", query: "الذكر قبل الوضوء", language: .arabic, in: app)
        openImagePreview(for: "zekr-19", in: app)

        let preview = element("share.imagePreview", in: app)
        let originalPreviewText = try XCTUnwrap(preview.value as? String)
        XCTAssertFalse(element("share.imageError", in: app).exists)
        XCTAssertTrue(originalPreviewText.contains("بسم الله"))
        XCTAssertFalse(originalPreviewText.contains("النص العربي"))
        attachScreenshot("Short Arabic image contains actual dhikr without redundant captions", app: app)

        _ = openNativeImageShareAndFindSave(in: app)
        attachScreenshot("Native image share offers Save Image before first dismissal", app: app)
        app.buttons["header.closeButton"].tap()
        assertNativeShareDismissed(in: app)
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.value as? String, originalPreviewText)

        // This test runs only on the dedicated app QA simulator. It saves locally
        // through the native action and never grants read/full-library access.
        let save = openNativeImageShareAndFindSave(in: app)
        attachScreenshot("Repeated native image share before saving to simulator Photos", app: app)
        save.tap()
        handleAddOnlyPhotoPermission(in: app)
        assertNativeShareDismissed(in: app)
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.value as? String, originalPreviewText)
        XCTAssertFalse(element("share.imageError", in: app).exists)
        attachScreenshot("Native Photos save returned to unchanged image preview", app: app)

        // Keep the same application process: replacing the selected entry must
        // produce its own image rather than reusing the previous sheet's state.
        let closePreview = element("share.imageClose", in: app)
        // Duo collapses the sheet's navigation chrome while the preview scrolls.
        // Return toward the top before reaching its explicit close control.
        reveal(closePreview, in: imagePreviewScroll(in: app), direction: .down)
        closePreview.tap()
        let search = app.textFields["catalogSearchField"]
        if !search.exists || !search.isHittable {
            let railBack = app.buttons["BackButton"].firstMatch
            let back = railBack.exists && railBack.isHittable ? railBack : app.navigationBars.buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            back.tap()
        }
        reveal(search, in: app, direction: .down)
        let clear = app.buttons["مسح البحث"].firstMatch
        if clear.exists { clear.tap() }
        openEntry("zekr-241", query: "التكبير والتسبيح في سير السفر", language: .arabic, in: app)
        let secondArabic = element("dhikrText_zekr-241", in: app)
        reveal(secondArabic, in: reader(in: app), direction: .up)
        let expectedSecondText = secondArabic.label
        XCTAssertFalse(expectedSecondText.isEmpty)
        openImagePreview(for: "zekr-241", in: app)
        let changedPreview = element("share.imagePreview", in: app)
        let changedText = try XCTUnwrap(changedPreview.value as? String)
        XCTAssertNotEqual(changedText, originalPreviewText)
        XCTAssertTrue(changedText.contains(expectedSecondText))
        XCTAssertFalse(changedText.contains("النص العربي"))
        attachScreenshot("Different entry produces its own fresh image in the same process", app: app)
        _ = openNativeImageShareAndFindSave(in: app)
        attachScreenshot("Different entry opens a fresh native image share", app: app)
        app.buttons["header.closeButton"].tap()
        assertNativeShareDismissed(in: app)
    }

    @MainActor
    func testDeniedPhotoAdditionKeepsPreviewUsable() throws {
        // The runner resets only PhotosAdd authorization on the dedicated QA
        // simulator before this case. This test never changes permission itself
        // except for explicitly denying the verified native add-only prompt.
        let app = launchFreshApp()
        defer { app.terminate() }
        openEntry("zekr-19", query: "الذكر قبل الوضوء", language: .arabic, in: app)
        openImagePreview(for: "zekr-19", in: app)
        let preview = element("share.imagePreview", in: app)
        let expectedText = try XCTUnwrap(preview.value as? String)
        XCTAssertTrue(expectedText.contains("بسم الله"))

        let save = openNativeImageShareAndFindSave(in: app)
        save.tap()
        handleAddOnlyPhotoPermission(in: app, allowAddition: false)
        assertNativeShareDismissed(in: app)
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.value as? String, expectedText)
        let saveError = element("share.imageError", in: app)
        XCTAssertTrue(saveError.waitForExistence(timeout: 5))
        reveal(saveError, in: imagePreviewScroll(in: app), direction: .up)
        XCTAssertEqual(saveError.label, "تعذّر حفظ الصورة أو مشاركتها.")
        attachScreenshot("Denied photo addition leaves the correct image preview usable", app: app)

        // Reopen and cancel the native share flow; never retry saving or request
        // broader Photos access after the explicit denial.
        let share = app.buttons["share.renderedImages"]
        reveal(share, in: imagePreviewScroll(in: app), direction: .up)
        XCTAssertTrue(share.isEnabled)
        share.tap()
        XCTAssertTrue(element("ActivityListView", in: app).waitForExistence(timeout: 15))
        attachScreenshot("Native share can reopen after Photos permission denial", app: app)
        app.buttons["header.closeButton"].tap()
        assertNativeShareDismissed(in: app)
        XCTAssertEqual(preview.value as? String, expectedText)
        XCTAssertEqual(app.state, .runningForeground)
    }

    @MainActor
    func testLongEntryImagePagesPreserveTheCompleteDisplayedArabic() throws {
        let app = launchFreshApp()
        defer { app.terminate() }
        openEntry("zekr-2860", query: "الرقية الشرعية من القرآن", language: .arabic, in: app)
        let original = element("dhikrText_zekr-2860", in: app)
        reveal(original, in: reader(in: app), direction: .up)
        let displayedArabic = original.label
        XCTAssertGreaterThan(displayedArabic.count, 1_000)
        openImagePreview(for: "zekr-2860", in: app)

        let preview = element("share.imagePreview", in: app)
        let pageCount = element("share.imagePageCount", in: app)
        let scroll = imagePreviewScroll(in: app)
        reveal(pageCount, in: scroll, direction: .up)
        let pagination = numbers(in: pageCount.value)
        XCTAssertEqual(pagination.count, 2)
        let totalPages = try XCTUnwrap(pagination.last)
        XCTAssertGreaterThan(totalPages, 1, "This long source entry should continue across multiple portrait images.")
        XCTAssertLessThan(totalPages, 30, "A malformed page loop should fail promptly.")
        guard totalPages > 1 && totalPages < 30 else { return }
        var pageText = [try XCTUnwrap(preview.value as? String)]
        reveal(preview, in: scroll, direction: .down)
        attachScreenshot("Long entry image first page", app: app)

        for pageNumber in 2...totalPages {
            let next = app.buttons["share.imageNextPage"]
            reveal(next, in: scroll, direction: .up)
            XCTAssertTrue(next.isEnabled)
            let previousText = pageText.last
            next.tap()
            let updated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (preview.value as? String) != previousText
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 5), .completed)
            XCTAssertEqual(numbers(in: pageCount.value).first, pageNumber)
            pageText.append(try XCTUnwrap(preview.value as? String))
        }
        XCTAssertFalse(app.buttons["share.imageNextPage"].isEnabled)
        XCTAssertTrue(removingWhitespace(pageText.joined()).contains(removingWhitespace(displayedArabic)),
                      "Paging through image previews must preserve the entire displayed Arabic source text.")
        XCTAssertFalse(element("share.imageError", in: app).exists)
        reveal(preview, in: scroll, direction: .down)
        attachScreenshot("Long entry image final page with source", app: app)
        let saveImages = openNativeImageShareAndFindSave(in: app)
        XCTAssertTrue(numbers(in: saveImages.label).contains(totalPages),
                      "The native save action must include every rendered page.")
        attachScreenshot("Native share offers saving every page of the long dhikr", app: app)
        app.buttons["header.closeButton"].tap()
        assertNativeShareDismissed(in: app)
        XCTAssertEqual(numbers(in: pageCount.value), [totalPages, totalPages])
    }

    private enum Language {
        case arabic, english, french

        var code: String {
            switch self { case .arabic: "ar"; case .english: "en"; case .french: "fr" }
        }
        var nativeName: String {
            switch self { case .arabic: "العربية"; case .english: "English"; case .french: "Français" }
        }
        var libraryTab: String {
            switch self { case .arabic: "الأذكار"; case .english: "Adhkar"; case .french: "Invocations" }
        }
        var settingsTab: String {
            switch self { case .arabic: "الإعدادات"; case .english: "Settings"; case .french: "Réglages" }
        }
        var tasbihTab: String {
            switch self { case .arabic: "السبحة"; case .english: "Tasbih"; case .french: "Chapelet" }
        }
        var progressTab: String {
            switch self { case .arabic: "الإنجازات"; case .english: "Progress"; case .french: "Progrès" }
        }
        var progressMetricTitles: [String] {
            switch self {
            case .arabic: ["اليوم", "المجموع", "أيام الذكر"]
            case .english: ["Today", "Total", "Active days"]
            case .french: ["Aujourd’hui", "Total", "Jours actifs"]
            }
        }
        var weeklyProgressTitle: String {
            switch self { case .arabic: "آخر سبعة أيام"; case .english: "Last seven days"; case .french: "Les sept derniers jours" }
        }
        var copyIndex: Int {
            switch self { case .arabic: 0; case .english: 1; case .french: 2 }
        }
    }

    private enum ScrollDirection { case up, down }

    @MainActor
    private func openNativeImageShareAndFindSave(in app: XCUIApplication) -> XCUIElement {
        let share = app.buttons["share.renderedImages"]
        reveal(share, in: imagePreviewScroll(in: app), direction: .up)
        XCTAssertTrue(share.isEnabled)
        share.tap()
        let activity = element("ActivityListView", in: app)
        XCTAssertTrue(activity.waitForExistence(timeout: 15))
        let save = app.descendants(matching: .any).matching(NSPredicate(format: """
            identifier CONTAINS[c] 'SaveToCameraRoll' OR
            (label BEGINSWITH[c] 'Save' AND label CONTAINS[c] 'Image') OR
            (label BEGINSWITH 'حفظ' AND label CONTAINS 'صور') OR
            (label BEGINSWITH[c] 'Enregistrer' AND label CONTAINS[c] 'image')
            """)).firstMatch
        for _ in 0..<4 {
            if save.exists && save.isHittable { break }
            activity.swipeUp(velocity: .slow)
        }
        if !save.exists || !save.isHittable {
            attachShareDiagnostics("Native Save Image action missing", app: app)
        }
        XCTAssertTrue(save.exists && save.isHittable,
                      "The image payload must offer the native Save Image/Save Images action.")
        return save
    }

    @MainActor
    private func handleAddOnlyPhotoPermission(in app: XCUIApplication, allowAddition: Bool = true) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let systemAlert = springboard.alerts.firstMatch
        let appAlert = app.alerts.firstMatch
        let alert: XCUIElement
        if systemAlert.waitForExistence(timeout: 5) { alert = systemAlert }
        else if appAlert.exists { alert = appAlert }
        else {
            if !allowAddition {
                attachShareDiagnostics("Expected fresh add-only Photos permission prompt for denial", app: app)
                XCTFail("The denial test requires the native add-only prompt; reset PhotosAdd on the dedicated simulator before running it.")
            }
            return // An allow-flow run may already have add-only permission.
        }

        let labels = alert.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
        let buttonLabels = alert.buttons.allElementsBoundByIndex.map(\.label)
        let broadAccess = buttonLabels.contains { label in
            let value = label.lowercased()
            return value.contains("full access") || value.contains("select photos")
                || value.contains("limited access") || value.contains("all photos")
                || value.contains("الوصول الكامل") || value.contains("كل الصور") || value.contains("تحديد الصور")
                || value.contains("accès complet") || value.contains("toutes les photos")
        }
        let addOnlyPrompt = (labels.localizedCaseInsensitiveContains("add") && labels.localizedCaseInsensitiveContains("photo"))
            || (labels.contains("إضافة") && labels.contains("صور"))
            || (labels.localizedCaseInsensitiveContains("ajout") && labels.localizedCaseInsensitiveContains("photo"))
        guard !broadAccess && addOnlyPrompt else {
            attachShareDiagnostics("Unexpected Photos permission; no access granted", app: app, extra: springboard.debugDescription)
            XCTFail("Only permission to add images is permitted. No full-library/read access may be granted.")
            return
        }
        let actionLabels = allowAddition ? [
            "Add Photos Only", "Allow Adding Photos", "Add Photos", "Allow", "OK",
            "إضافة الصور فقط", "السماح بإضافة الصور فقط", "السماح", "موافق",
            "Ajouter uniquement des photos", "Autoriser l’ajout de photos", "Autoriser", "OK"
        ] : ["Don’t Allow", "Don't Allow", "عدم السماح", "Ne pas autoriser"]
        let action = alert.buttons.matching(NSPredicate(format: "label IN %@", actionLabels)).firstMatch
        if !action.exists { attachShareDiagnostics("Add-only Photos permission action missing", app: app, extra: springboard.debugDescription) }
        XCTAssertTrue(action.exists, "The explicit add-only permission choice must be identifiable without granting broader access.")
        attachScreenshot(allowAddition ? "Native add-only Photos permission on dedicated simulator"
                         : "Native add-only Photos permission before explicit denial", app: app)
        action.tap()
    }

    @MainActor
    private func assertNativeShareDismissed(in app: XCUIApplication) {
        let activity = element("ActivityListView", in: app)
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !activity.exists }, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 10)
        if result != .completed { attachShareDiagnostics("Native image share did not dismiss", app: app) }
        XCTAssertEqual(result, .completed)
    }

    @MainActor
    private func attachShareDiagnostics(_ name: String, app: XCUIApplication, extra: String = "") {
        attachScreenshot(name, app: app)
        let tree = XCTAttachment(string: app.debugDescription + "\n" + extra)
        tree.name = name + " accessibility tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private enum CopyScreen {
        case library, tasbih, progress, settings

        // Representative headings and helper prose from removed-copy.md.
        // Nonvisual accessibility hints and content attribution remain permitted.
        var removedPhrases: [[String]] {
            switch self {
            case .library:
                [
                    ["ذِكر يرافق يومك", "Remembrance for your day", "Le rappel au quotidien"],
                    ["اقرأ على مهل، وتابع وِردك من حيث توقفت.", "Read at your pace and continue where you left off.", "Lisez à votre rythme et reprenez où vous en étiez."]
                ]
            case .tasbih:
                [
                    ["لحظة للذكر", "A moment for remembrance", "Un moment de recueillement"],
                    ["عدّ براحتك، وسيبقى تقدمك محفوظًا.", "Count at your own pace. Your progress is saved.", "Comptez à votre rythme. Votre progression est enregistrée."]
                ]
            case .progress:
                [
                    ["خطوات صغيرة، وأثر يبقى", "Small steps, lasting impact", "De petits pas, un effet durable"],
                    ["ابدأ من الأذكار أو السبحة، وسيظهر تقدمك هنا.", "Start with Adhkar or Tasbih to see your progress here.", "Commencez par les invocations ou le chapelet pour voir votre progression ici."]
                ]
            case .settings:
                [
                    ["أذكارك معك، أينما كنت.", "Your adhkar, wherever you are.", "Vos invocations, où que vous soyez."],
                    ["تُحفظ إعداداتك ومفضّلتك وتقدّمك على هذا الجهاز.", "Your settings, favorites and progress are saved on this device.", "Vos réglages, favoris et progrès sont enregistrés sur cet appareil."]
                ]
            }
        }
    }

    @MainActor
    private func selectCopyTab(_ label: String, in app: XCUIApplication) {
        let tab = app.buttons[label].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 5))
        XCTAssertTrue(tab.isHittable, "The named tab must remain reachable in adaptive layouts: \(label)")
        tab.tap()
    }

    @MainActor
    private func showSettingsForm(language: Language, in app: XCUIApplication) {
        let settings = element("settingsScreen", in: app)
        let back = app.navigationBars.buttons.matching(NSPredicate(
            format: "label IN %@", [language.settingsTab, "الإعدادات", "Settings", "Réglages"]
        )).firstMatch
        if back.exists && back.isHittable { back.tap() }
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        reveal(element("languagePicker", in: app), in: settings, direction: .down)
    }

    @MainActor
    private func assertRemovedCopyAbsent(_ screen: CopyScreen, language: Language,
                                         in app: XCUIApplication,
                                         file: StaticString = #filePath, line: UInt = #line) {
        for translations in screen.removedPhrases {
            let removed = translations[language.copyIndex]
            let matches = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", removed))
            XCTAssertFalse(matches.allElementsBoundByIndex.contains { $0.isHittable },
                           "Removed visible copy reappeared: \(removed)", file: file, line: line)
        }
    }

    @MainActor
    private func launchFreshApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()
        return app
    }

    @MainActor
    private func relaunchPreservingState(_ app: XCUIApplication) {
        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()
    }

    @MainActor
    private func selectLanguage(_ desired: Language, from current: Language, in app: XCUIApplication) {
        let settingsTab = app.buttons[current.settingsTab].firstMatch
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 5))
        settingsTab.tap()

        let option = element("language_\(desired.code)", in: app)
        if !option.exists || !option.isHittable {
            let picker = element("languagePicker", in: app)
            XCTAssertTrue(picker.waitForExistence(timeout: 5))
            reveal(picker, in: app, direction: .down)
            picker.tap()
        }
        if option.waitForExistence(timeout: 3) {
            reveal(option, in: app, direction: .up)
            option.tap()
        } else {
            // Some OS versions put the identifier on Text rather than its row.
            let row = app.buttons[desired.nativeName].firstMatch
            let text = app.staticTexts[desired.nativeName].firstMatch
            let control = row.exists ? row : text
            XCTAssertTrue(control.waitForExistence(timeout: 5))
            reveal(control, in: app, direction: .up)
            control.tap()
        }
        XCTAssertTrue(app.buttons[desired.libraryTab].waitForExistence(timeout: 5),
                      "Switching language must update the actual tab UI.")
    }

    @MainActor
    private func openEntry(_ id: String, query: String, language: Language, in app: XCUIApplication) {
        let libraryTab = app.buttons[language.libraryTab].firstMatch
        XCTAssertTrue(libraryTab.waitForExistence(timeout: 5))
        libraryTab.tap()
        let search = app.textFields["catalogSearchField"]
        reveal(search, in: app, direction: .down)
        search.tap()
        search.typeText(query + "\n")
        let result = app.buttons["searchResult_\(id)"]
        // Search uses a lazy grid: a result below the visible rows may not
        // exist in accessibility until scrolling materializes that row.
        reveal(result, in: app, direction: .up, maximumSwipes: 60)
        result.tap()
        XCTAssertTrue(reader(in: app).waitForExistence(timeout: 5))
    }

    @MainActor
    private func openImagePreview(for id: String, in app: XCUIApplication) {
        let menu = app.buttons["shareMenu_\(id)"]
        reveal(menu, in: reader(in: app), direction: .up, maximumSwipes: 60)
        menu.tap()
        let imageAction = app.buttons["shareImage_\(id)"]
        XCTAssertTrue(imageAction.waitForExistence(timeout: 5))
        imageAction.tap()
        XCTAssertTrue(element("share.imagePreview", in: app).waitForExistence(timeout: 15))
        XCTAssertTrue(element("share.imageClose", in: app).exists)
    }

    @MainActor
    private func imagePreviewScroll(in app: XCUIApplication) -> XCUIElement {
        app.scrollViews.containing(.any, identifier: "share.imagePreview").firstMatch
    }

    @MainActor
    private func reader(in app: XCUIApplication) -> XCUIElement {
        app.scrollViews["readerScrollView"]
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func reveal(_ control: XCUIElement, in container: XCUIElement,
                        direction: ScrollDirection, maximumSwipes: Int = 24) {
        for _ in 0..<maximumSwipes {
            if control.exists && control.isHittable { return }
            switch direction {
            case .up: container.swipeUp(velocity: .slow)
            case .down: container.swipeDown(velocity: .slow)
            }
        }
        XCTAssertTrue(control.exists && control.isHittable, "Control must be reachable: \(control.identifier)")
    }

    @MainActor
    private func attachScreenshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func removingWhitespace(_ value: String) -> String {
        String(value.filter { !$0.isWhitespace })
    }

    private func numbers(in value: Any?) -> [Int] {
        guard let value else { return [] }
        var groups: [Int] = []
        var digits = ""
        for character in String(describing: value) {
            if let digit = character.wholeNumberValue { digits.append(String(digit)) }
            else if !digits.isEmpty {
                if let number = Int(digits) { groups.append(number) }
                digits = ""
            }
        }
        if let number = Int(digits) { groups.append(number) }
        return groups
    }
}
