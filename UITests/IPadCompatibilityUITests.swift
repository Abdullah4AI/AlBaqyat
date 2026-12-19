import XCTest
import UIKit

/// Run on a dedicated iPad simulator, including a second pass at the largest
/// accessibility text size. This test does not manufacture a resized app frame.
final class IPadCompatibilityUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    func testIPadRTLReadingAndTasbihSurvivePortraitLandscapeAndRelaunch() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "iPad-only compatibility coverage")
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }

        let search = app.textFields["catalogSearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        reveal(search, in: app, swipeUp: false)
        search.tap()
        search.typeText("الذكر قبل الوضوء\n")
        let result = app.buttons["searchResult_zekr-19"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        reveal(result, in: app, swipeUp: true)
        result.tap()

        let reader = app.scrollViews["readerScrollView"]
        XCTAssertTrue(reader.waitForExistence(timeout: 5))
        let increment = app.buttons["increment_zekr-19"]
        reveal(increment, in: reader, swipeUp: true)
        increment.tap()
        XCTAssertTrue(waitForCount(1, element: increment))
        // The redesigned library uses a full-width navigation stack. Reading
        // must remain inside its viewport rather than reserving an empty sidebar.
        let text = element("dhikrText_zekr-19", in: app)
        let viewport = reader.frame.intersection(app.windows.firstMatch.frame)
        XCTAssertGreaterThan(reader.frame.width, 400)
        XCTAssertGreaterThanOrEqual(text.frame.minX, viewport.minX - 1)
        XCTAssertLessThanOrEqual(text.frame.maxX, viewport.maxX + 1)
        attachScreenshot("iPad landscape Arabic RTL reading", app: app)

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(waitForCount(1, element: app.buttons["increment_zekr-19"]))
        attachScreenshot("iPad portrait Arabic reader preserves its counter", app: app)

        selectTab("السبحة", in: app)
        let goal = element("tasbihGoal", in: app)
        reveal(goal, in: app, swipeUp: true)
        goal.tap()
        let hundred = app.buttons.matching(NSPredicate(format: "label IN %@", ["100", "١٠٠", "۱۰۰"])).firstMatch
        XCTAssertTrue(hundred.waitForExistence(timeout: 3))
        hundred.tap()
        let counter = app.buttons["tasbihIncrement"]
        reveal(counter, in: app, swipeUp: false)
        for _ in 0..<7 { counter.tap() }
        XCTAssertTrue(waitForCount(7, element: counter))

        XCUIDevice.shared.orientation = .landscapeRight
        XCTAssertTrue(waitForCount(7, element: app.buttons["tasbihIncrement"]))
        assertGoal100(in: app)
        attachScreenshot("iPad landscape tasbih seven with cycle one hundred", app: app)
        attachText("iPad application accessibility hierarchy", text: app.debugDescription)

        XCUIDevice.shared.press(.home)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(home.wait(for: .runningForeground, timeout: 5))
        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        selectTab("السبحة", in: app)
        XCTAssertTrue(waitForCount(7, element: app.buttons["tasbihIncrement"]))
        assertGoal100(in: app)
        attachScreenshot("iPad tasbih restored after background process termination", app: app)
        XCTAssertFalse(app.buttons["الكنوز"].exists)
    }

    @MainActor
    private func selectTab(_ label: String, in app: XCUIApplication) {
        let tab = app.buttons[label].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 5))
        tab.tap()
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func reveal(_ control: XCUIElement, in container: XCUIElement, swipeUp: Bool) {
        for _ in 0..<12 {
            if control.exists && control.isHittable { return }
            if swipeUp { container.swipeUp() } else { container.swipeDown() }
        }
        XCTAssertTrue(control.exists && control.isHittable, "Control must remain reachable: \(control.identifier)")
    }

    @MainActor
    private func assertGoal100(in app: XCUIApplication) {
        let goal = element("tasbihGoal", in: app)
        XCTAssertTrue(goal.waitForExistence(timeout: 3))
        XCTAssertEqual(firstNumber(goal.value) ?? firstNumber(goal.label), 100)
    }

    @MainActor
    private func waitForCount(_ expected: Int, element: XCUIElement) -> Bool {
        let predicate = NSPredicate { _, _ in
            element.exists && self.firstNumber(element.value) == expected
        }
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)], timeout: 5) == .completed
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

    @MainActor
    private func attachScreenshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func attachText(_ name: String, text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

/// Run unchanged on compact iPhone/Duo outer and regular iPad/Duo inner.
/// Actual fold transitions are covered by the separately coordinated host driver.
final class LayoutRedesignUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    func testCategoryCardsExposeNextCardOrRegularGridAndRepeatNavigation() {
        let app = launchFresh()
        defer { app.terminate() }
        assertHomeCardLayout(in: app, arabic: true)
        capture("Redesign Arabic home cards")
        let carousel = app.scrollViews["categoryCarousel_category-137"]
        if carousel.exists {
            carousel.swipeRight(velocity: .slow)
            let second = carousel.buttons["entryCard_category-137_zekr-84"].firstMatch
            XCTAssertTrue(waitUntil { self.isHorizontallyInside(second, container: carousel, app: app) },
                          "A forward RTL swipe must expose the second card fully.")
            tapVisible(second, in: app)
            XCTAssertTrue(app.scrollViews["readerScrollView"].waitForExistence(timeout: 5))
            assertReaderTextBounds("zekr-84", in: app)
            goBack(to: "libraryScrollView", in: app)
            // Returning to the home screen may correctly retain its carousel
            // position. Explicitly return to its first card before checking it.
            app.scrollViews["categoryCarousel_category-137"].swipeLeft(velocity: .slow)
            assertHomeCardLayout(in: app, arabic: true)
        }

        for cycle in 1...3 {
            openMorningCollection(in: app, language: .arabic)
            capture("Redesign category collection cycle \(cycle)")
            openFirstMorningCard(in: app)
            assertReaderTextBounds("zekr-3013", in: app)
            capture("Redesign reader cycle \(cycle)")
            goBack(to: "categoryCollection_category-137", in: app)
            goBack(to: "libraryScrollView", in: app)
            assertHomeCardLayout(in: app, arabic: true)
        }
    }

    @MainActor
    func testDuoRedesignedHomeAndTasbihFold() throws {
        guard ProcessInfo.processInfo.environment["BAQYAT_FOLD_TEST"] == "1" else {
            throw XCTSkip("Requires the explicit host-side Device Hub fold driver.")
        }
        let app = launchFresh()
        defer { app.terminate() }
        let outerWidth = app.windows.firstMatch.frame.width
        XCTAssertLessThan(outerWidth, 700, "Start the dedicated Duo test on its outer display.")
        assertHomeCardLayout(in: app, arabic: true, allowReveal: false)
        capture("Redesign home outer before any corrective scroll")
        for posture in ["Open", "Closed"] {
            requestPosture(posture, cycle: 1, outerWidth: outerWidth, app: app)
            assertHomeCardLayout(in: app, arabic: true, allowReveal: false)
            capture("Redesign home \(posture) settled without corrective scrolling")
        }

        selectTab(Language.arabic.tasbih, in: app)
        let counter = app.buttons["tasbihIncrement"]
        assertCountActionGeometry(in: app)
        for _ in 0..<3 { counter.tap() }
        XCTAssertTrue(waitForCount(3, counter: counter))
        capture("Redesign tasbih outer count three before folding")
        for posture in ["Open", "Closed"] {
            requestPosture(posture, cycle: 2, outerWidth: outerWidth, app: app)
            assertCountActionGeometry(in: app)
            XCTAssertTrue(waitForCount(3, counter: app.buttons["tasbihIncrement"]),
                          "Folding must not alter standalone progress.")
            capture("Redesign tasbih \(posture) preserves count three")
        }
    }

    @MainActor
    func testTasbihCountActionStaysLowAndResetRemainsSeparate() {
        let app = launchFresh()
        defer { app.terminate() }
        selectTab(Language.arabic.tasbih, in: app)
        let counter = app.buttons["tasbihIncrement"]
        assertCountActionGeometry(in: app)
        XCTAssertTrue(waitForCount(0, counter: counter))
        XCTAssertFalse(app.buttons["tasbihReset"].isEnabled)

        for _ in 0..<3 { counter.tap() }
        XCTAssertTrue(waitForCount(3, counter: counter))
        let countDisplay = element("tasbihCount", in: app)
        reveal(countDisplay, in: app.scrollViews.firstMatch, app: app, upward: false)
        tapVisible(countDisplay, in: app)
        XCTAssertTrue(waitForCount(3, counter: counter), "Tapping the count display must not increment.")
        capture("Redesign lower counting action with noninteractive progress display")

        let reset = app.buttons["tasbihReset"]
        reset.tap()
        let confirm = app.buttons[Language.arabic.reset].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 4))
        let cancel = app.buttons[Language.arabic.cancel].firstMatch
        if cancel.exists && cancel.isHittable {
            cancel.tap()
        } else {
            // iPad confirmation dialogs can use a popover with outside dismissal
            // instead of a visible Cancel row. The first outside tap dismisses it.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)).tap()
        }
        XCTAssertTrue(waitUntil { !confirm.exists || !confirm.isHittable })
        XCTAssertTrue(waitForCount(3, counter: counter), "Cancelling a reset must preserve the count.")
        counter.tap()
        XCTAssertTrue(waitForCount(4, counter: counter))

        XCUIDevice.shared.press(.home)
        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        selectTab(Language.arabic.tasbih, in: app)
        XCTAssertTrue(waitForCount(4, counter: app.buttons["tasbihIncrement"]))
        assertCountActionGeometry(in: app)
        app.buttons["tasbihReset"].tap()
        XCTAssertTrue(app.buttons[Language.arabic.reset].firstMatch.waitForExistence(timeout: 4))
        app.buttons[Language.arabic.reset].firstMatch.tap()
        XCTAssertTrue(waitForCount(0, counter: app.buttons["tasbihIncrement"]))
        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()
        selectTab(Language.arabic.tasbih, in: app)
        XCTAssertTrue(waitForCount(0, counter: app.buttons["tasbihIncrement"]),
                      "An explicitly confirmed reset must remain saved after relaunch.")
    }

    @MainActor
    func testRedesignedNavigationAndCountPersistAcrossArabicEnglishAndFrench() {
        let app = launchFresh()
        defer { app.terminate() }
        var current = Language.arabic
        var expectedCount = 0
        for language in [Language.arabic, .english, .french] {
            if current != language {
                selectLanguage(language, from: current, in: app)
                current = language
            }
            selectTab(language.library, in: app)
            assertHomeCardLayout(in: app, arabic: language == .arabic)
            openMorningCollection(in: app, language: language)
            capture("Redesign \(language.code) category cards")
            openFirstMorningCard(in: app)
            assertReaderTextBounds("zekr-3013", in: app)
            goBack(to: "categoryCollection_category-137", in: app)
            goBack(to: "libraryScrollView", in: app)
            selectTab(language.tasbih, in: app)
            assertCountActionGeometry(in: app)
            let countButton = app.buttons["tasbihIncrement"]
            XCTAssertTrue(waitForCount(expectedCount, counter: countButton))
            countButton.tap()
            expectedCount += 1
            XCTAssertTrue(waitForCount(expectedCount, counter: countButton))
            capture("Redesign \(language.code) lower tasbih action")
        }
    }

    @MainActor
    func testLargestAccessibilityTextKeepsCategoryAndCountActionsReachable() {
        let app = launchFresh(largestText: true)
        defer { app.terminate() }
        for language in [Language.arabic, .french] {
            if language == .french { selectLanguage(.french, from: .arabic, in: app) }
            selectTab(language.library, in: app)
            openMorningCollection(in: app, language: language)
            let collection = element("categoryCollection_category-137", in: app)
            let card = collection.buttons["entryCard_category-137_zekr-3013"].firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            reveal(card, in: collection, app: app, upward: true)
            let viewport = collection.frame.intersection(app.windows.firstMatch.frame)
            XCTAssertGreaterThan(card.frame.width, 100)
            XCTAssertGreaterThanOrEqual(card.frame.minX, viewport.minX - 1)
            XCTAssertLessThanOrEqual(card.frame.maxX, viewport.maxX + 1)
            capture("Redesign \(language.code) category with largest requested accessibility text")
            tapVisible(card, in: app)
            XCTAssertTrue(app.scrollViews["readerScrollView"].waitForExistence(timeout: 5))
            goBack(to: "categoryCollection_category-137", in: app)
            goBack(to: "libraryScrollView", in: app)
            selectTab(language.tasbih, in: app)
            assertCountActionGeometry(in: app)
            let counter = app.buttons["tasbihIncrement"]
            let before = firstNumber(counter.value)
            XCTAssertNotNil(before)
            counter.tap()
            XCTAssertTrue(waitForCount((before ?? 0) + 1, counter: counter))
            capture("Redesign \(language.code) lower action with largest requested accessibility text")
        }
    }

    private enum Language: String {
        case arabic, english, french
        var code: String { switch self { case .arabic: "ar"; case .english: "en"; case .french: "fr" } }
        var library: String { switch self { case .arabic: "الأذكار"; case .english: "Adhkar"; case .french: "Invocations" } }
        var tasbih: String { switch self { case .arabic: "السبحة"; case .english: "Tasbih"; case .french: "Chapelet" } }
        var settings: String { switch self { case .arabic: "الإعدادات"; case .english: "Settings"; case .french: "Réglages" } }
        var nativeName: String { switch self { case .arabic: "العربية"; case .english: "English"; case .french: "Français" } }
        var viewAll: String { switch self { case .arabic: "عرض الكل"; case .english: "View All"; case .french: "Tout voir" } }
        var reset: String { switch self { case .arabic: "تصفير العداد"; case .english: "Reset counter"; case .french: "Remettre le compteur à zéro" } }
        var cancel: String { switch self { case .arabic: "إلغاء"; case .english: "Cancel"; case .french: "Annuler" } }
    }

    @MainActor
    private func launchFresh(largestText: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launchArguments += ["-UIPreferredContentSizeCategoryName",
                                largestText ? "UICTContentSizeCategoryAccessibilityXXXL" : "UICTContentSizeCategoryL"]
        app.launch()
        return app
    }

    @MainActor
    private func assertHomeCardLayout(in app: XCUIApplication, arabic: Bool, allowReveal: Bool = true) {
        let library = app.scrollViews["libraryScrollView"]
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        let first = library.buttons["entryCard_category-137_zekr-3013"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        if allowReveal { reveal(first, in: library, app: app, upward: true) }
        let visibleHome = library.frame.intersection(app.windows.firstMatch.frame)
        XCTAssertGreaterThan(first.frame.intersection(visibleHome).height, 44,
                             "The first card must remain visibly present without a corrective gesture.")
        let second = library.buttons["entryCard_category-137_zekr-84"].firstMatch
        XCTAssertTrue(first.exists && second.exists)
        let grid = element("categoryGrid_category-137", in: app)
        let carousel = app.scrollViews["categoryCarousel_category-137"]
        if library.frame.width >= 700 {
            XCTAssertTrue(grid.exists, "A regular-width library should use cards in a grid.")
            XCTAssertFalse(carousel.exists, "The regular layout should not stretch the compact carousel.")
            XCTAssertEqual(first.frame.minY, second.frame.minY, accuracy: 2)
            XCTAssertGreaterThan(abs(first.frame.midX - second.frame.midX), 100)
        } else {
            XCTAssertTrue(carousel.exists)
            let viewport = carousel.frame.intersection(library.frame).intersection(app.windows.firstMatch.frame)
            XCTAssertGreaterThanOrEqual(first.frame.minX, viewport.minX - 1)
            XCTAssertLessThanOrEqual(first.frame.maxX, viewport.maxX + 1)
            let nextVisibleWidth = second.frame.intersection(viewport).width
            XCTAssertGreaterThan(nextVisibleWidth, 4, "Part of the next card should visibly invite a swipe.")
            XCTAssertLessThan(nextVisibleWidth, second.frame.width - 4, "Compact cards should not appear as a squeezed grid.")
        }
        if arabic {
            XCTAssertGreaterThan(first.frame.midX, second.frame.midX, "Arabic cards should begin at the right edge.")
        } else {
            XCTAssertLessThan(first.frame.midX, second.frame.midX, "English/French cards should begin at the left edge.")
        }
        print("BAQYAT_REDESIGN_HOME width=\(library.frame.width) first=\(first.frame) second=\(second.frame) arabic=\(arabic)")
    }

    @MainActor
    private func requestPosture(_ posture: String, cycle: Int, outerWidth: CGFloat, app: XCUIApplication) {
        print("BAQYAT_FOLD_REQUEST \(posture) \(cycle)")
        let actualSizeChanged = NSPredicate { _, _ in
            let width = app.windows.firstMatch.frame.width
            return posture == "Open" ? width > outerWidth + 100 : abs(width - outerWidth) < 1
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: actualSizeChanged, object: nil)],
                                     timeout: 40), .completed,
                       "The actual window must adopt its \(posture) display before checking layout.")
        let settled = expectation(description: "Allow actual posture animation to finish without gestures")
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { settled.fulfill() }
        wait(for: [settled], timeout: 4)
        print("BAQYAT_REDESIGN_FOLD posture=\(posture) cycle=\(cycle) window=\(app.windows.firstMatch.frame)")
    }

    @MainActor
    private func isHorizontallyInside(_ control: XCUIElement, container: XCUIElement, app: XCUIApplication) -> Bool {
        guard control.exists else { return false }
        let viewport = container.frame.intersection(app.windows.firstMatch.frame)
        return control.frame.width > 100 && control.frame.minX >= viewport.minX - 1
            && control.frame.maxX <= viewport.maxX + 1 && control.frame.intersects(viewport)
    }

    @MainActor
    private func openMorningCollection(in app: XCUIApplication, language: Language) {
        let home = app.scrollViews["libraryScrollView"]
        let viewAll = home.buttons["category_category-137"].firstMatch
        XCTAssertTrue(viewAll.waitForExistence(timeout: 5))
        reveal(viewAll, in: home, app: app, upward: false)
        XCTAssertTrue(viewAll.label.contains(language.viewAll), "View All must use the current navigation language.")
        tapVisible(viewAll, in: app)
        XCTAssertTrue(element("categoryCollection_category-137", in: app).waitForExistence(timeout: 5))
    }

    @MainActor
    private func openFirstMorningCard(in app: XCUIApplication) {
        let collection = element("categoryCollection_category-137", in: app)
        let first = collection.buttons["entryCard_category-137_zekr-3013"].firstMatch
        reveal(first, in: collection, app: app, upward: false)
        tapVisible(first, in: app)
        XCTAssertTrue(app.scrollViews["readerScrollView"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func assertReaderTextBounds(_ id: String, in app: XCUIApplication) {
        let reader = app.scrollViews["readerScrollView"]
        let text = element("dhikrText_\(id)", in: app)
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        let viewport = reader.frame.intersection(app.windows.firstMatch.frame)
        XCTAssertGreaterThan(text.frame.width, 100)
        XCTAssertGreaterThanOrEqual(text.frame.minX, viewport.minX - 1)
        XCTAssertLessThanOrEqual(text.frame.maxX, viewport.maxX + 1)
        XCTAssertTrue(text.frame.intersects(viewport))
    }

    @MainActor
    private func assertCountActionGeometry(in app: XCUIApplication) {
        let counter = app.buttons["tasbihIncrement"]
        let reset = app.buttons["tasbihReset"]
        XCTAssertTrue(counter.waitForExistence(timeout: 5))
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        let window = app.windows.firstMatch.frame
        XCTAssertTrue(counter.isHittable, "Counting should not require scrolling to find its action.")
        XCTAssertGreaterThanOrEqual(counter.frame.height, 72)
        XCTAssertGreaterThanOrEqual(counter.frame.midY, window.minY + window.height * 0.6,
                                    "The count action belongs in the lower thumb-reach area.")
        XCTAssertGreaterThanOrEqual(counter.frame.minX, window.minX - 1)
        XCTAssertLessThanOrEqual(counter.frame.maxX, window.maxX + 1)
        XCTAssertLessThanOrEqual(counter.frame.maxY, window.maxY + 1)
        XCTAssertFalse(counter.frame.insetBy(dx: -16, dy: -16).intersects(reset.frame),
                       "Reset must be spatially separate from the repeated counting target.")
        print("BAQYAT_REDESIGN_TASBIH window=\(window) count=\(counter.frame) reset=\(reset.frame)")
    }

    @MainActor
    private func selectLanguage(_ language: Language, from current: Language, in app: XCUIApplication) {
        selectTab(current.settings, in: app)
        let picker = element("languagePicker", in: app)
        reveal(picker, in: app.scrollViews.firstMatch.exists ? app.scrollViews.firstMatch : app,
               app: app, upward: false)
        picker.tap()
        let option = element("language_\(language.code)", in: app)
        if option.waitForExistence(timeout: 3) {
            tapVisible(option, in: app)
        } else {
            let row = app.buttons[language.nativeName].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 3))
            row.tap()
        }
        XCTAssertTrue(app.buttons[language.library].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    private func selectTab(_ title: String, in app: XCUIApplication) {
        let button = app.buttons[title].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
    }

    @MainActor
    private func goBack(to identifier: String, in app: XCUIApplication) {
        let nativeBack = app.buttons["BackButton"].firstMatch
        let back = nativeBack.exists && nativeBack.isHittable
            ? nativeBack : app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.exists && back.isHittable, "A native back control must remain available.")
        back.tap()
        XCTAssertTrue(waitUntil {
            let destination = self.element(identifier, in: app)
            return destination.exists && destination.isHittable
        })
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func reveal(_ control: XCUIElement, in container: XCUIElement, app: XCUIApplication, upward: Bool) {
        for _ in 0..<12 {
            let visible = container.frame.intersection(app.windows.firstMatch.frame)
            if control.exists && control.isHittable && control.frame.intersection(visible).height >= 24 { return }
            if upward { container.swipeUp() } else { container.swipeDown() }
        }
        XCTAssertTrue(control.exists && control.isHittable, "Control must remain reachable: \(control.identifier)")
    }

    @MainActor
    private func tapVisible(_ control: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(control.exists && control.isHittable)
        let visible = control.frame.intersection(app.windows.firstMatch.frame)
        XCTAssertGreaterThan(visible.width, 1)
        XCTAssertGreaterThan(visible.height, 1)
        control.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: visible.midX - control.frame.minX,
                                 dy: visible.midY - control.frame.minY)).tap()
    }

    @MainActor
    private func waitForCount(_ expected: Int, counter: XCUIElement) -> Bool {
        waitUntil { counter.exists && self.firstNumber(counter.value) == expected }
    }

    @MainActor
    private func waitUntil(_ condition: @escaping () -> Bool) -> Bool {
        XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)],
                      timeout: 5) == .completed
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

    @MainActor
    private func capture(_ title: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = title
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
