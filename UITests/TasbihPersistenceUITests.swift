import XCTest

final class TasbihPersistenceUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Exercises simulator backgrounding and explicit process termination.
    /// It does not claim to simulate physical-device memory-pressure eviction.
    @MainActor
    func testTasbihSurvivesBackgroundRotationLanguageAndRelaunchUntilExplicitReset() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }

        selectTab("السبحة", in: app)
        let goal = element("tasbihGoal", in: app)
        reveal(goal, in: app, direction: .up)
        goal.tap()
        let hundred = app.buttons.matching(NSPredicate(format: "label IN %@", ["100", "١٠٠", "۱۰۰"])).firstMatch
        XCTAssertTrue(hundred.waitForExistence(timeout: 3), "The standalone counter must offer the 100-count cycle.")
        hundred.tap()
        assertGoal100(in: app)

        let counter = app.buttons["tasbihIncrement"]
        reveal(counter, in: app, direction: .down)
        XCTAssertTrue(waitForCount(0, element: counter))
        for _ in 0..<7 { counter.tap() }
        XCTAssertTrue(waitForCount(7, element: counter))

        backgroundToHome(app)
        app.activate()
        selectTab("السبحة", in: app)
        XCTAssertTrue(waitForCount(7, element: app.buttons["tasbihIncrement"]))
        assertGoal100(in: app)

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(waitForCount(7, element: app.buttons["tasbihIncrement"]))
        switchToEnglish(in: app)
        selectTab("Tasbih", in: app)
        XCTAssertTrue(waitForCount(7, element: app.buttons["tasbihIncrement"]))
        assertGoal100(in: app)
        attachScreenshot("Tasbih 7 of cycle 100 after background, rotation and English switch", app: app)

        relaunchWithoutReset(app)
        selectTab("Tasbih", in: app)
        XCTAssertTrue(waitForCount(7, element: app.buttons["tasbihIncrement"]),
                      "Process termination must not reset the standalone tasbih count.")
        assertGoal100(in: app)
        attachScreenshot("Tasbih count and cycle restored after simulator process termination", app: app)

        let reset = app.buttons["tasbihReset"]
        reveal(reset, in: app, direction: .up)
        reset.tap()
        let confirmReset = app.buttons["Reset counter"].firstMatch
        XCTAssertTrue(confirmReset.waitForExistence(timeout: 3))
        confirmReset.tap()
        XCTAssertTrue(waitForCount(0, element: app.buttons["tasbihIncrement"]))
        assertGoal100(in: app)

        relaunchWithoutReset(app)
        selectTab("Tasbih", in: app)
        XCTAssertTrue(waitForCount(0, element: app.buttons["tasbihIncrement"]),
                      "Only an explicitly confirmed reset should persist a zero count.")
        assertGoal100(in: app)
        attachScreenshot("Confirmed reset persists while cycle length remains 100", app: app)
    }

    @MainActor
    func testUnlimitedTasbihKeepsCountAcrossModeChangesBackgroundAndRelaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-reset-state"]
        app.launch()
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = .portrait
        }

        selectTab("السبحة", in: app)
        selectUnlimited(in: app)
        assertUnlimited(in: app)

        let counter = app.buttons["tasbihIncrement"]
        reveal(counter, in: app, direction: .down)
        XCTAssertTrue(waitForCount(0, element: counter))
        for _ in 0..<7 { counter.tap() }
        XCTAssertTrue(waitForCount(7, element: counter))
        XCTAssertFalse(element("tasbihMilestone", in: app).exists)

        let goal = element("tasbihGoal", in: app)
        reveal(goal, in: app, direction: .up)
        goal.tap()
        let hundred = app.buttons.matching(NSPredicate(format: "label IN %@", ["100", "١٠٠", "۱۰۰"])).firstMatch
        XCTAssertTrue(hundred.waitForExistence(timeout: 3))
        hundred.tap()
        assertGoal100(in: app)
        XCTAssertTrue(waitForCount(7, element: counter), "Selecting a finite cycle must keep the existing unlimited count.")

        selectUnlimited(in: app)
        assertUnlimited(in: app)
        reveal(counter, in: app, direction: .down)
        XCTAssertTrue(waitForCount(7, element: counter))
        counter.tap()
        XCTAssertTrue(waitForCount(8, element: counter))
        XCTAssertFalse(element("tasbihMilestone", in: app).exists)

        backgroundToHome(app)
        app.activate()
        selectTab("السبحة", in: app)
        XCTAssertTrue(waitForCount(8, element: app.buttons["tasbihIncrement"]))
        assertUnlimited(in: app)

        relaunchWithoutReset(app)
        selectTab("السبحة", in: app)
        XCTAssertTrue(waitForCount(8, element: app.buttons["tasbihIncrement"]),
                      "Process termination must preserve the exact unlimited count.")
        assertUnlimited(in: app)
        XCTAssertFalse(element("tasbihMilestone", in: app).exists,
                       "Unlimited mode must not display a cycle-completion milestone.")
        attachScreenshot("Unlimited tasbih count 8 restored after background and process termination", app: app)
    }

    private enum ScrollDirection { case up, down }

    @MainActor
    private func selectUnlimited(in app: XCUIApplication) {
        let goal = element("tasbihGoal", in: app)
        reveal(goal, in: app, direction: .up)
        goal.tap()
        let identifiedOption = element("tasbihGoalUnlimited", in: app)
        let option = identifiedOption.waitForExistence(timeout: 3)
            ? identifiedOption
            : app.buttons.matching(NSPredicate(format: "label IN %@", ["لا محدود", "Unlimited", "Sans limite"])).firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 3), "The cycle menu must offer unlimited counting.")
        option.tap()
    }

    @MainActor
    private func assertUnlimited(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let indicator = element("tasbihUnlimited", in: app)
        XCTAssertTrue(indicator.waitForExistence(timeout: 3),
                      "Unlimited mode must remain selected independently of the count.", file: file, line: line)
        XCTAssertFalse(element("tasbihMilestone", in: app).exists, file: file, line: line)
    }

    @MainActor
    private func switchToEnglish(in app: XCUIApplication) {
        selectTab("الإعدادات", in: app)
        let picker = element("languagePicker", in: app)
        reveal(picker, in: app, direction: .down)
        picker.tap()
        let identifiedOption = element("language_en", in: app)
        let english = identifiedOption.waitForExistence(timeout: 3)
            ? identifiedOption : app.buttons["English"].firstMatch
        XCTAssertTrue(english.waitForExistence(timeout: 3))
        english.tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 3))
    }

    @MainActor
    private func backgroundToHome(_ app: XCUIApplication) {
        XCUIDevice.shared.press(.home)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let icon = home.descendants(matching: .any)
            .matching(NSPredicate(format: "label IN %@", ["الباقيات الصالحات", "AlBaqyat AlSalehat"])).firstMatch
        // Verify SpringBoard is foreground and its Home icon exists. Duo's
        // inactive display can make Home icons report isHittable == false.
        // No interaction with that icon is required by this test.
        XCTAssertTrue(home.wait(for: .runningForeground, timeout: 5),
                      "SpringBoard must be foreground before reactivation or termination.")
        XCTAssertTrue(icon.waitForExistence(timeout: 5),
                      "The AlBaqyat AlSalehat icon must be present on the Home screen.")
        XCTContext.runActivity(named: "Home reached: SpringBoard \(home.state.rawValue), Baqyat \(app.state.rawValue)") { _ in }
    }

    @MainActor
    private func relaunchWithoutReset(_ app: XCUIApplication) {
        backgroundToHome(app)
        app.terminate()
        app.launchArguments = ["-ui-testing"]
        app.launch()
    }

    @MainActor
    private func selectTab(_ title: String, in app: XCUIApplication) {
        let button = app.buttons[title].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
    }

    @MainActor
    private func assertGoal100(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let goal = element("tasbihGoal", in: app)
        XCTAssertTrue(goal.waitForExistence(timeout: 3), file: file, line: line)
        let value = firstNumber(goal.value) ?? firstNumber(goal.label)
        XCTAssertEqual(value, 100, "Cycle length must persist independently of the counter.", file: file, line: line)
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func reveal(_ control: XCUIElement, in app: XCUIApplication, direction: ScrollDirection) {
        for _ in 0..<8 {
            if control.exists && control.isHittable { return }
            let scroll = app.scrollViews.firstMatch
            let container = scroll.exists ? scroll : app
            switch direction {
            case .up: container.swipeUp(velocity: .slow)
            case .down: container.swipeDown(velocity: .slow)
            }
        }
        XCTAssertTrue(control.exists && control.isHittable, "Control must be reachable: \(control.identifier)")
    }

    @MainActor
    private func waitForCount(_ expected: Int, element: XCUIElement) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            element.exists && self.firstNumber(element.value) == expected
        }, object: nil)
        return XCTWaiter.wait(for: [expectation], timeout: 3) == .completed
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
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
