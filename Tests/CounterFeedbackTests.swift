import XCTest
@testable import Baqyat

@MainActor
final class CounterFeedbackTests: XCTestCase {
    func testPrescribedDhikrSignalsCompletionOnceAndRejectsFurtherTaps() {
        let store = AppStore(catalog: .empty)
        let entry = fixture(target: 3)
        XCTAssertEqual(store.increment(entry), .increment)
        XCTAssertEqual(store.increment(entry), .increment)
        XCTAssertEqual(store.increment(entry), .completion)
        for _ in 0..<3 { XCTAssertNil(store.increment(entry)) }
        XCTAssertEqual(store.count(for: entry), 3)
        XCTAssertEqual(store.totalCount, 3)
    }

    func testCompletionIsIndependentPerCategoryAndCanRepeatAfterExplicitReset() {
        let store = AppStore(catalog: .empty)
        let entry = fixture(target: 1)
        XCTAssertEqual(store.increment(entry, categoryID: "first"), .completion)
        XCTAssertNil(store.increment(entry, categoryID: "first"))
        XCTAssertEqual(store.increment(entry, categoryID: "second"), .completion)
        store.reset(entry, categoryID: "first")
        XCTAssertEqual(store.increment(entry, categoryID: "first"), .completion)
        XCTAssertEqual(store.count(for: entry, categoryID: "second"), 1)
        XCTAssertEqual(store.totalCount, 3)
    }

    func testUnspecifiedDhikrTargetUsesOnlyIncrementFeedback() {
        let store = AppStore(catalog: .empty)
        let entry = fixture(target: nil)
        for _ in 0..<100 { XCTAssertEqual(store.increment(entry), .increment) }
        XCTAssertEqual(store.count(for: entry), 100)
    }

    func testTasbihSignalsOnlyExactCycleMultiplesAndDoesNotResetCount() {
        let store = AppStore(catalog: .empty)
        store.tasbihGoal = 33
        var completions: [Int] = []
        for count in 1...67 {
            let event = store.incrementTasbih()
            if event == .completion { completions.append(count) }
            else { XCTAssertEqual(event, .increment) }
        }
        XCTAssertEqual(completions, [33, 66])
        XCTAssertEqual(store.state.tasbihCount, 67)
        store.tasbihGoal = 100
        for _ in 68...99 { XCTAssertEqual(store.incrementTasbih(), .increment) }
        XCTAssertEqual(store.incrementTasbih(), .completion)
        XCTAssertEqual(store.state.tasbihCount, 100)
        store.resetTasbih()
        XCTAssertEqual(store.incrementTasbih(), .increment)
        XCTAssertEqual(store.totalCount, 101)
    }

    func testUnlimitedTasbihPassesEveryFiniteGoalWithoutCompletionOrReset() {
        let store = AppStore(catalog: .empty)
        store.tasbihGoal = UserState.unlimitedTasbihGoal

        for count in 1...1001 {
            XCTAssertEqual(store.incrementTasbih(), .increment)
            XCTAssertEqual(store.state.tasbihCount, count)
            XCTAssertFalse(store.tasbihCycleIsComplete)
            XCTAssertNil(store.tasbihCycleProgress, "Unlimited counting has no finite progress ring.")
        }
        XCTAssertEqual(store.totalCount, 1001)
    }

    func testSwitchingBetweenUnlimitedAndFiniteGoalsOnlySignalsNewFiniteCrossing() {
        let store = AppStore(catalog: .empty)
        for _ in 0..<32 { store.incrementTasbih() }
        var emitted: [CounterFeedback] = []
        let haptics = CountingHaptics { emitted.append($0) }

        store.tasbihGoal = UserState.unlimitedTasbihGoal
        XCTAssertEqual(store.state.tasbihCount, 32)
        haptics.play(store.incrementTasbih(), enabled: true)
        XCTAssertEqual(store.state.tasbihCount, 33)
        XCTAssertEqual(emitted, [.increment], "Crossing 33 in unlimited mode is an ordinary increment.")

        store.tasbihGoal = 33
        XCTAssertEqual(store.state.tasbihCount, 33)
        XCTAssertEqual(emitted, [.increment], "Selecting a finite goal must not replay completion haptics.")
        haptics.play(store.incrementTasbih(), enabled: true)
        XCTAssertEqual(emitted, [.increment, .increment])
        XCTAssertEqual(store.state.tasbihCount, 34)

        store.tasbihGoal = UserState.unlimitedTasbihGoal
        for _ in 35...65 { store.incrementTasbih() }
        store.tasbihGoal = 33
        XCTAssertEqual(store.state.tasbihCount, 65)
        haptics.play(store.incrementTasbih(), enabled: true)
        XCTAssertTrue(store.tasbihCycleIsComplete)
        XCTAssertEqual(store.tasbihCycleProgress, 1)
        haptics.play(store.incrementTasbih(), enabled: true)
        XCTAssertEqual(emitted, [.increment, .increment, .completion, .increment])
        XCTAssertFalse(store.tasbihCycleIsComplete)
        XCTAssertEqual(store.state.tasbihCount, 67)
        XCTAssertEqual(store.totalCount, 67)
    }

