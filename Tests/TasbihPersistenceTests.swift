import XCTest
@testable import Baqyat

@MainActor
final class TasbihPersistenceTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_730_000_000)

    func testEveryIncrementAndTargetAreSavedWithoutALifecycleCallback() throws {
        try withTemporaryStateFile { url in
            let store = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            store.tasbihGoal = 100
            XCTAssertEqual(try savedState(at: url).tasbihGoal, 100)

            // Keep this live store alive and read the file immediately after each
            // completed action. No deinit, background or explicit flush is invoked.
            for expectedCount in 1...7 {
                store.incrementTasbih()
                XCTAssertNil(store.storageError)
                let disk = try savedState(at: url)
                XCTAssertEqual(disk.tasbihCount, expectedCount)
                XCTAssertEqual(disk.tasbihGoal, 100)
                XCTAssertEqual(disk.dailyTotals.values.reduce(0, +), expectedCount)
            }

            let restored = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            XCTAssertEqual(restored.state.tasbihCount, 7)
            XCTAssertEqual(restored.tasbihGoal, 100)
            XCTAssertEqual(restored.totalCount, 7)
            XCTAssertNil(restored.storageError)
        }
    }

    func testCompletedCycleTargetChangeAndLaterSessionDoNotResetCount() throws {
        try withTemporaryStateFile { url in
            let store = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            store.tasbihGoal = 33
            for _ in 0..<34 { store.incrementTasbih() }
            XCTAssertEqual(try savedState(at: url).tasbihCount, 34,
                           "Completing a cycle must never automatically reset the standalone counter.")

            store.tasbihGoal = 1000
            let disk = try savedState(at: url)
            XCTAssertEqual(disk.tasbihCount, 34)
            XCTAssertEqual(disk.tasbihGoal, 1000)

            let laterSession = AppStore(catalog: .empty, persistenceURL: url,
                                        now: { self.fixedDate.addingTimeInterval(172_800) })
            XCTAssertEqual(laterSession.state.tasbihCount, 34)
            XCTAssertEqual(laterSession.tasbihGoal, 1000)
            XCTAssertEqual(laterSession.totalCount, 34)
            XCTAssertEqual(laterSession.todayCount, 0,
                           "A new day changes daily statistics, not the saved counting session.")
        }
    }

    func testExplicitResetPersistsZeroAndPreservesTargetAndLifetimeTotal() throws {
        try withTemporaryStateFile { url in
            let store = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            store.tasbihGoal = 100
            for _ in 0..<7 { store.incrementTasbih() }
            store.resetTasbih()

            let disk = try savedState(at: url)
            XCTAssertEqual(disk.tasbihCount, 0)
            XCTAssertEqual(disk.tasbihGoal, 100)
            XCTAssertEqual(disk.dailyTotals.values.reduce(0, +), 7)
            XCTAssertNil(store.storageError)

            let restored = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            XCTAssertEqual(restored.state.tasbihCount, 0)
            XCTAssertEqual(restored.tasbihGoal, 100)
            XCTAssertEqual(restored.totalCount, 7)
            restored.incrementTasbih()
            XCTAssertEqual(try savedState(at: url).tasbihCount, 1)
            XCTAssertEqual(restored.totalCount, 8)
        }
    }

    func testLanguageChangesPreserveExactSavedTasbihSession() throws {
        try withTemporaryStateFile { url in
            var session = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            session.tasbihGoal = 100
            for _ in 0..<7 { session.incrementTasbih() }

            for language in [AppLanguage.en, .fr, .ar] {
                session.language = language
                let disk = try savedState(at: url)
                XCTAssertEqual(disk.language, language)
                XCTAssertEqual(disk.tasbihCount, 7)
                XCTAssertEqual(disk.tasbihGoal, 100)
                session = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
                XCTAssertEqual(session.language, language)
                XCTAssertEqual(session.state.tasbihCount, 7)
                XCTAssertEqual(session.tasbihGoal, 100)
                XCTAssertEqual(session.totalCount, 7)
            }
        }
    }

    func testUnlimitedSelectionAndEachCountPersistWithoutALifecycleCallback() throws {
        try withTemporaryStateFile { url in
            let store = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            store.tasbihGoal = UserState.unlimitedTasbihGoal
            XCTAssertEqual(try savedState(at: url).tasbihGoal, UserState.unlimitedTasbihGoal)

            for expectedCount in 1...7 {
                XCTAssertEqual(store.incrementTasbih(), .increment)
                let disk = try savedState(at: url)
                XCTAssertEqual(disk.tasbihCount, expectedCount)
                XCTAssertEqual(disk.tasbihGoal, UserState.unlimitedTasbihGoal)
                XCTAssertEqual(disk.dailyTotals.values.reduce(0, +), expectedCount)
                XCTAssertNil(store.storageError)
            }
            store.language = .fr

            let restored = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            XCTAssertEqual(restored.state.tasbihCount, 7)
            XCTAssertEqual(restored.tasbihGoal, UserState.unlimitedTasbihGoal)
            XCTAssertEqual(restored.language, .fr)
            XCTAssertNil(restored.tasbihCycleProgress)
            XCTAssertFalse(restored.tasbihCycleIsComplete)
            XCTAssertEqual(restored.incrementTasbih(), .increment)
            XCTAssertEqual(try savedState(at: url).tasbihCount, 8)
            XCTAssertEqual(restored.totalCount, 8)
        }
    }

    func testFiniteUnlimitedTransitionsAndResetPersistWithoutLosingLifetimeTotal() throws {
        try withTemporaryStateFile { url in
            var session = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            for _ in 0..<34 { session.incrementTasbih() }

            for goal in [UserState.unlimitedTasbihGoal, 100, UserState.unlimitedTasbihGoal,
                         1000, UserState.unlimitedTasbihGoal] {
                session.tasbihGoal = goal
                let disk = try savedState(at: url)
                XCTAssertEqual(disk.tasbihGoal, goal)
                XCTAssertEqual(disk.tasbihCount, 34)
                XCTAssertEqual(disk.dailyTotals.values.reduce(0, +), 34)
                session = AppStore(catalog: .empty, persistenceURL: url,
                                   now: { self.fixedDate.addingTimeInterval(172_800) })
                XCTAssertEqual(session.tasbihGoal, goal)
                XCTAssertEqual(session.state.tasbihCount, 34)
                XCTAssertEqual(session.todayCount, 0)
            }

            session.resetTasbih()
            let disk = try savedState(at: url)
            XCTAssertEqual(disk.tasbihCount, 0)
            XCTAssertEqual(disk.tasbihGoal, UserState.unlimitedTasbihGoal)
            XCTAssertEqual(disk.dailyTotals.values.reduce(0, +), 34)

            let restored = AppStore(catalog: .empty, persistenceURL: url, now: { self.fixedDate })
            XCTAssertEqual(restored.state.tasbihCount, 0)
            XCTAssertEqual(restored.tasbihGoal, UserState.unlimitedTasbihGoal)
            XCTAssertEqual(restored.incrementTasbih(), .increment)
            XCTAssertEqual(restored.state.tasbihCount, 1)
            XCTAssertEqual(restored.totalCount, 35)
        }
    }

    private func savedState(at url: URL) throws -> UserState {
        try JSONDecoder().decode(UserState.self, from: Data(contentsOf: url))
    }

    private func withTemporaryStateFile(_ body: (URL) throws -> Void) rethrows {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BaqyatTasbihPersistenceTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(directory.appendingPathComponent("Baqyat/progress.json"))
    }
}
