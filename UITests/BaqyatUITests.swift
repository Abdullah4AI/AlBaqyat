import XCTest

final class BaqyatUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// No reveal/swipe is allowed between a transition and its bounds check:
    /// scrolling itself can hide an incorrectly restored horizontal offset.
    @MainActor
    func testRestoredReaderKeepsTextInsideViewportWithoutCorrectiveScrolling() throws {
        try runReaderLayoutWorkflow(hideDiacritics: false)
    }

    @MainActor
    func testRestoredReaderWithoutDiacriticsKeepsTextInsideViewport() throws {
        try runReaderLayoutWorkflow(hideDiacritics: true)
    }

    @MainActor
    func testAutomaticAdvanceKeepsReaderInsideViewportAcrossTransitions() throws {
        try runReaderLayoutWorkflow(hideDiacritics: true, automaticAdvance: true)
    }

    @MainActor
    func testDuoFoldKeepsReaderInsideViewport() throws {
        guard ProcessInfo.processInfo.environment["BAQYAT_FOLD_TEST"] == "1" else {
            throw XCTSkip("Requires the explicit host-side Device Hub fold driver.")
        }
        try runReaderLayoutWorkflow(hideDiacritics: true, cycles: 3,
                                    automaticAdvance: true, foldCycles: 3, coldRelaunch: true)
    }

    @MainActor
    private func runReaderLayoutWorkflow(hideDiacritics: Bool, cycles: Int = 3,
                                         automaticAdvance: Bool = false, foldCycles: Int = 0,
                                         coldRelaunch: Bool = false) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        defer { if foldCycles == 0 { XCUIDevice.shared.orientation = .portrait } }
        if hideDiacritics {
            selectTab("الإعدادات", in: app)
            let toggle = app.switches["diacriticsToggle"]
            reveal(toggle, in: app.collectionViews["settingsScreen"], direction: .up)
            if String(describing: toggle.value ?? "") == "1" {
                // SwiftUI exposes the full RTL row as a switch; its actual
                // thumb is at the leading physical edge, not the row centre.
                toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
            }
            let off = NSPredicate { _, _ in String(describing: toggle.value ?? "") == "0" }
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: off, object: nil)], timeout: 4), .completed)
            selectTab("الأذكار", in: app)
        }

        openSearchResult(automaticAdvance ? "zekr-3015" : "zekr-2977",
                         query: automaticAdvance ? "الاستغفار" : "أشهدك", in: app)
        let reader = app.scrollViews["readerScrollView"]
        if automaticAdvance {
            let previousCounter = app.buttons["increment_zekr-3015"]
            reveal(previousCounter, in: reader, direction: .up)
            previousCounter.tap()
            verifyReaderHorizontalBounds("automatic advance before any corrective scroll", app: app)
        }
        let counter = app.buttons["increment_zekr-2977"]
        reveal(counter, in: reader, direction: .up)
        for _ in 0..<3 { counter.tap() }
        XCTAssertTrue(waitForCount(3, element: counter))
        verifyReaderHorizontalBounds("prepared scrolled anchor", app: app)

        if foldCycles > 0 {
            let outerWidth = app.windows.firstMatch.frame.width
            let outerTextFrame = app.descendants(matching: .any).matching(identifier: "dhikrText_zekr-2977").firstMatch.frame
            var failures: [String] = []
            for cycle in 1...foldCycles {
                for posture in ["Open", "Closed"] {
                    print("BAQYAT_FOLD_REQUEST \(posture) \(cycle)")
                    let changed = NSPredicate { _, _ in
                        let width = app.windows.firstMatch.frame.width
                        return posture == "Open" ? width > outerWidth + 100 : abs(width - outerWidth) < 1
                    }
                    let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: changed, object: nil)], timeout: 40)
                    XCTAssertEqual(result, .completed, "Actual window size must change after \(posture), cycle \(cycle)")
                    for sample in 0...1 {
                        if sample == 1 {
                            let settled = expectation(description: "Allow posture animation to settle without gestures")
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { settled.fulfill() }
                            wait(for: [settled], timeout: 4)
                        }
                        let stage = "fold \(posture) \(cycle) \(sample == 0 ? "immediate" : "settled") before any scroll"
                        let text = app.descendants(matching: .any).matching(identifier: "dhikrText_zekr-2977").firstMatch
                        let viewport = reader.frame.intersection(app.windows.firstMatch.frame)
                        let textFrame = text.exists ? text.frame : .null
                        let geometry = "stage=\(stage) viewport=\(viewport) text=\(textFrame) window=\(app.windows.firstMatch.frame)"
                        print("BAQYAT_FOLD_GEOMETRY \(geometry)")
                        let capture = XCTAttachment(screenshot: app.screenshot())
                        capture.name = stage
                        capture.lifetime = .keepAlways
                        add(capture)
                        let hierarchy = XCTAttachment(string: geometry + "\n" + app.debugDescription)
                        hierarchy.name = stage + " geometry"
                        hierarchy.lifetime = .keepAlways
                        add(hierarchy)
                        if sample == 1 {
                            if textFrame.isNull || textFrame.width < 100 || textFrame.minX < viewport.minX - 1 || textFrame.maxX > viewport.maxX + 1 {
                                failures.append(geometry)
                            }
                            if !textFrame.intersects(viewport) {
                                failures.append("Saved reading card is outside the viewport: \(geometry)")
                            }
                            if posture == "Closed" && abs(textFrame.minX - outerTextFrame.minX) > 1 {
                                failures.append("Outer horizontal position changed from \(outerTextFrame.minX): \(geometry)")
                            }
                        }
                    }
                }
            }
            XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
            XCTAssertTrue(waitForCount(3, element: counter), "Fold transitions must preserve the count")
        }

        for index in 0..<cycles {
            let cycle = index + 1
            selectTab("السبحة", in: app)
            selectTab("الأذكار", in: app)
            verifyReaderHorizontalBounds("tab return \(cycle)", app: app)

            XCUIDevice.shared.press(.home)
            app.activate()
            verifyReaderHorizontalBounds("foreground \(cycle)", app: app)

            // In compact presentation back returns to the category list. On a
            // regular-width window the existing sidebar remains reachable.
            let search = app.textFields["catalogSearchField"]
            if !search.isHittable {
                let back = app.buttons["BackButton"]
                if back.exists && back.isHittable { back.tap() }
                else {
                    let button = app.navigationBars.buttons.firstMatch
                    XCTAssertTrue(button.exists && button.isHittable)
                    button.tap()
                }
            }
            let clear = app.buttons["مسح البحث"]
            if clear.exists && clear.isHittable { clear.tap() }
            openSearchResult("zekr-2977", query: "أشهدك", in: app)
            verifyReaderHorizontalBounds("reader re-entry \(cycle)", app: app)
        }
        if coldRelaunch {
            app.terminate()
            app.launchArguments = ["-ui-testing"]
            app.launch()
            let category = app.buttons["category_category-137"]
            if category.waitForExistence(timeout: 5) && category.isHittable {
                category.tap()
                let resume = app.buttons["resumeReading_category-137"]
                XCTAssertTrue(resume.waitForExistence(timeout: 5))
                resume.tap()
            }
            verifyReaderHorizontalBounds("cold relaunch saved category", app: app)
            let restoredText = app.descendants(matching: .any).matching(identifier: "dhikrText_zekr-2977").firstMatch
            XCTAssertTrue(restoredText.frame.intersects(app.scrollViews["readerScrollView"].frame))
            XCTAssertTrue(waitForCount(3, element: app.buttons["increment_zekr-2977"]))
        }
        if foldCycles == 0 {
            XCUIDevice.shared.orientation = .landscapeLeft
            verifyReaderHorizontalBounds("requested landscape orientation", app: app)
            XCUIDevice.shared.orientation = .portrait
            verifyReaderHorizontalBounds("portrait return", app: app)
        }
    }

    @MainActor
    private func verifyReaderHorizontalBounds(_ stage: String, app: XCUIApplication,
                                               file: StaticString = #filePath, line: UInt = #line) {
        let reader = app.scrollViews["readerScrollView"]
        let text = app.descendants(matching: .any).matching(identifier: "dhikrText_zekr-2977").firstMatch
        XCTAssertTrue(reader.waitForExistence(timeout: 5), file: file, line: line)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = stage + " pre-check hierarchy"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
        let earlyCapture = XCTAttachment(screenshot: app.screenshot())
        earlyCapture.name = stage + " before bounds check"
        earlyCapture.lifetime = .keepAlways
        add(earlyCapture)
        XCTAssertTrue(text.waitForExistence(timeout: 5), file: file, line: line)
        // Read geometry before gestures, even on the failing path.
        let viewport = reader.frame.intersection(app.windows.firstMatch.frame)
        let textFrame = text.frame
        let geometry = "stage=\(stage) viewport=\(viewport) text=\(textFrame) window=\(app.windows.firstMatch.frame)"
        print("BAQYAT_LAYOUT \(geometry)")
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = stage
        capture.lifetime = .keepAlways
        add(capture)
        let evidence = XCTAttachment(string: geometry + "\n" + app.debugDescription)
        evidence.name = stage + " geometry"
        evidence.lifetime = .keepAlways
        add(evidence)
        XCTAssertGreaterThan(textFrame.width, 100, file: file, line: line)
        XCTAssertGreaterThanOrEqual(textFrame.minX, viewport.minX - 1, geometry, file: file, line: line)
        XCTAssertLessThanOrEqual(textFrame.maxX, viewport.maxX + 1, geometry, file: file, line: line)
    }

    /// Capture actual, reproducible app states on the selected simulator. The
    /// caller chooses device orientation, appearance and status-bar overrides.
    /// Only the isolated UI-testing state file is reset; user progress is unused.
    @MainActor
    func testCaptureArabicStoreScreens() throws {
        try captureLocalizedStoreScreens(inEnglish: false)
    }

    @MainActor
    func testCaptureEnglishStoreScreens() throws {
        try captureLocalizedStoreScreens(inEnglish: true)
    }

    @MainActor
    func testCaptureArabicDarkReaderStoreScreen() throws {
        try captureLocalizedStoreScreens(inEnglish: false, darkReaderOnly: true)
    }

    @MainActor
    func testCaptureEnglishDarkReaderStoreScreen() throws {
        try captureLocalizedStoreScreens(inEnglish: true, darkReaderOnly: true)
    }

    @MainActor
    private func captureLocalizedStoreScreens(inEnglish: Bool, darkReaderOnly: Bool = false) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()

        if inEnglish {
            selectTab("الإعدادات", in: app)
            let picker = app.descendants(matching: .any).matching(identifier: "languagePicker").firstMatch
            XCTAssertTrue(picker.waitForExistence(timeout: 5))
            picker.tap()
            let english = app.descendants(matching: .any).matching(identifier: "language_en").firstMatch
            XCTAssertTrue(english.waitForExistence(timeout: 5))
            english.tap()
            XCTAssertTrue(app.buttons["Adhkar"].waitForExistence(timeout: 5),
                          "English store assets must show the real localized interface.")
            selectTab("Adhkar", in: app)
        }

        if darkReaderOnly {
            selectTab(inEnglish ? "Settings" : "الإعدادات", in: app)
            let settings = app.collectionViews["settingsScreen"]
            XCTAssertTrue(settings.waitForExistence(timeout: 5))
            let appearance = app.descendants(matching: .any).matching(identifier: "appearancePicker").firstMatch
            reveal(appearance, in: settings, direction: .up)
            appearance.tap()
            let dark = app.buttons[inEnglish ? "Dark" : "داكن"].firstMatch
            XCTAssertTrue(dark.waitForExistence(timeout: 5))
            dark.tap()
            // Reopen the saved appearance before reading. This avoids carrying
            // an in-flight system appearance transition into the capture flow.
            app.terminate()
            app.launchArguments = ["-ui-testing"]
            app.launch()
            selectTab(inEnglish ? "Adhkar" : "الأذكار", in: app)
        }

        let morning = app.buttons["category_category-137"]
        XCTAssertTrue(morning.waitForExistence(timeout: 8))
        XCTAssertTrue(app.textFields["catalogSearchField"].exists)
        XCTAssertFalse(app.buttons["الكنوز"].exists)
        if !darkReaderOnly { captureStoreScreen("store-01-library", in: app) }

        // Arabic shows complete Al-Ikhlas with its three-repetition target.
        // English shows a short complete Qur'anic supplication and the exact
        // recovered English translation together at the default reading size.
        let entryID = inEnglish ? "zekr-358" : "zekr-84"
        openSearchResult(entryID, query: inEnglish ? "ربنا تقبل" : "خبيب", in: app)
        // A regular-width sidebar remains visible beside the reading pane.
        // Restore its categories after selecting the search result.
        let clearSearch = app.buttons[inEnglish ? "Clear search" : "مسح البحث"]
        if clearSearch.exists && clearSearch.isHittable { clearSearch.tap() }
        let reader = app.scrollViews["readerScrollView"]
        let counter = app.buttons["increment_\(entryID)"]
        reveal(counter, in: reader, direction: .up)
        if !inEnglish {
            counter.tap()
            counter.tap()
        }
        XCTAssertTrue(waitForCount(inEnglish ? 0 : 2, element: counter))
        XCTAssertTrue(app.staticTexts["dhikrText_\(entryID)"].exists)
        if inEnglish {
            let translation = app.staticTexts["translationText_\(entryID)"]
            XCTAssertTrue(translation.exists)
            XCTAssertTrue(translation.label.contains("Our Lord! Accept (this service) from us."))
        }
        let favorite = app.buttons["favorite_\(entryID)"]
        reveal(favorite, in: reader, direction: .down)
        favorite.tap()
        XCTAssertEqual(favorite.label, inEnglish ? "Remove favorite" : "إزالة من المفضلة")
        alignStoreReaderHeading("readerHeading_\(entryID)", in: reader, app: app)
        if darkReaderOnly {
            captureStoreScreen("store-05-dark-reader", in: app)
            return
        }
        captureStoreScreen(inEnglish ? "store-02-quran-reader" : "store-02-morning-reader", in: app)

        selectTab(inEnglish ? "Tasbih" : "السبحة", in: app)
        let goal = app.descendants(matching: .any).matching(identifier: "tasbihGoal").firstMatch
        XCTAssertTrue(goal.waitForExistence(timeout: 5))
        reveal(goal, in: app, direction: .up)
        goal.tap()
        let unlimited = app.buttons.matching(NSPredicate(format: "label == %@", inEnglish ? "Unlimited" : "لا محدود")).firstMatch
        XCTAssertTrue(unlimited.waitForExistence(timeout: 3))
        unlimited.tap()
        let tasbih = app.buttons["tasbihIncrement"]
        reveal(tasbih, in: app, direction: .down)
        for _ in 0..<42 { tasbih.tap() }
        XCTAssertTrue(waitForCount(42, element: tasbih))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "tasbihUnlimited").firstMatch.exists)
        captureStoreScreen("store-03-unlimited-tasbih", in: app)

        selectTab(inEnglish ? "Settings" : "الإعدادات", in: app)
        let name = app.staticTexts["aboutAppName"]
        let settings = app.collectionViews["settingsScreen"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        revealStoreSettingsName(name, in: settings, app: app)
        XCTAssertEqual(name.label, inEnglish ? "AlBaqyat AlSalehat" : "الباقيات الصالحات")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "developerAccountLink").firstMatch.exists)
        captureStoreScreen("store-04-settings", in: app)
    }

    @MainActor
    private func captureStoreScreen(_ name: String, in app: XCUIApplication) {
        // The host's screenshot-only watcher takes the native framebuffer during
        // this bounded stable window. XCTest rounds some Duo dimensions by one
        // pixel, so its attachments below remain diagnostic previews.
        FileHandle.standardOutput.write(Data("BAQYAT_NATIVE_CAPTURE_READY \(name)\n".utf8))
        Thread.sleep(forTimeInterval: 4)
        FileHandle.standardOutput.write(Data("BAQYAT_NATIVE_CAPTURE_END \(name)\n".utf8))
        // The Duo's primary screen can remain its outer display while the app
        // occupies the inner display. Capture every publicly enumerated active
        // screen; select deliverables by their verified native pixel dimensions,
        // never by an assumed display order or a stale application rectangle.
        let screens = XCUIScreen.screens
        XCTAssertFalse(screens.isEmpty, "At least one public screen must be available.")
        var details = ["window=\(app.windows.firstMatch.frame); orientation=\(XCUIDevice.shared.orientation.rawValue); activeScreens=\(screens.count)"]
        for (index, screen) in screens.enumerated() {
            let screenshot = screen.screenshot()
            let screenName = screens.count == 1 ? name : "\(name)-screen-\(index)"
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = screenName
            attachment.lifetime = .keepAlways
            add(attachment)
            let image = screenshot.image
            details.append("\(screenName): imageSize=\(image.size); scale=\(image.scale); imageOrientation=\(image.imageOrientation.rawValue); bitmapPixels=\(image.cgImage?.width ?? 0)x\(image.cgImage?.height ?? 0)")
        }
        let geometry = XCTAttachment(string: details.joined(separator: "\n"))
        geometry.name = "\(name)-geometry"
        geometry.lifetime = .keepAlways
        add(geometry)
    }

    @MainActor
    private func alignStoreReaderHeading(_ identifier: String, in reader: XCUIElement,
                                         app: XCUIApplication) {
        let heading = app.staticTexts[identifier]
        for _ in 0..<10 {
            guard heading.exists else {
                reader.swipeUp(velocity: .slow)
                continue
            }
            let viewport = storeCaptureViewport(reader, app: app)
            let distance = heading.frame.minY - (viewport.minY + 20)
            if abs(distance) <= 14 { return }
            // Use a measured drag inside the reading pane. A full swipe down
            // merely to reveal its bookmark can leave the previous card visible.
            let travel = min(abs(distance), viewport.height * 0.65)
            let startY = distance > 0 ? viewport.maxY - 20 : viewport.minY + 20
            let endY = startY + (distance > 0 ? -travel : travel)
            let origin = reader.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: viewport.midX - reader.frame.minX,
                                                   dy: startY - reader.frame.minY))
            let end = origin.withOffset(CGVector(dx: viewport.midX - reader.frame.minX,
                                                 dy: endY - reader.frame.minY))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow,
                        thenHoldForDuration: 0.2)
        }
        guard heading.exists else {
            XCTFail("The selected reading heading must exist before capture: \(identifier)")
            return
        }
        let viewport = storeCaptureViewport(reader, app: app)
        XCTAssertTrue(heading.isHittable && heading.frame.minY >= viewport.minY - 8
                      && heading.frame.minY < viewport.minY + 110,
                      "The selected reading card must begin near the top of its visible pane.")
    }

    @MainActor
    private func revealStoreSettingsName(_ name: XCUIElement, in settings: XCUIElement,
                                         app: XCUIApplication) {
        for _ in 0..<12 {
            let viewport = storeCaptureViewport(settings, app: app)
            if name.exists && name.isHittable && viewport.contains(name.frame) { return }
            // The real Form is a bounded collection view on inner Duo/iPad.
            // Keep the gesture inside it, away from the sidebar/tab rail.
            let start = settings.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.78))
            let end = settings.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow,
                        thenHoldForDuration: 0.2)
        }
        guard name.exists else {
            XCTFail("The settings app-name row did not become visible after scrolling its Form.")
            return
        }
        XCTAssertTrue(name.isHittable && storeCaptureViewport(settings, app: app).contains(name.frame),
                      "The settings app-name row must be fully visible before capture.")
    }

    @MainActor
    private func storeCaptureViewport(_ container: XCUIElement, app: XCUIApplication) -> CGRect {
        var viewport = container.frame.intersection(app.windows.firstMatch.frame)
        for bar in app.navigationBars.allElementsBoundByIndex where bar.isHittable {
            let frame = bar.frame
            let overlap = min(frame.maxX, viewport.maxX) - max(frame.minX, viewport.minX)
            if frame.width > frame.height && overlap > viewport.width / 2 && frame.minY < viewport.midY {
                let bottom = viewport.maxY
                viewport.origin.y = max(viewport.minY, frame.maxY)
                viewport.size.height = max(0, bottom - viewport.minY)
            }
        }
        for bar in app.tabBars.allElementsBoundByIndex where bar.isHittable {
            let frame = bar.frame
            if frame.width > frame.height && frame.minY > viewport.midY {
                viewport.size.height = min(viewport.height, frame.minY - viewport.minY)
            }
        }
        return viewport.insetBy(dx: 0, dy: 12)
    }

    @MainActor
    func testSearchSourceAndAccessibleCounter() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()
        XCUIDevice.shared.orientation = .portrait
        let search = app.textFields["catalogSearchField"]
        for _ in 0..<5 {
            if search.exists && search.isHittable { break }
            app.swipeDown()
        }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("الخلاء\n")
        let result = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "searchResult_")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        reveal(result, in: app, direction: .up)
        result.tap()
        let reader = app.scrollViews["readerScrollView"]
        XCTAssertTrue(reader.waitForExistence(timeout: 5))
        let increment = try firstVisibleIncrement(in: reader)
        increment.tap()
        reveal(increment, in: reader, direction: .down)
        XCTAssertTrue(waitForCount(1, element: increment))
        let entryID = String(increment.identifier.dropFirst("increment_".count))
        let source = app.buttons["source_\(entryID)"]
        reveal(source, in: reader, direction: .down)
        source.tap()
        XCTAssertTrue(app.navigationBars["المصدر والتفاصيل"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["تم"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Accessible source detail"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testReadingAndTasbihProgressSurviveRotationAndRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()
        defer { XCUIDevice.shared.orientation = .portrait }

        XCTAssertFalse(app.buttons["الكنوز"].exists)
        XCTAssertFalse(app.staticTexts["الكنوز"].exists)
        let categories = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "category_"))
        XCTAssertTrue(categories.firstMatch.waitForExistence(timeout: 10), "The category library should load from the bundled corpus.")
        let category = categories.firstMatch
        let categoryID = category.identifier
        reveal(category, in: app, direction: .up)
        category.tap()
        let firstCard = app.buttons["entryCard_category-137_zekr-3013"]
        XCTAssertTrue(firstCard.waitForExistence(timeout: 5))
        firstCard.tap()

        let reader = app.scrollViews["readerScrollView"]
        XCTAssertTrue(reader.waitForExistence(timeout: 5))
        let increment = try firstVisibleIncrement(in: reader)
        let incrementID = increment.identifier
        let entryID = String(incrementID.dropFirst("increment_".count))
        let initialCount = try XCTUnwrap(firstNumber(increment.value))
        increment.tap()
        reveal(increment, in: reader, direction: .down)
        XCTAssertTrue(waitForCount(initialCount + 1, element: increment))

        let favorite = app.buttons["favorite_\(entryID)"]
        alignStoreReaderHeading("readerHeading_\(entryID)", in: reader, app: app)
        XCTAssertTrue(storeCaptureViewport(reader, app: app).contains(favorite.frame),
                      "The bookmark must be inside the visible reading pane before tapping.")
        favorite.tap()
        let favoriteUpdated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "إزالة من المفضلة"), object: favorite)
        XCTAssertEqual(XCTWaiter.wait(for: [favoriteUpdated], timeout: 4), .completed)
        reveal(increment, in: reader, direction: .up)

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.scrollViews["readerScrollView"].waitForExistence(timeout: 5))
        XCTAssertTrue(waitForCount(initialCount + 1, element: app.buttons[incrementID]))
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(waitForCount(initialCount + 1, element: app.buttons[incrementID]))

        // Use buttons instead of assuming tab bars stay horizontal on Duo.
        selectTab("السبحة", in: app)
        let tasbih = app.buttons["tasbihIncrement"]
        XCTAssertTrue(tasbih.waitForExistence(timeout: 5))
        XCTAssertTrue(waitForCount(0, element: tasbih))
        tasbih.tap()
        tasbih.tap()
        XCTAssertTrue(waitForCount(2, element: tasbih))
        XCUIDevice.shared.orientation = .landscapeRight
        XCTAssertTrue(waitForCount(2, element: app.buttons["tasbihIncrement"]))

        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        selectTab("السبحة", in: app)
        XCTAssertTrue(waitForCount(2, element: app.buttons["tasbihIncrement"]))
        selectTab("الأذكار", in: app)

        // Compact layouts can restore the sidebar; reopening the persisted category
        // must reveal the saved counter and favorite state without a reset.
        if !app.buttons[incrementID].exists {
            let restoredCategory = app.buttons[categoryID]
            XCTAssertTrue(restoredCategory.waitForExistence(timeout: 5))
            reveal(restoredCategory, in: app, direction: .up)
            restoredCategory.tap()
            let restoredCard = app.buttons["entryCard_category-137_\(entryID)"]
            reveal(restoredCard, in: app.scrollViews["categoryCollection_category-137"], direction: .up)
            restoredCard.tap()
        }
        let restoredReader = app.scrollViews["readerScrollView"]
        XCTAssertTrue(restoredReader.waitForExistence(timeout: 5))
        let restoredIncrement = app.buttons[incrementID]
        reveal(restoredIncrement, in: restoredReader, direction: .up)
        XCTAssertTrue(waitForCount(initialCount + 1, element: restoredIncrement))
        let restoredFavorite = app.buttons["favorite_\(entryID)"]
        reveal(restoredFavorite, in: restoredReader, direction: .down)
        XCTAssertEqual(restoredFavorite.label, "إزالة من المفضلة")
        XCTAssertFalse(app.buttons["الكنوز"].exists)
        let restoredText = app.descendants(matching: .any).matching(identifier: "dhikrText_\(entryID)").firstMatch
        let restoredViewport = restoredReader.frame.intersection(app.windows.firstMatch.frame)
        let restoredFrame = restoredText.frame
        print("BAQYAT_IPAD_RESTORED viewport=\(restoredViewport) text=\(restoredFrame) window=\(app.windows.firstMatch.frame)")
        XCTAssertGreaterThan(restoredFrame.width, 100)
        XCTAssertGreaterThanOrEqual(restoredFrame.minX, restoredViewport.minX - 1)
        XCTAssertLessThanOrEqual(restoredFrame.maxX, restoredViewport.maxX + 1)
        XCTAssertTrue(restoredFrame.intersects(restoredViewport))
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        capture.name = "Reading progress restored after rotation and relaunch"
        capture.lifetime = .keepAlways
        add(capture)
    }

    @MainActor
    func testReaderAdvancesOnlyAtCompletionAndDoesNotAdvanceRestoredCompletedEntry() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()
        XCUIDevice.shared.orientation = .portrait

        // These adjacent morning cards contain distinct surahs, each with target 3.
        openSearchResult("zekr-84", query: "خبيب", in: app)
        let reader = app.scrollViews["readerScrollView"]
        let increment = app.buttons["increment_zekr-84"]
        reveal(increment, in: reader, direction: .up)
        XCTAssertTrue(waitForCount(0, element: increment))

        for expectedCount in 1...2 {
            let originalFrame = increment.frame
            increment.tap()
            XCTAssertTrue(waitForCount(expectedCount, element: increment))
            assertPositionUnchanged(increment, from: originalFrame,
                                    message: "An incomplete counter must not advance the reader.")
        }

        increment.tap()
        assertHeadingNearTop("zekr-484", in: reader, app: app)
        XCTAssertTrue(waitForCount(0, element: app.buttons["increment_zekr-484"]),
                      "Advancing must not increment the next entry.")

        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()

        // Reopen the saved completed card. Its restored count must not act like a new tap.
        openSearchResult("zekr-84", query: "خبيب", in: app)
        let restoredReader = app.scrollViews["readerScrollView"]
        assertHeadingNearTop("zekr-84", in: restoredReader, app: app)
        let restoredHeading = app.staticTexts["readerHeading_zekr-84"]
        assertPositionUnchanged(restoredHeading, from: restoredHeading.frame,
                                message: "Restoring a completed entry must not advance the reader.")
        let restoredCounter = app.buttons["increment_zekr-84"]
        XCTAssertTrue(waitForCount(3, element: restoredCounter))
        XCTAssertFalse(restoredCounter.isEnabled)
    }

    @MainActor
    func testCompletingLastReaderEntryDoesNotWrapToFirst() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()
        XCUIDevice.shared.orientation = .portrait

        // This search result opens category-294, whose last card is zekr-241 (target 1).
        openSearchResult("zekr-241", query: "التكبير والتسبيح في سير السفر", in: app)
        let reader = app.scrollViews["readerScrollView"]
        let increment = app.buttons["increment_zekr-241"]
        reveal(increment, in: reader, direction: .up)
        XCTAssertTrue(waitForCount(0, element: increment))
        let originalFrame = increment.frame
        increment.tap()
        XCTAssertTrue(waitForCount(1, element: increment))
        XCTAssertFalse(increment.isEnabled)
        assertPositionUnchanged(increment, from: originalFrame,
                                message: "Completing the final entry must leave the reader in place.")
    }

    @MainActor
    func testHiddenOriginalKeepsItsOwnFavoriteCounterSourceAndPersistedState() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()
        XCUIDevice.shared.orientation = .portrait
        defer { app.terminate() }

        openSearchResult("zekr-3001", query: "دعوات المكروب", in: app,
                         readerIdentifier: "originalReaderScrollView")
        let original = app.scrollViews["originalReaderScrollView"]
        XCTAssertFalse(original.buttons["increment_zekr-2986"].exists,
                       "Opening an original search result must not redirect to the retained category record.")
        let favorite = original.buttons["favorite_zekr-3001"]
        reveal(favorite, in: original, direction: .down)
        XCTAssertEqual(favorite.label, "إضافة إلى المفضلة")
        favorite.tap()
        XCTAssertEqual(favorite.label, "إزالة من المفضلة")

        let increment = original.buttons["increment_zekr-3001"]
        reveal(increment, in: original, direction: .up)
        XCTAssertTrue(waitForCount(0, element: increment))
        increment.tap()
        XCTAssertTrue(waitForCount(1, element: increment))
        XCTAssertTrue(increment.isEnabled)

        let source = original.buttons["source_zekr-3001"]
        reveal(source, in: original, direction: .down)
        source.tap()
        let sourceNavigation = app.navigationBars["المصدر والتفاصيل"]
        XCTAssertTrue(sourceNavigation.waitForExistence(timeout: 5))
        // Exact recovered citation, including this original record's punctuation.
        XCTAssertTrue(app.staticTexts["أبو داود (5090)، والنسائي في الكبرى (9766، 10332)."].waitForExistence(timeout: 5))
        sourceNavigation.buttons["تم"].tap()

        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        openSearchResult("zekr-3001", query: "دعوات المكروب", in: app,
                         readerIdentifier: "originalReaderScrollView")
        let restored = app.scrollViews["originalReaderScrollView"]
        let restoredFavorite = restored.buttons["favorite_zekr-3001"]
        reveal(restoredFavorite, in: restored, direction: .down)
        XCTAssertEqual(restoredFavorite.label, "إزالة من المفضلة")
        let restoredCounter = restored.buttons["increment_zekr-3001"]
        reveal(restoredCounter, in: restored, direction: .up)
        XCTAssertTrue(waitForCount(1, element: restoredCounter))
        XCTAssertFalse(restored.buttons["increment_zekr-2986"].exists)
        app.buttons["تم"].firstMatch.tap()
        let clear = app.buttons["مسح البحث"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        clear.tap()
        let favorites = app.switches["favoritesFilter"]
        reveal(favorites, in: app.scrollViews["libraryScrollView"], direction: .down)
        favorites.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
        let savedResult = app.buttons["searchResult_zekr-3001"]
        XCTAssertTrue(savedResult.waitForExistence(timeout: 5), "The new home favorites filter must retain original saved records.")
        XCTAssertFalse(app.buttons["category_category-137"].exists)
    }

    private enum ScrollDirection { case up, down }

    @MainActor
    private func openSearchResult(_ entryID: String, query: String, in app: XCUIApplication,
                                  readerIdentifier: String = "readerScrollView") {
        let search = app.textFields["catalogSearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        reveal(search, in: app, direction: .down)
        search.tap()
        search.typeText(query + "\n")
        let result = app.buttons["searchResult_\(entryID)"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        reveal(result, in: app, direction: .up)
        result.tap()
        XCTAssertTrue(app.scrollViews[readerIdentifier].waitForExistence(timeout: 5))
    }

    @MainActor
    private func assertHeadingNearTop(_ entryID: String, in reader: XCUIElement,
                                      app: XCUIApplication,
                                      file: StaticString = #filePath, line: UInt = #line) {
        let heading = app.staticTexts["readerHeading_\(entryID)"]
        let predicate = NSPredicate { _, _ in
            guard heading.exists && heading.isHittable else { return false }
            let readerFrame = reader.frame
            let topNavigationBottom = app.navigationBars.allElementsBoundByIndex.compactMap { bar -> CGFloat? in
                guard bar.isHittable else { return nil }
                let frame = bar.frame
                let horizontalOverlap = min(frame.maxX, readerFrame.maxX) - max(frame.minX, readerFrame.minX)
                // Duo can present navigation as a vertical rail. A sidebar's
                // separate bar also must not define the detail reader's top.
                guard frame.width > frame.height,
                      horizontalOverlap > readerFrame.width / 2 else { return nil }
                return frame.maxY
            }.max() ?? readerFrame.minY
            let visibleTop = max(readerFrame.minY, topNavigationBottom)
            return heading.frame.minY >= visibleTop - 8 && heading.frame.minY <= visibleTop + 120
        }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        let result = XCTWaiter.wait(for: [expectation], timeout: 5)
        if result != .completed {
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "Reader advance failed to align \(entryID)"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            let navigation = app.navigationBars.allElementsBoundByIndex.map {
                "\($0.label): frame=\($0.frame), hittable=\($0.isHittable)"
            }.joined(separator: "\n")
            let frames = XCTAttachment(string: """
            heading=\(entryID), exists=\(heading.exists), hittable=\(heading.isHittable), frame=\(heading.frame)
            reader=\(reader.frame)
            app=\(app.frame)
            navigationBars:
            \(navigation)

            \(app.debugDescription)
            """)
            frames.name = "Reader advance geometry and accessibility tree"
            frames.lifetime = .keepAlways
            add(frames)
        }
        XCTAssertEqual(result, .completed,
                       "Expected \(entryID) near the top of the reader.", file: file, line: line)
    }

    @MainActor
    private func assertPositionUnchanged(_ element: XCUIElement, from originalFrame: CGRect,
                                         message: String,
                                         file: StaticString = #filePath, line: UInt = #line) {
        let moved = NSPredicate { _, _ in
            !element.exists || !element.isHittable || abs(element.frame.minY - originalFrame.minY) > 8
        }
        let expectation = XCTNSPredicateExpectation(predicate: moved, object: nil)
        expectation.isInverted = true
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 1), .completed,
                       message, file: file, line: line)
    }

    @MainActor
    private func selectTab(_ label: String, in app: XCUIApplication) {
        let button = app.buttons[label].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing tab: \(label)")
        button.tap()
    }

    @MainActor
    private func firstVisibleIncrement(in reader: XCUIElement) throws -> XCUIElement {
        let query = reader.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "increment_"))
        for _ in 0..<14 {
            if let button = query.allElementsBoundByIndex.first(where: { $0.isHittable && $0.isEnabled }) {
                return button
            }
            reader.swipeUp()
        }
        XCTFail("No reachable repetition button was found in the reader.")
        throw UIFlowError.missingCounter
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in container: XCUIElement, direction: ScrollDirection) {
        for _ in 0..<14 {
            if element.exists && element.isHittable { return }
            switch direction {
            case .up: container.swipeUp()
            case .down: container.swipeDown()
            }
        }
        XCTAssertTrue(element.exists && element.isHittable, "Control should be reachable: \(element.identifier)")
    }

    @MainActor
    private func waitForCount(_ expected: Int, element: XCUIElement) -> Bool {
        let predicate = NSPredicate { _, _ in
            element.exists && self.firstNumber(element.value) == expected
        }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        return XCTWaiter.wait(for: [expectation], timeout: 5) == .completed
    }

    private func firstNumber(_ value: Any?) -> Int? {
        guard let value else { return nil }
        var digits = ""
        for character in String(describing: value) {
            if let digit = character.wholeNumberValue { digits.append(String(digit)) }
            else if !digits.isEmpty { break }
        }
        return Int(digits)
    }

    private enum UIFlowError: Error { case missingCounter }
}