    func testDispatcherEmitsOnePatternPerAcceptedActionAndHonorsDisabledSetting() {
        var emitted: [CounterFeedback] = []
        let haptics = CountingHaptics { emitted.append($0) }
        haptics.play(.increment, enabled: true)
        haptics.play(.completion, enabled: true)
        haptics.play(nil, enabled: true)
        haptics.play(.increment, enabled: false)
        haptics.play(.completion, enabled: false)
        XCTAssertEqual(emitted, [.increment, .completion],
                       "Completion must replace the light pulse, not add a second pulse.")
    }

    func testHapticPreferencePersistsImmediatelyWithoutChangingProgress() throws {
        try withStateFile { url in
            let store = AppStore(catalog: .empty, persistenceURL: url)
            XCTAssertTrue(store.hapticsEnabled)
            store.tasbihGoal = 100
            store.incrementTasbih()
            for enabled in [false, true, false] {
                store.hapticsEnabled = enabled
                let disk = try JSONDecoder().decode(UserState.self, from: Data(contentsOf: url))
                XCTAssertEqual(disk.hapticsEnabled, enabled)
                XCTAssertEqual(disk.tasbihCount, 1)
                XCTAssertEqual(disk.tasbihGoal, 100)
                let restored = AppStore(catalog: .empty, persistenceURL: url)
                XCTAssertEqual(restored.hapticsEnabled, enabled)
                XCTAssertEqual(restored.state.tasbihCount, 1)
            }
        }
    }

    func testRestoredCompletedCountersDoNotReplayCompletionFeedback() {
        withStateFile { url in
            let entry = fixture(target: 1)
            let store = AppStore(catalog: .empty, persistenceURL: url)
            XCTAssertEqual(store.increment(entry), .completion)
            for _ in 0..<33 { store.incrementTasbih() }
            var emitted: [CounterFeedback] = []
            let haptics = CountingHaptics { emitted.append($0) }

            let restored = AppStore(catalog: .empty, persistenceURL: url)
            restored.language = .fr
            restored.hapticsEnabled = true
            XCTAssertTrue(emitted.isEmpty, "Restoration and settings changes must not invoke haptics.")
            haptics.play(restored.increment(entry), enabled: restored.hapticsEnabled)
            XCTAssertTrue(emitted.isEmpty, "A restored completed dhikr must reject repeated completion feedback.")
            haptics.play(restored.incrementTasbih(), enabled: restored.hapticsEnabled)
            XCTAssertEqual(emitted, [.increment], "The next tasbih press after a completed cycle starts the next cycle.")
            XCTAssertEqual(restored.state.tasbihCount, 34)
        }
    }

    // Synthetic nonreligious text; no devotional content is invented for tests.
    private func fixture(target: Int?) -> DhikrEntry {
        DhikrEntry(id: "feedback.fixture", categoryIDs: ["first", "second"],
                   title: "اختبار العداد", text: "نص اختباري", targetCount: target)
    }

    private func withStateFile(_ body: (URL) throws -> Void) rethrows {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BaqyatHapticsTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(directory.appendingPathComponent("progress.json"))
    }
}

extension CounterFeedbackTests {
    func testReaderAdvancesOnlyOnAcceptedIncompleteToCompleteCounterAction() {
        let first = readerFixture(id: "reader.first", target: 3)
        let next = readerFixture(id: "reader.next", target: 1)
        let visible = [first, next]
        let store = AppStore(catalog: .empty)

        for _ in 0..<2 {
            let feedback = store.increment(first, categoryID: "reader.category")
            XCTAssertEqual(feedback, .increment)
            XCTAssertNil(ReaderAdvance.target(after: first.id, feedback: feedback, visibleEntries: visible))
        }
        let completion = store.increment(first, categoryID: "reader.category")
        XCTAssertEqual(completion, .completion)
        XCTAssertEqual(ReaderAdvance.target(after: first.id, feedback: completion, visibleEntries: visible), next.id)

        let repeatedTap = store.increment(first, categoryID: "reader.category")
        XCTAssertNil(repeatedTap)
        XCTAssertNil(ReaderAdvance.target(after: first.id, feedback: repeatedTap, visibleEntries: visible),
                     "An already completed counter must never issue another advance.")
    }

    func testReaderAdvanceUsesFilteredVisibleOrderWithoutWrappingOrUnboundedCompletion() {
        let first = readerFixture(id: "reader.first", target: 1)
        let omitted = readerFixture(id: "reader.omitted", target: 1)
        let next = readerFixture(id: "reader.next", target: 1)
        let free = readerFixture(id: "reader.free", target: nil)
        let visible = [first, next, free]
        XCTAssertEqual(ReaderAdvance.target(after: first.id, feedback: .completion, visibleEntries: visible), next.id,
                       "Use the displayed sequence, not source positions that may contain removed duplicates.")
        XCTAssertNil(ReaderAdvance.target(after: omitted.id, feedback: .completion, visibleEntries: visible))
        XCTAssertNil(ReaderAdvance.target(after: next.id, feedback: .completion, visibleEntries: [first, next]),
                     "Completing the last visible entry must not wrap to the beginning.")
        XCTAssertNil(ReaderAdvance.target(after: first.id, feedback: .completion, visibleEntries: []))

        let store = AppStore(catalog: .empty)
        for _ in 0..<5 {
            let feedback = store.increment(free)
            XCTAssertNil(ReaderAdvance.target(after: free.id, feedback: feedback, visibleEntries: [free, next]))
        }
        XCTAssertNil(ReaderAdvance.target(after: free.id, feedback: .completion, visibleEntries: [free, next]),
                     "An entry without a prescribed target cannot be completed for automatic advancement.")
    }

    func testRestoredCompletionAndDailyResetPreserveReadingAnchorUntilAnotherExplicitCompletion() {
        withStateFile { url in
            var date = Date(timeIntervalSince1970: 1_730_000_000)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
            let first = readerFixture(id: "reader.first", target: 1)
            let next = readerFixture(id: "reader.next", target: 1)
            let visible = [first, next]
            let store = AppStore(catalog: .empty, persistenceURL: url, now: { date }, calendar: { calendar })
            store.setReadingAnchor(first.id, for: "reader.category")
            XCTAssertEqual(store.increment(first, categoryID: "reader.category"), .completion)

            let restored = AppStore(catalog: .empty, persistenceURL: url, now: { date }, calendar: { calendar })
            XCTAssertEqual(restored.count(for: first, categoryID: "reader.category"), 1)
            XCTAssertEqual(restored.readingAnchor(for: "reader.category"), first.id)
            XCTAssertNil(ReaderAdvance.target(after: first.id, feedback: nil, visibleEntries: visible))
            XCTAssertNil(ReaderAdvance.target(after: first.id,
                                               feedback: restored.increment(first, categoryID: "reader.category"),
                                               visibleEntries: visible))

            date = date.addingTimeInterval(86_400)
            XCTAssertTrue(restored.refreshAdhkarDayIfNeeded())
            XCTAssertEqual(restored.count(for: first, categoryID: "reader.category"), 0)
            XCTAssertEqual(restored.readingAnchor(for: "reader.category"), first.id)
            XCTAssertNil(ReaderAdvance.target(after: first.id, feedback: nil, visibleEntries: visible))
            let newCompletion = restored.increment(first, categoryID: "reader.category")
            XCTAssertEqual(ReaderAdvance.target(after: first.id, feedback: newCompletion, visibleEntries: visible), next.id)
        }
    }

    private func readerFixture(id: String, target: Int?) -> DhikrEntry {
        DhikrEntry(id: id, categoryIDs: ["reader.category"], title: "اختبار الانتقال",
                   text: "نص اختباري", targetCount: target)
    }
}
