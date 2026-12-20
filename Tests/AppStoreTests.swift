import XCTest
@testable import Baqyat

@MainActor
final class AppStoreTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_730_000_000)

    func testUnreadableProgressIsPreservedInsteadOfOverwritten() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("BaqyatCorrupt-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let original = Data("unreadable original progress".utf8)
        try original.write(to: url)
        let store = AppStore(catalog: fixtureCatalog(), persistenceURL: url)
        XCTAssertNotNil(store.storageError)
        store.incrementTasbih()
        XCTAssertEqual(try Data(contentsOf: url), original)
        XCTAssertEqual(store.state.tasbihCount, 1, "Reading and counting remain available in memory.")
    }

    func testStatisticsUseTheRequestedDayAcrossMidnight() throws {
        let store = AppStore(catalog: fixtureCatalog(), now: { self.fixedDate })
        store.incrementTasbih()
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: fixedDate))
        XCTAssertEqual(store.count(on: tomorrow), 0)
        XCTAssertEqual(store.count(on: fixedDate), 1)
        XCTAssertEqual(store.lastSevenDays(ending: tomorrow).last?.count, 0)
    }

    func testSharedTextKeepsIndependentCountersInDifferentCategories() {
        let catalog = fixtureCatalog()
        let store = AppStore(catalog: catalog)
        let entry = catalog.entries[0]
        store.increment(entry, categoryID: "morning")
        store.increment(entry, categoryID: "morning")
        XCTAssertEqual(store.count(for: entry, categoryID: "morning"), 2)
        XCTAssertEqual(store.count(for: entry, categoryID: "evening"), 0)
        store.increment(entry, categoryID: "evening")
        store.reset(entry, categoryID: "morning")
        XCTAssertEqual(store.count(for: entry, categoryID: "evening"), 1)
        XCTAssertEqual(store.totalCount, 3)
    }

    func testPrescribedCountStopsAtTargetAndFreeCountContinues() {
        let catalog = fixtureCatalog()
        let store = AppStore(catalog: catalog, now: { self.fixedDate })
        let capped = catalog.entries[0]
        let free = catalog.entries[1]

        for _ in 0..<5 { store.increment(capped) }
        for _ in 0..<5 { store.increment(free) }

        XCTAssertEqual(store.count(for: capped), 3, "A prescribed count must not exceed its source target.")
        XCTAssertEqual(store.count(for: free), 5, "An unspecified target must remain a free counter.")
        XCTAssertEqual(store.totalCount, 8, "Taps on an already completed entry must not inflate lifetime progress.")
        XCTAssertEqual(store.todayCount, 8)
        XCTAssertEqual(store.activeDays, 1)
    }

    func testResetStartsNewSessionWithoutDeletingLifetimeProgress() {
        let catalog = fixtureCatalog()
        let store = AppStore(catalog: catalog, now: { self.fixedDate })
        let entry = catalog.entries[0]
        store.increment(entry)
        store.increment(entry)
        store.incrementTasbih()
        store.incrementTasbih()
        store.incrementTasbih()

        store.reset(entry)
        store.resetTasbih()

        XCTAssertEqual(store.count(for: entry), 0)
        XCTAssertEqual(store.state.tasbihCount, 0)
        XCTAssertEqual(store.totalCount, 5)
        store.increment(entry)
        XCTAssertEqual(store.count(for: entry), 1)
        XCTAssertEqual(store.totalCount, 6)
    }

    func testReadingSessionFavoritesAndPreferencesSurviveReload() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BaqyatTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("nested/progress.json")
        let catalog = fixtureCatalog()
        let store = AppStore(catalog: catalog, persistenceURL: url, now: { self.fixedDate })
        let entry = catalog.entries[0]
        store.selectedCategoryID = catalog.categories[0].id
        store.setReadingAnchor(entry.id, for: catalog.categories[0].id)
        store.increment(entry)
        store.increment(entry)
        store.toggleFavorite(entry)
        store.incrementTasbih()
        store.tasbihGoal = 100
        store.textSize = 36
        store.showDiacritics = false
        store.appearance = .dark
        store.hapticsEnabled = false

        XCTAssertNil(store.storageError)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let restored = AppStore(catalog: catalog, persistenceURL: url, now: { self.fixedDate })
        XCTAssertEqual(restored.state, store.state)
        XCTAssertEqual(restored.selectedCategoryID, catalog.categories[0].id)
        XCTAssertEqual(restored.readingAnchor(for: catalog.categories[0].id), entry.id)
        XCTAssertEqual(restored.count(for: entry), 2)
        XCTAssertTrue(restored.isFavorite(entry))
        XCTAssertEqual(restored.favoriteEntries.map(\.id), [entry.id])
        XCTAssertEqual(restored.todayCount, 3)
    }

    func testArabicSearchIgnoresMarksAndTatweelWithoutChangingSourceText() throws {
        let catalog = fixtureCatalog()
        let original = catalog.entries[0].text
        try catalog.validate()

        XCTAssertEqual(catalog.search("تجربة النص الاول").map(\.id), ["sample.capped"])
        XCTAssertEqual(catalog.search("تجـربة النـص الأوّل").map(\.id), ["sample.capped"])
        XCTAssertEqual(catalog.search("المكتبة").map(\.id), ["sample.free"])
        XCTAssertTrue(catalog.search("   ").isEmpty)
        XCTAssertEqual(catalog.entries[0].text, original, "Search normalization must never rewrite displayed source text.")
        XCTAssertEqual(original, "تَجْرِبَةُ النَّصِّ الأوَّلِ")
    }

    func testSearchTreatsTaMarbutaAndHaAsTheSameLetterInFixtureCatalog() {
        let catalog = fixtureCatalog()

        XCTAssertEqual(catalog.search("المكتبة").map(\.id), ["sample.free"])
        XCTAssertEqual(catalog.search("المكتبه").map(\.id), catalog.search("المكتبة").map(\.id))
    }

    func testSearchTreatsTaMarbutaAndHaAsTheSameLetterInShippedCatalog() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json"))
        let catalog = try Catalog.load(from: url)
        let pairs = [("الصلاه", "الصلاة"), ("سوره", "سورة"), ("القيامه", "القيامة"), ("الجنه", "الجنة")]

        for (typedWithHa, spelledWithTa) in pairs {
            let expected = catalog.search(spelledWithTa).map(\.id)
            XCTAssertFalse(expected.isEmpty, "\(spelledWithTa) must find records.")
            XCTAssertEqual(catalog.search(typedWithHa).map(\.id), expected, "\(typedWithHa) must match \(spelledWithTa).")
        }
    }

    func testCorruptCatalogRelationsAndCountsAreRejected() {
        let fixture = fixtureCatalog()
        let invalidEntry = DhikrEntry(id: "broken", categoryIDs: ["missing"], title: "تجربة",
                                     text: "نص تجريبي", source: nil, targetCount: 0, notes: nil)
        let broken = Catalog(schemaVersion: 1, categories: fixture.categories, entries: [invalidEntry])
        XCTAssertThrowsError(try broken.validate())
        let duplicated = Catalog(schemaVersion: 1, categories: fixture.categories,
                                 entries: [fixture.entries[0], fixture.entries[0]])
        XCTAssertThrowsError(try duplicated.validate())
    }

    func testBundledCatalogHasContentAndConsistentReferences() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json"),
                                "The recovered catalog must be bundled in the app.")
        let catalog = try Catalog.load(from: url)
        XCTAssertFalse(catalog.categories.isEmpty)
        XCTAssertFalse(catalog.entries.isEmpty)
        let categoryIDs = Set(catalog.categories.map(\.id))
        for category in catalog.categories {
            XCTAssertFalse(category.id.isEmpty)
            XCTAssertFalse(category.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertNotEqual(category.title.searchKey, "الكنوز".searchKey,
                              "The excluded feature must not appear as a navigable category.")
            if let parentID = category.parentID {
                XCTAssertTrue(categoryIDs.contains(parentID), "Missing parent for \(category.id)")
                XCTAssertNotEqual(category.id, parentID)
            }
        }
        for entry in catalog.entries {
            XCTAssertFalse(entry.id.isEmpty)
            XCTAssertFalse(entry.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertEqual(Set(entry.categoryIDs).count, entry.categoryIDs.count)
        }
    }

    func testDailyAdhkarCountsSurviveReloadWithinTheSameLocalDay() throws {
        try withDailyResetFile { url in
            var date = try dailyResetDate("2026-10-29T00:05:00Z")
            let calendar = try dailyResetCalendar(timeZone: "Asia/Riyadh")
            let catalog = fixtureCatalog()
            let store = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
            store.increment(catalog.entries[0], categoryID: catalog.categories[0].id)
            store.increment(catalog.entries[0], categoryID: catalog.categories[0].id)
            store.increment(catalog.entries[1])
            let saved = store.state
            XCTAssertEqual(saved.adhkarDayStamp, "2026-10-29")

            date = try dailyResetDate("2026-10-29T20:45:00Z") // 23:45 in Riyadh.
            let restored = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
            XCTAssertEqual(restored.state, saved)
            XCTAssertEqual(restored.count(for: catalog.entries[0], categoryID: catalog.categories[0].id), 2)
            XCTAssertEqual(restored.count(for: catalog.entries[1]), 1)
            XCTAssertFalse(restored.refreshAdhkarDayIfNeeded())
        }
    }

    func testColdLaunchAfterSeveralDaysResetsOnlyAdhkarAndPreservesFiniteOrUnlimitedTasbih() throws {
        for goal in [100, UserState.unlimitedTasbihGoal] {
            try withDailyResetFile { url in
                var date = try dailyResetDate("2026-10-29T12:00:00Z")
                let calendar = try dailyResetCalendar(timeZone: "UTC")
                let catalog = fixtureCatalog()
                let store = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
                let categoryID = catalog.categories[0].id
                store.selectedCategoryID = categoryID
                store.setReadingAnchor(catalog.entries[0].id, for: categoryID)
                store.increment(catalog.entries[0], categoryID: categoryID)
                store.increment(catalog.entries[0], categoryID: categoryID)
                store.increment(catalog.entries[0], categoryID: "another-category")
                for _ in 0..<4 { store.increment(catalog.entries[1]) }
                store.toggleFavorite(catalog.entries[0])
                store.tasbihGoal = goal
                for _ in 0..<5 { store.incrementTasbih() }
                store.language = .fr
                store.textSize = 36
                store.showDiacritics = false
                store.appearance = .dark
                store.hapticsEnabled = false
                let before = store.state

                date = try dailyResetDate("2026-11-02T12:00:00Z")
                let restored = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
                var expected = before
                expected.counts = [:]
                expected.adhkarDayStamp = "2026-11-02"
                XCTAssertEqual(restored.state, expected,
                               "A daily reset must change only the adhkar counters and their day stamp.")
                XCTAssertEqual(try dailyResetSavedState(at: url), expected,
                               "The reset must be persisted during launch, without waiting for an action or termination.")
                XCTAssertEqual(restored.count(for: catalog.entries[0], categoryID: categoryID), 0)
                XCTAssertEqual(restored.count(for: catalog.entries[0], categoryID: "another-category"), 0)
                XCTAssertEqual(restored.count(for: catalog.entries[1]), 0)
                XCTAssertEqual(restored.state.tasbihCount, 5)
                XCTAssertEqual(restored.tasbihGoal, goal)
                XCTAssertEqual(restored.totalCount, before.dailyTotals.values.reduce(0, +))
                XCTAssertEqual(restored.todayCount, 0)
            }
        }
    }

    func testActiveDailyRefreshIsImmediateDurableAndIdempotent() throws {
        try withDailyResetFile { url in
            var date = try dailyResetDate("2026-10-29T12:00:00Z")
            let calendar = try dailyResetCalendar(timeZone: "UTC")
            let catalog = fixtureCatalog()
            let store = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
            store.increment(catalog.entries[0])
            store.incrementTasbih()
            date = try dailyResetDate("2026-10-29T23:59:59Z")
            XCTAssertFalse(store.refreshAdhkarDayIfNeeded())
            XCTAssertEqual(store.count(for: catalog.entries[0]), 1)

            date = try dailyResetDate("2026-10-30T00:00:00Z")
            XCTAssertTrue(store.refreshAdhkarDayIfNeeded())
            XCTAssertEqual(store.state.adhkarDayStamp, "2026-10-30")
            XCTAssertTrue(store.state.counts.isEmpty)
            XCTAssertEqual(store.state.tasbihCount, 1)
            XCTAssertEqual(store.totalCount, 2)
            let afterRefresh = store.state
            XCTAssertEqual(try dailyResetSavedState(at: url), afterRefresh)
            XCTAssertFalse(store.refreshAdhkarDayIfNeeded())
            XCTAssertEqual(store.state, afterRefresh)

            let restored = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
            XCTAssertEqual(restored.state, afterRefresh)
        }
    }

    func testDailyCountReadDoesNotMutateButIncrementAndResetRefreshBeforeActing() throws {
        try withDailyResetFile { url in
            var date = try dailyResetDate("2026-10-29T23:59:00Z")
            let calendar = try dailyResetCalendar(timeZone: "UTC")
            let catalog = fixtureCatalog()
            let capped = catalog.entries[0]
            let free = catalog.entries[1]
            let store = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
            for _ in 0..<3 { store.increment(capped) }
            store.increment(free, categoryID: catalog.categories[0].id)
            let priorState = store.state
            let priorFile = try Data(contentsOf: url)

            date = try dailyResetDate("2026-10-30T00:00:00Z")
            XCTAssertEqual(store.count(for: capped), 0,
                           "A reader drawn before a lifecycle refresh must not show yesterday's completed count.")
            XCTAssertEqual(store.state, priorState, "A view-body read must not mutate observable state.")
            XCTAssertEqual(try Data(contentsOf: url), priorFile)
            XCTAssertEqual(store.increment(capped), .increment,
                           "Yesterday's completed target must not prevent today's first repetition.")
            XCTAssertEqual(store.count(for: capped), 1)
            XCTAssertEqual(store.count(for: free, categoryID: catalog.categories[0].id), 0)
            XCTAssertEqual(store.totalCount, 5)
            XCTAssertEqual(store.state.adhkarDayStamp, "2026-10-30")
            XCTAssertEqual(try dailyResetSavedState(at: url), store.state)

            store.increment(free, categoryID: catalog.categories[0].id)
            date = try dailyResetDate("2026-10-31T00:00:00Z")
            store.reset(free, categoryID: catalog.categories[0].id)
            XCTAssertEqual(store.count(for: capped), 0)
            XCTAssertTrue(store.state.counts.values.allSatisfy { $0 == 0 })
            XCTAssertEqual(store.state.adhkarDayStamp, "2026-10-31")
            XCTAssertEqual(store.totalCount, 6)
            XCTAssertEqual(try dailyResetSavedState(at: url), store.state)
        }
    }

    func testTimezoneResetsOnlyWhenGregorianLocalDateChangesRegardlessOfCalendarIdentifier() throws {
        try withDailyResetFile { url in
            let date = try dailyResetDate("2026-10-29T12:00:00Z")
            var calendar = try dailyResetCalendar(timeZone: "UTC")
            let catalog = fixtureCatalog()
            let store = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
            store.increment(catalog.entries[0])
            store.incrementTasbih()
            XCTAssertEqual(store.state.adhkarDayStamp, "2026-10-29")

            calendar = try dailyResetCalendar(timeZone: "Asia/Riyadh")
            XCTAssertFalse(store.refreshAdhkarDayIfNeeded(), "A new timezone on the same local date must keep the count.")
            calendar = try dailyResetCalendar(timeZone: "Asia/Riyadh", identifier: .islamicUmmAlQura)
            XCTAssertFalse(store.refreshAdhkarDayIfNeeded(), "Changing the preferred calendar must not create a new daily session.")
            XCTAssertEqual(store.count(for: catalog.entries[0]), 1)
            XCTAssertEqual(store.state.adhkarDayStamp, "2026-10-29")

            calendar = try dailyResetCalendar(timeZone: "Pacific/Kiritimati", identifier: .islamicUmmAlQura)
            XCTAssertTrue(store.refreshAdhkarDayIfNeeded(), "The same instant is already October 30 in UTC+14.")
            XCTAssertEqual(store.state.adhkarDayStamp, "2026-10-30")
            XCTAssertEqual(store.count(for: catalog.entries[0]), 0)
            XCTAssertEqual(store.state.tasbihCount, 1)
            XCTAssertEqual(store.totalCount, 2)
            XCTAssertEqual(try dailyResetSavedState(at: url), store.state)
        }
    }

    func testNextAdhkarDayBoundaryFollowsTwentyThreeAndTwentyFiveHourDSTDays() throws {
        let calendar = try dailyResetCalendar(timeZone: "America/Los_Angeles")
        let cases: [(start: String, next: String, hours: Double)] = [
            ("2026-03-08T08:00:00Z", "2026-03-09T07:00:00Z", 23),
            ("2026-11-01T07:00:00Z", "2026-11-02T08:00:00Z", 25)
        ]
        for test in cases {
            let date = try dailyResetDate(test.start)
            let expected = try dailyResetDate(test.next)
            let store = AppStore(catalog: fixtureCatalog(), now: { date }, calendar: { calendar })
            let boundary = try XCTUnwrap(store.nextAdhkarDayBoundary)
            XCTAssertEqual(boundary.timeIntervalSince1970, expected.timeIntervalSince1970, accuracy: 0.001)
            XCTAssertEqual(boundary.timeIntervalSince(date), test.hours * 60 * 60, accuracy: 0.001,
                           "Daily rollover must use the next local midnight, not a fixed 24-hour interval.")
        }
    }

    func testLegacyProgressWithoutDayStampAdoptsTodayWithoutLosingCountsThenResetsTomorrow() throws {
        try withDailyResetFile { url in
            var date = try dailyResetDate("2026-10-29T12:00:00Z")
            let calendar = try dailyResetCalendar(timeZone: "UTC")
            let catalog = fixtureCatalog()
            var legacy = UserState()
            legacy.counts = [catalog.entries[0].id: 2, "sample.category::sample.free": 4]
            legacy.tasbihCount = 17
            legacy.tasbihGoal = UserState.unlimitedTasbihGoal
            legacy.favorites = [catalog.entries[0].id]
            legacy.dailyTotals = ["2026-10-29": 23]
            var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(legacy)) as? [String: Any])
            object.removeValue(forKey: "adhkarDayStamp")
            try JSONSerialization.data(withJSONObject: object).write(to: url)

            let migrated = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
            var expected = legacy
            expected.adhkarDayStamp = "2026-10-29"
            XCTAssertEqual(migrated.state, expected)
            XCTAssertEqual(migrated.count(for: catalog.entries[0]), 2)
            XCTAssertEqual(migrated.count(for: catalog.entries[1], categoryID: "sample.category"), 4)
            XCTAssertEqual(try dailyResetSavedState(at: url), expected,
                           "Adopting a legacy session must write the day stamp immediately.")

            date = try dailyResetDate("2026-10-30T12:00:00Z")
            let tomorrow = AppStore(catalog: catalog, persistenceURL: url, now: { date }, calendar: { calendar })
            expected.counts = [:]
            expected.adhkarDayStamp = "2026-10-30"
            XCTAssertEqual(tomorrow.state, expected)
            XCTAssertEqual(try dailyResetSavedState(at: url), expected)
        }
    }

    private func withDailyResetFile(_ body: (URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BaqyatDailyReset-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(directory.appendingPathComponent("progress.json"))
    }

    private func dailyResetDate(_ value: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: value))
    }

    private func dailyResetCalendar(timeZone: String, identifier: Calendar.Identifier = .gregorian) throws -> Calendar {
        var calendar = Calendar(identifier: identifier)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: timeZone))
        return calendar
    }

    private func dailyResetSavedState(at url: URL) throws -> UserState {
        try JSONDecoder().decode(UserState.self, from: Data(contentsOf: url))
    }

    // Synthetic nonreligious text only: no test fixture invents devotional content.
    private func fixtureCatalog() -> Catalog {
        Catalog(schemaVersion: 1,
                categories: [DhikrCategory(id: "sample.category", title: "نصوص تجريبية", parentID: nil)],
                entries: [
                    DhikrEntry(id: "sample.capped", categoryIDs: ["sample.category"], title: "تجربة محددة",
                               text: "تَجْرِبَةُ النَّصِّ الأوَّلِ", source: "مصدر اختبار فقط", targetCount: 3, notes: nil),
                    DhikrEntry(id: "sample.free", categoryIDs: ["sample.category"], title: "تجربة حرة",
                               text: "الْمَكْتَبَةُ وَالْقِرَاءَةُ", source: nil, targetCount: nil, notes: nil)
                ])
    }
}


extension AppStoreTests {
    func testReviewedDuplicateChoicesPreserveCompleteOriginalRecordsAndStableIDs() throws {
        let catalog = try reviewedCatalog()
        XCTAssertEqual(catalog.entries.count, 887)
        XCTAssertEqual(Catalog.reviewedPresentationChoices.count, 9)
        for choice in Catalog.reviewedPresentationChoices {
            let originals = catalog.originalEntries(in: choice.categoryID)
            let selected = try XCTUnwrap(originals.first { $0.id == choice.retainedID })
            let visible = catalog.entries(in: choice.categoryID)
            let splitIDs = catalog.splitComponentIDs(for: selected.id)
            if splitIDs.isEmpty {
                XCTAssertEqual(visible.first { $0.id == choice.retainedID }, selected,
                               "Unsplit reviewed representatives remain exact original records.")
            } else {
                XCTAssertTrue(originals.contains(selected), "Splitting presentation must retain the full original.")
                XCTAssertEqual(visible.filter { splitIDs.contains($0.id) }.map(\.id), splitIDs)
                XCTAssertFalse(visible.contains { $0.id == selected.id })
            }
            XCTAssertFalse(choice.omittedIDs.contains(choice.retainedID))
            for omittedID in choice.omittedIDs {
                XCTAssertTrue(originals.contains { $0.id == omittedID })
                XCTAssertFalse(visible.contains { $0.id == omittedID })
                XCTAssertEqual(catalog.presentedEntryID(for: omittedID, in: choice.categoryID), splitIDs.first ?? selected.id)
            }
        }
    }

    func testMorningAndEveningSplitHundredCountBundlesWithoutChangingOtherOccasions() throws {
        let catalog = try reviewedCatalog()
        XCTAssertEqual(catalog.entries.count, 887)
        XCTAssertEqual(catalog.availableEntries.count, 889)
        for (categoryID, parentID, omittedID, expectedCount) in [
            ("category-137", "zekr-493", "zekr-95", 27),
            ("category-141", "zekr-494", "zekr-2983", 25)
        ] {
            let original = try XCTUnwrap(catalog.entries.first { $0.id == parentID })
            XCTAssertEqual(original.readingText.split(separator: "\n").count, 4)
            XCTAssertEqual(original.targetCount, 100)
            XCTAssertTrue(catalog.originalEntries(in: categoryID).contains(original))
            let displayed = catalog.entries(in: categoryID)
            XCTAssertEqual(displayed.count, expectedCount)
            let childIDs = ["\(parentID)-triad", "\(parentID)-tahlil"]
            XCTAssertEqual(catalog.splitComponentIDs(for: parentID), childIDs)
            let firstIndex = try XCTUnwrap(displayed.firstIndex { $0.id == childIDs[0] })
            XCTAssertEqual(Array(displayed[firstIndex...firstIndex + 1]).map(\.id), childIDs)
            XCTAssertEqual(displayed[firstIndex].readingText.split(separator: "\n").count, 3)
            XCTAssertEqual(displayed[firstIndex + 1].readingText.split(separator: "\n").count, 1)
            XCTAssertEqual(displayed[firstIndex].splitComponentRole, .triad)
            XCTAssertEqual(displayed[firstIndex + 1].splitComponentRole, .tahlil)
            XCTAssertFalse(displayed.contains { [parentID, omittedID].contains($0.id) })
            XCTAssertFalse(catalog.availableEntries.contains { $0.id == parentID })
            for child in displayed[firstIndex...firstIndex + 1] {
                XCTAssertEqual(child.targetCount, 100)
                XCTAssertEqual(child.categoryIDs, [categoryID])
                XCTAssertEqual(child.source, original.source)
                XCTAssertTrue(original.text.contains(child.text))
                XCTAssertTrue(original.readingText.contains(child.readingText))
                XCTAssertNil(child.notes, "Do not copy the parent's shared grading/reward notes onto both components.")
                XCTAssertEqual(catalog.firstVisibleCategory(for: child)?.id, categoryID)
                XCTAssertEqual(catalog.presentedEntryID(for: child.id, in: categoryID), child.id)
                for language in ["en", "fr"] {
                    let excerpt = try XCTUnwrap(child.translatedText(for: language))
                    XCTAssertTrue(try XCTUnwrap(original.translations?[language]).contains(excerpt))
                }
            }
            XCTAssertEqual(catalog.presentedEntryID(for: parentID, in: categoryID), childIDs[0])
            XCTAssertEqual(catalog.presentedEntryID(for: omittedID, in: categoryID), childIDs[0])
        }
        for categoryID in ["category-310", "category-315"] {
            let entries = catalog.entries(in: categoryID)
            XCTAssertEqual(entries.first { $0.id == "zekr-95" }?.targetCount, 1)
            XCTAssertEqual(entries.first { $0.id == "zekr-93" }?.targetCount, 100)
        }
        XCTAssertFalse(catalog.entries(in: "category-137").contains { $0.id == "zekr-93" })
    }

    func testSplitSearchDoesNotLeakTheSiblingFormulaAndMissingTranslationsStayMissing() throws {
        let catalog = try reviewedCatalog()
        for query in ["سبحان الله", "Subẖâna Allâh", "Gloire à Allah"] {
            let ids = Set(catalog.search(query).map(\.id))
            XCTAssertTrue(ids.contains("zekr-493-triad"))
            XCTAssertTrue(ids.contains("zekr-494-triad"))
            XCTAssertFalse(ids.contains("zekr-493-tahlil"))
            XCTAssertFalse(ids.contains("zekr-494-tahlil"))
            XCTAssertFalse(ids.contains("zekr-493"))
            XCTAssertFalse(ids.contains("zekr-494"))
        }
        for query in ["لا إله إلا الله وحده", "There is no god but Allah", "Il n'y a point de divinité"] {
            let ids = Set(catalog.search(query).map(\.id))
            XCTAssertTrue(ids.contains("zekr-493-tahlil"))
            XCTAssertTrue(ids.contains("zekr-494-tahlil"))
            XCTAssertFalse(ids.contains("zekr-493-triad"))
            XCTAssertFalse(ids.contains("zekr-494-triad"))
        }
        for (query, matchingRole, otherRole) in [
            ("عتق مائة رقبة", "triad", "tahlil"),
            ("لم يجئ يوم القيامة", "tahlil", "triad")
        ] {
            let ids = Set(catalog.search(query).map(\.id))
            for parentID in ["zekr-493", "zekr-494"] {
                XCTAssertTrue(ids.contains("\(parentID)-\(matchingRole)"),
                              "A component's own original narration and reward remain searchable.")
                XCTAssertFalse(ids.contains("\(parentID)-\(otherRole)"))
            }
        }
        let parent = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-493" })
        let category = try XCTUnwrap(catalog.category(id: "category-137"))
        let untranslated = DhikrEntry(id: parent.id, categoryIDs: parent.categoryIDs, title: parent.title,
                                     text: parent.text, source: parent.source, targetCount: parent.targetCount,
                                     notes: parent.notes, recitationText: parent.recitationText, translations: nil)
        let withoutTranslations = Catalog(schemaVersion: 1, categories: [category], entries: [untranslated])
        XCTAssertEqual(withoutTranslations.availableEntries.count, 2)
        for child in withoutTranslations.availableEntries {
            XCTAssertNil(child.translatedText(for: "en"))
            XCTAssertNil(child.translatedText(for: "fr"))
        }
        let changedSource = DhikrEntry(id: parent.id, categoryIDs: parent.categoryIDs, title: parent.title,
                                      text: parent.text, source: nil, targetCount: parent.targetCount,
                                      notes: parent.notes, recitationText: parent.recitationText, translations: parent.translations)
        let unreviewed = Catalog(schemaVersion: 1, categories: [category], entries: [changedSource])
        XCTAssertEqual(unreviewed.availableEntries, [changedSource], "A changed source must not receive a stale split citation.")
        XCTAssertEqual(unreviewed.entries(in: category.id), [changedSource])
    }

    func testSearchComparesWordsAloneWhateverPunctuationAndSpacingSeparateThem() {
        let category = DhikrCategory(id: "sample.category", title: "sample", parentID: nil)
        let punctuated = DhikrEntry(id: "sample.punctuated", categoryIDs: [category.id], title: "first",
                                    text: "blue river, stone: wind\nrain \"cloud\" (field)")
        let plain = DhikrEntry(id: "sample.plain", categoryIDs: [category.id], title: "second",
                               text: "blue river stone wind rain cloud field")
        let other = DhikrEntry(id: "sample.other", categoryIDs: [category.id], title: "third",
                               text: "blue stone river")
        let catalog = Catalog(schemaVersion: 1, categories: [category], entries: [punctuated, plain, other])

        for query in ["blue river stone wind", "blue  river   stone wind", "blue river, stone: wind",
                      "  blue\nriver stone\twind  ", "\"blue\" river (stone) wind"] {
            XCTAssertEqual(catalog.search(query).map(\.id), ["sample.punctuated", "sample.plain"], query)
        }
        XCTAssertEqual(catalog.search("rain cloud field").map(\.id), ["sample.punctuated", "sample.plain"])
        XCTAssertEqual(catalog.search("river stone").map(\.id), ["sample.punctuated", "sample.plain"])
        XCTAssertEqual(catalog.search("ver sto").map(\.id), ["sample.punctuated", "sample.plain"],
                       "Parts of words still match.")
        XCTAssertEqual(catalog.search("stone river").map(\.id), ["sample.other"], "Word order still matters.")
        XCTAssertTrue(catalog.search("").isEmpty)
        XCTAssertTrue(catalog.search("   \n ").isEmpty)
        XCTAssertTrue(catalog.search(",:;()\"").isEmpty)
    }

    func testShippedCatalogSearchFindsAPhraseWithoutItsCommasAndWithExtraSpaces() throws {
        let catalog = try reviewedCatalog()
        let phrase = "لا اله الا الله وحده لا شريك له له الملك"
        XCTAssertGreaterThanOrEqual(catalog.search(phrase).count, 20)
        XCTAssertEqual(catalog.search(phrase.replacingOccurrences(of: " ", with: "  ")).map(\.id),
                       catalog.search(phrase).map(\.id))
        let single = catalog.search("سبحان الله وبحمده")
        XCTAssertFalse(single.isEmpty)
        XCTAssertEqual(catalog.search("سبحان الله  وبحمده").map(\.id), single.map(\.id))
    }

    func testDifferentSurahsRidingStagesAndPrayerCountSchemesRemainDistinct() throws {
        let catalog = try reviewedCatalog()
        for categoryID in ["category-137", "category-141"] {
            let ids = Set(catalog.entries(in: categoryID).map(\.id))
            XCTAssertTrue(Set(["zekr-84", "zekr-484", "zekr-485"]).isSubset(of: ids))
        }
        let riding = catalog.entries(in: "category-288")
        XCTAssertEqual(riding.first { $0.id == "zekr-287" }?.targetCount, 1)
        XCTAssertEqual(riding.first { $0.id == "zekr-289" }?.targetCount, 3)
        let afterPrayer = Set(catalog.entries(in: "category-157").map(\.id))
        XCTAssertTrue(Set(["zekr-79", "zekr-282", "zekr-278", "zekr-283", "zekr-279", "zekr-284"]).isSubset(of: afterPrayer))
    }

    func testOriginalSearchAndFavoritesRemainAccessibleWithoutBorrowingRepresentativeIdentity() throws {
        let catalog = try reviewedCatalog()
        let original = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-3001" })
        let elsewhere = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-95" })
        let store = AppStore(catalog: catalog)
        store.toggleFavorite(original)
        XCTAssertEqual(store.favoriteEntries, [original])
        XCTAssertNil(catalog.firstVisibleCategory(for: original),
                     "An omitted-only record opens the exact-original reader, not another record's bookmark.")
        XCTAssertEqual(catalog.firstVisibleCategory(for: elsewhere)?.id, "category-310")
        XCTAssertTrue(catalog.search("عافني").contains { $0.id == original.id })
        XCTAssertFalse(store.isFavorite(try XCTUnwrap(catalog.entries.first { $0.id == "zekr-2986" })))
    }

    func testSavedOmittedAnchorResolvesWithoutMigratingCountersFavoritesOrTasbih() throws {
        try withDailyResetFile { url in
            let catalog = try reviewedCatalog()
            let omitted = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-95" })
            let kept = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-493" })
            let store = AppStore(catalog: catalog, persistenceURL: url, now: { self.fixedDate })
            store.setReadingAnchor(omitted.id, for: "category-137")
            XCTAssertEqual(store.increment(omitted, categoryID: "category-137"), .completion)
            store.toggleFavorite(omitted)
            store.tasbihGoal = UserState.unlimitedTasbihGoal
            store.incrementTasbih()
            let before = store.state
            let savedBytes = try Data(contentsOf: url)
            XCTAssertEqual(store.readingAnchor(for: "category-137"), "zekr-493-triad")
            XCTAssertEqual(store.state, before)
            XCTAssertEqual(try Data(contentsOf: url), savedBytes)
            let restored = AppStore(catalog: catalog, persistenceURL: url, now: { self.fixedDate })
            XCTAssertEqual(restored.state, before)
            XCTAssertEqual(restored.count(for: omitted, categoryID: "category-137"), 1)
            XCTAssertEqual(restored.count(for: kept, categoryID: "category-137"), 0,
                           "A completed one-count record must not complete or add repetitions to the hundred-count record.")
            XCTAssertEqual(restored.state.tasbihCount, 1)
            XCTAssertEqual(restored.tasbihGoal, UserState.unlimitedTasbihGoal)
            XCTAssertTrue(restored.isFavorite(omitted))
        }
    }

    func testPresentationDoesNotHideAnEntryWhenItsReviewedRepresentativeIsMissing() {
        let category = DhikrCategory(id: "category-137", title: "اختبار")
        let entry = DhikrEntry(id: "zekr-95", categoryIDs: [category.id], title: "اختبار", text: "نص اختباري", targetCount: 1)
        let catalog = Catalog(schemaVersion: 1, categories: [category], entries: [entry])
        XCTAssertEqual(catalog.entries(in: category.id), [entry])
        XCTAssertEqual(catalog.presentedEntryID(for: entry.id, in: category.id), entry.id)
    }

    private func reviewedCatalog() throws -> Catalog {
        try Catalog.load(from: XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json")))
    }
}

extension AppStoreTests {
    func testBundledEveningHasbiAllahRequiresSevenWithoutChangingMorningIdentity() throws {
        let catalog = try reviewedCatalog()
        let evening = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-3024" })
        let morning = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-3000" })
        XCTAssertEqual(evening.categoryIDs, ["category-141"])
        XCTAssertEqual(morning.categoryIDs, ["category-137"])
        XCTAssertEqual(evening.targetCount, 7)
        XCTAssertEqual(morning.targetCount, 7)
        XCTAssertEqual(evening.readingText, morning.readingText)
        XCTAssertNotEqual(evening.id, morning.id)
        XCTAssertEqual(catalog.entries(in: "category-141").first { $0.id == evening.id }, evening)
        XCTAssertEqual(catalog.entries(in: "category-137").first { $0.id == morning.id }, morning)
        let occurrence = try XCTUnwrap(LibraryIndex(catalog: catalog).sections
            .flatMap(\.occurrences).first { $0.category.id == "category-141" && $0.entry.id == evening.id })
        XCTAssertEqual(occurrence.entry.targetCount, 7)
    }

    func testEveningCountCorrectionPreservesSavedProgressAndCompletesOnlyAtSeven() throws {
        let corrected = try reviewedCatalog()
        let evening = try XCTUnwrap(corrected.entries.first { $0.id == "zekr-3024" })
        let morning = try XCTUnwrap(corrected.entries.first { $0.id == "zekr-3000" })
        let other = try XCTUnwrap(corrected.entries(in: "category-141").first { $0.id != evening.id })
        XCTAssertEqual(evening.targetCount, 7)

        // Recreate the previous shipped target without changing any record identity or content.
        let previousEvening = DhikrEntry(
            id: evening.id, categoryIDs: evening.categoryIDs, title: evening.title, text: evening.text,
            source: evening.source, targetCount: 1, notes: evening.notes,
            recitationText: evening.recitationText, translations: evening.translations
        )
        let previous = Catalog(schemaVersion: corrected.schemaVersion, categories: corrected.categories,
                               entries: corrected.entries.map { $0.id == evening.id ? previousEvening : $0 })
        try previous.validate()
        let date = try dailyResetDate("2026-11-14T12:00:00Z")
        let calendar = try dailyResetCalendar(timeZone: "Asia/Riyadh")
        let yesterday = try XCTUnwrap(calendar.date(byAdding: .day, value: -1, to: date))

        // Test both persisted key formats independently; the other key must remain untouched.
        let contexts: [String?] = ["category-141", nil]
        for categoryID in contexts {
            try withDailyResetFile { url in
                let history = AppStore(catalog: previous, persistenceURL: url,
                                       now: { yesterday }, calendar: { calendar })
                for _ in 0..<3 { history.incrementTasbih() }
                let oldStore = AppStore(catalog: previous, persistenceURL: url,
                                        now: { date }, calendar: { calendar })
                oldStore.selectedCategoryID = "category-141"
                oldStore.setReadingAnchor(evening.id, for: "category-141")
                oldStore.setReadingAnchor(morning.id, for: "category-137")
                XCTAssertEqual(oldStore.increment(previousEvening, categoryID: "category-141"), .completion)
                XCTAssertEqual(oldStore.increment(previousEvening), .completion)
                for _ in 0..<2 { oldStore.increment(morning, categoryID: "category-137") }
                oldStore.increment(other, categoryID: "category-141")
                oldStore.toggleFavorite(previousEvening)
                oldStore.toggleFavorite(morning)
                oldStore.tasbihGoal = UserState.unlimitedTasbihGoal
                for _ in 0..<4 { oldStore.incrementTasbih() }
                oldStore.textSize = 36
                oldStore.showDiacritics = false
                oldStore.appearance = .dark
                oldStore.hapticsEnabled = false
                oldStore.language = .fr
                XCTAssertNil(oldStore.storageError)
                let before = oldStore.state
                let savedBytes = try Data(contentsOf: url)
                let totalBefore = oldStore.totalCount
                XCTAssertEqual(before.dailyTotals.count, 2)
                XCTAssertEqual(before.tasbihCount, 7)

                let restored = AppStore(catalog: corrected, persistenceURL: url,
                                        now: { date }, calendar: { calendar })
                XCTAssertNil(restored.storageError)
                XCTAssertEqual(restored.state, before)
                XCTAssertEqual(try Data(contentsOf: url), savedBytes,
                               "A catalog correction must not rewrite or migrate saved progress on load.")
                XCTAssertEqual(restored.count(for: evening, categoryID: "category-141"), 1)
                XCTAssertEqual(restored.count(for: evening), 1)
                XCTAssertEqual(restored.count(for: morning, categoryID: "category-137"), 2)
                XCTAssertEqual(restored.readingAnchor(for: "category-141"), evening.id)
                XCTAssertTrue(restored.isFavorite(evening))

                for count in 2...7 {
                    let feedback = restored.increment(evening, categoryID: categoryID)
                    XCTAssertEqual(feedback, count == 7 ? .completion : .increment)
                    XCTAssertEqual(restored.count(for: evening, categoryID: categoryID), count)
                }
                var expected = before
                let changedKey = categoryID.map { "\($0)::\(evening.id)" } ?? evening.id
                expected.counts[changedKey] = 7
                let todayKey = try XCTUnwrap(before.adhkarDayStamp)
                expected.dailyTotals[todayKey, default: 0] += 6
                XCTAssertEqual(restored.state, expected,
                               "Only the chosen evening counter and today's actual six repetitions may change.")
                XCTAssertEqual(restored.totalCount, totalBefore + 6)
                XCTAssertEqual(try dailyResetSavedState(at: url), expected)
                let completedBytes = try Data(contentsOf: url)
                for _ in 0..<3 { XCTAssertNil(restored.increment(evening, categoryID: categoryID)) }
                XCTAssertEqual(restored.state, expected)
                XCTAssertEqual(try Data(contentsOf: url), completedBytes)
                let reopened = AppStore(catalog: corrected, persistenceURL: url,
                                        now: { date }, calendar: { calendar })
                XCTAssertEqual(reopened.state, expected)
                XCTAssertEqual(reopened.count(for: evening, categoryID: categoryID), 7)
                XCTAssertEqual(reopened.count(for: morning, categoryID: "category-137"), 2)
            }
        }
    }
}

@MainActor
final class LibraryIndexTests: XCTestCase {
    func testBundledIndexCoversEveryPresentedOccurrenceExactlyOnceInItsSourceContext() throws {
        let catalog = try bundledCatalog()
        let index = LibraryIndex(catalog: catalog)
        let occurrences = index.sections.flatMap(\.occurrences)
        let contentCategories = catalog.categories.filter { !catalog.entries(in: $0.id).isEmpty }
        let expectedContexts = Set(contentCategories.flatMap { category in
            catalog.entries(in: category.id).map { "\(category.id)::\($0.id)" }
        })

        XCTAssertEqual(index.sections.count, 49)
        XCTAssertEqual(occurrences.count, 945)
        XCTAssertEqual(Set(occurrences.map(\.id)).count, occurrences.count,
                       "Shared records need distinct, stable occurrence identities.")
        XCTAssertEqual(Set(occurrences.map { "\($0.category.id)::\($0.entry.id)" }), expectedContexts,
                       "Flattening must neither lose a leaf occurrence nor invent a root-level one.")
        XCTAssertEqual(Set(occurrences.map { $0.category.id }), Set(contentCategories.map(\.id)))
        XCTAssertEqual(Set(occurrences.map { $0.category.id }).count, 552)

        for section in index.sections {
            XCTAssertNil(section.category.parentID)
            for item in section.occurrences {
                XCTAssertTrue(item.entry.categoryIDs.contains(item.category.id))
                var root = item.category
                var visited: Set<String> = []
                while let parentID = root.parentID {
                    guard visited.insert(root.id).inserted else {
                        XCTFail("Unexpected category cycle at \(root.id)")
                        break
                    }
                    root = try XCTUnwrap(catalog.category(id: parentID))
                }
                XCTAssertEqual(root.id, section.id, "An occurrence must remain under its own root.")
            }
        }
    }

    func testBundledIndexPrioritizesDailyRootsAndPreservesSourceOrderWithinEveryLeaf() throws {
        let catalog = try bundledCatalog()
        let index = LibraryIndex(catalog: catalog)
        let roots = catalog.categories.filter { $0.parentID == nil }
        let dailyIDs = ["category-137", "category-141"]
        XCTAssertEqual(index.sections.map(\.id), dailyIDs + roots.map(\.id).filter { !dailyIDs.contains($0) })
        XCTAssertEqual(index.sections.prefix(2).map { $0.occurrences.count }, [27, 25])

        let occurrences = index.sections.flatMap(\.occurrences)
        for category in catalog.categories {
            XCTAssertEqual(occurrences.filter { $0.category.id == category.id }.map(\.entry),
                           catalog.entries(in: category.id),
                           "Preserve original order, wording, translations and targets in \(category.id).")
        }
        XCTAssertEqual(LibraryIndex(catalog: catalog).sections.flatMap(\.occurrences).map(\.id),
                       occurrences.map(\.id), "Rebuilding the index must retain card identities and order.")
    }

    func testSyntheticNestedContainersFlattenInSourceOrderWithoutMergingSharedRecords() throws {
        let catalog = fixtureCatalog()
        try catalog.validate()
        let index = LibraryIndex(catalog: catalog)
        XCTAssertEqual(index.sections.map(\.id), ["category-137", "category-141", "topic", "other"])
        XCTAssertFalse(index.sections.contains { $0.id == "empty" })
        let topic = try XCTUnwrap(index.sections.first { $0.id == "topic" })
        XCTAssertEqual(topic.occurrences.map { $0.category.id }, ["leaf-b", "leaf-b", "leaf-a", "leaf-a"])
        XCTAssertEqual(topic.occurrences.map { $0.entry.id }, ["shared", "exclusive", "tail", "shared"],
                       "Sibling source order and explicit leaf entry order take precedence over global record order.")
        XCTAssertEqual(Set(topic.occurrences.map(\.id)).count, 4)
        let shared = topic.occurrences.filter { $0.entry.id == "shared" }
        XCTAssertEqual(shared.count, 2)
        XCTAssertEqual(shared[0].entry, shared[1].entry)
        XCTAssertNotEqual(shared[0].id, shared[1].id)
        XCTAssertTrue(catalog.entries(in: "topic").isEmpty,
                      "View All must use descendant occurrences rather than an empty container reader.")
        XCTAssertFalse(topic.occurrences.contains { ["topic", "branch"].contains($0.category.id) })
    }

    func testIndexAppliesReviewedOmissionsWhileKeepingExactOriginalsAvailable() throws {
        let catalog = try bundledCatalog()
        let occurrences = LibraryIndex(catalog: catalog).sections.flatMap(\.occurrences)
        for choice in Catalog.reviewedPresentationChoices {
            let retained = try XCTUnwrap(catalog.entries.first { $0.id == choice.retainedID })
            let childIDs = catalog.splitComponentIDs(for: retained.id)
            if childIDs.isEmpty {
                XCTAssertEqual(occurrences.first {
                    $0.category.id == choice.categoryID && $0.entry.id == choice.retainedID
                }?.entry, retained)
            } else {
                XCTAssertEqual(occurrences.filter {
                    $0.category.id == choice.categoryID && childIDs.contains($0.entry.id)
                }.map { $0.entry.id }, childIDs)
                XCTAssertFalse(occurrences.contains { $0.entry.id == retained.id })
            }
            for omittedID in choice.omittedIDs {
                XCTAssertFalse(occurrences.contains {
                    $0.category.id == choice.categoryID && $0.entry.id == omittedID
                })
                XCTAssertTrue(catalog.originalEntries(in: choice.categoryID).contains { $0.id == omittedID })
            }
        }

        let original = try XCTUnwrap(catalog.entries.first { $0.id == "zekr-3001" })
        XCTAssertFalse(occurrences.contains { $0.entry.id == original.id })
        XCTAssertTrue(catalog.search("عافني").contains(original))
        XCTAssertNil(catalog.firstVisibleCategory(for: original),
                     "An omitted-only search result still needs the exact-original reader fallback.")
        let store = AppStore(catalog: catalog)
        store.toggleFavorite(original)
        XCTAssertEqual(store.favoriteEntries, [original])
        XCTAssertEqual(catalog.entries.count, 887)
    }

    func testTravelSharedRecordKeepsAllThreeDistinctOccasions() throws {
        let index = LibraryIndex(catalog: try bundledCatalog())
        let travel = try XCTUnwrap(index.sections.first { $0.id == "category-332" })
        let shared = travel.occurrences.filter { $0.entry.id == "zekr-233" }
        XCTAssertEqual(travel.occurrences.count, 19)
        XCTAssertEqual(Set(travel.occurrences.map { $0.entry.id }).count, 17)
        XCTAssertEqual(Set(shared.map { $0.category.id }), Set(["category-289", "category-294", "category-296"]))
        XCTAssertEqual(Set(shared.map(\.id)).count, 3,
                       "Travel, travel-route remembrance and returning from travel must not collapse into one card.")
    }

    func testIndexedOccurrencesKeepIndependentCountersAndAnchorsAcrossReload() throws {
        let catalog = fixtureCatalog()
        let topic = try XCTUnwrap(LibraryIndex(catalog: catalog).sections.first { $0.id == "topic" })
        let shared = topic.occurrences.filter { $0.entry.id == "shared" }
        let first = try XCTUnwrap(shared.first)
        let second = try XCTUnwrap(shared.last)
        XCTAssertNotEqual(first.category.id, second.category.id)
        let otherAnchor = try XCTUnwrap(topic.occurrences.first {
            $0.category.id == second.category.id && $0.entry.id != second.entry.id
        })
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("BaqyatLibraryIndex-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let date = Date(timeIntervalSince1970: 1_730_000_000)
        let store = AppStore(catalog: catalog, persistenceURL: url, now: { date })
        store.increment(first.entry, categoryID: first.category.id)
        store.increment(first.entry, categoryID: first.category.id)
        store.increment(second.entry, categoryID: second.category.id)
        store.setReadingAnchor(first.entry.id, for: first.category.id)
        store.setReadingAnchor(otherAnchor.entry.id, for: second.category.id)
        store.selectedCategoryID = second.category.id
        store.toggleFavorite(first.entry)
        XCTAssertNil(store.storageError)

        let restored = AppStore(catalog: catalog, persistenceURL: url, now: { date })
        XCTAssertEqual(restored.count(for: first.entry, categoryID: first.category.id), 2)
        XCTAssertEqual(restored.count(for: second.entry, categoryID: second.category.id), 1)
        XCTAssertEqual(restored.readingAnchor(for: first.category.id), first.entry.id)
        XCTAssertEqual(restored.readingAnchor(for: second.category.id), otherAnchor.entry.id)
        XCTAssertEqual(restored.selectedCategoryID, second.category.id)
        XCTAssertTrue(restored.isFavorite(second.entry), "Favorites intentionally retain the original shared record identity.")
        restored.reset(first.entry, categoryID: first.category.id)
        XCTAssertEqual(restored.count(for: second.entry, categoryID: second.category.id), 1)
        XCTAssertEqual(LibraryIndex(catalog: restored.catalog).sections.flatMap(\.occurrences).map(\.id),
                       LibraryIndex(catalog: catalog).sections.flatMap(\.occurrences).map(\.id))
    }

    private func bundledCatalog() throws -> Catalog {
        try Catalog.load(from: XCTUnwrap(Bundle.main.url(forResource: "catalog", withExtension: "json")))
    }

    /// Nonreligious fixtures deliberately interleave hierarchy nodes and record order.
    private func fixtureCatalog() -> Catalog {
        Catalog(schemaVersion: 1, categories: [
            DhikrCategory(id: "topic", title: "Topic fixture", entryIDs: []),
            DhikrCategory(id: "leaf-b", title: "Second leaf", parentID: "topic", entryIDs: ["shared", "exclusive"]),
            DhikrCategory(id: "category-141", title: "Evening fixture", entryIDs: ["evening"]),
            DhikrCategory(id: "branch", title: "Nested container", parentID: "topic", entryIDs: []),
            DhikrCategory(id: "leaf-a", title: "First leaf", parentID: "branch", entryIDs: ["tail", "shared"]),
            DhikrCategory(id: "category-137", title: "Morning fixture", entryIDs: ["morning"]),
            DhikrCategory(id: "other", title: "Other fixture", entryIDs: ["other-entry"]),
            DhikrCategory(id: "empty", title: "Empty fixture", entryIDs: [])
        ], entries: [
            DhikrEntry(id: "tail", categoryIDs: ["leaf-a"], title: "Tail fixture", text: "Test text A"),
            DhikrEntry(id: "morning", categoryIDs: ["category-137"], title: "Morning fixture", text: "Test text B"),
            DhikrEntry(id: "exclusive", categoryIDs: ["leaf-b"], title: "Exclusive fixture", text: "Test text C"),
            DhikrEntry(id: "shared", categoryIDs: ["leaf-a", "leaf-b"], title: "Shared fixture", text: "Test text D", targetCount: 3),
            DhikrEntry(id: "evening", categoryIDs: ["category-141"], title: "Evening fixture", text: "Test text E"),
            DhikrEntry(id: "other-entry", categoryIDs: ["other"], title: "Other fixture", text: "Test text F")
        ])
    }
}

extension AppStoreTests {
    func testSplitLegacyJSONLoadsWithoutWritingOrDistributingOriginalProgress() throws {
        try withDailyResetFile { url in
            let catalog = try reviewedCatalog()
            let calendar = try dailyResetCalendar(timeZone: "UTC")
            let legacy = try splitStateLegacyFixture(catalog: catalog, calendar: calendar)
            let bytes = try splitStateWriteOldJSON(legacy, to: url)
            let decoded = try JSONDecoder().decode(UserState.self, from: bytes)
            XCTAssertTrue(decoded.splitFavoriteExclusions.isEmpty)
            XCTAssertEqual(decoded, legacy)

            let store = AppStore(catalog: catalog, persistenceURL: url,
                                 now: { self.fixedDate }, calendar: { calendar })
            XCTAssertNil(store.storageError)
            XCTAssertEqual(store.state, legacy)
            var expectedFavorites: Set<String> = []
            for parentID in ["zekr-493", "zekr-494"] {
                let records = try splitStateRecords(catalog: catalog, parentID: parentID)
                expectedFavorites.formUnion([records.triad.id, records.tahlil.id])
                XCTAssertEqual(store.count(for: records.parent, categoryID: records.categoryID),
                               legacy.counts["\(records.categoryID)::\(parentID)"])
                XCTAssertEqual(store.count(for: records.parent), legacy.counts[parentID])
                for child in [records.triad, records.tahlil] {
                    XCTAssertEqual(store.count(for: child, categoryID: records.categoryID), 0)
                    XCTAssertEqual(store.count(for: child), 0)
                    XCTAssertTrue(store.isFavorite(child))
                }
                XCTAssertTrue(store.isFavorite(records.parent))
                XCTAssertEqual(store.readingAnchor(for: records.categoryID), records.triad.id)
                XCTAssertNotNil(store.legacySplitProgress(for: records.triad, categoryID: records.categoryID))
            }
            XCTAssertEqual(Set(store.favoriteEntries.map(\.id)), expectedFavorites)
            XCTAssertTrue(store.favoriteEntries.allSatisfy { $0.splitComponentRole != nil })
            XCTAssertEqual(store.state, legacy, "Effective favorites and anchors must be lazy projections.")
            XCTAssertEqual(try Data(contentsOf: url), bytes,
                           "Loading old JSON and reading projected state must not rewrite it.")
        }
    }

    func testSplitChildCountersResetAndPersistIndependentlyOfBothLegacyKeys() throws {
        let catalog = try reviewedCatalog()
        let calendar = try dailyResetCalendar(timeZone: "UTC")
        for parentID in ["zekr-493", "zekr-494"] {
            try withDailyResetFile { url in
                let records = try splitStateRecords(catalog: catalog, parentID: parentID)
                let other = try splitStateRecords(catalog: catalog,
                                                  parentID: parentID == "zekr-493" ? "zekr-494" : "zekr-493")
                let legacy = try splitStateLegacyFixture(catalog: catalog, calendar: calendar)
                _ = try splitStateWriteOldJSON(legacy, to: url)
                let store = AppStore(catalog: catalog, persistenceURL: url,
                                     now: { self.fixedDate }, calendar: { calendar })
                XCTAssertEqual(store.increment(records.triad, categoryID: records.categoryID), .increment)
                XCTAssertEqual(store.increment(records.triad, categoryID: records.categoryID), .increment)
                XCTAssertEqual(store.increment(records.tahlil, categoryID: records.categoryID), .increment)
                XCTAssertEqual(store.increment(other.triad, categoryID: other.categoryID), .increment)
                var expectedCounts = legacy.counts
                expectedCounts["\(records.categoryID)::\(records.triad.id)"] = 2
                expectedCounts["\(records.categoryID)::\(records.tahlil.id)"] = 1
                expectedCounts["\(other.categoryID)::\(other.triad.id)"] = 1
                XCTAssertEqual(store.state.counts, expectedCounts)
                XCTAssertEqual(store.count(for: records.triad), 0, "Scoped taps must not create a bare child count.")
                var expectedTotals = legacy.dailyTotals
                let stamp = try XCTUnwrap(legacy.adhkarDayStamp)
                expectedTotals[stamp, default: 0] += 4
                XCTAssertEqual(store.state.dailyTotals, expectedTotals)

                store.reset(records.triad, categoryID: records.categoryID)
                expectedCounts["\(records.categoryID)::\(records.triad.id)"] = 0
                XCTAssertEqual(store.state.counts, expectedCounts)
                XCTAssertEqual(store.state.dailyTotals, expectedTotals, "Reset must not rewrite activity history.")
                XCTAssertEqual(store.state.favorites, legacy.favorites)
                XCTAssertTrue(store.state.splitFavoriteExclusions.isEmpty)
                let saved = try Data(contentsOf: url)
                let restored = AppStore(catalog: catalog, persistenceURL: url,
                                        now: { self.fixedDate }, calendar: { calendar })
                XCTAssertEqual(restored.state, store.state)
                XCTAssertEqual(restored.count(for: records.tahlil, categoryID: records.categoryID), 1)
                XCTAssertEqual(restored.count(for: other.triad, categoryID: other.categoryID), 1)
                XCTAssertEqual(try Data(contentsOf: url), saved)
            }
        }
    }

    func testSplitInheritedFavoriteExclusionPersistsWithoutResurrectionAcrossParentToggles() throws {
        let catalog = try reviewedCatalog()
        let calendar = try dailyResetCalendar(timeZone: "UTC")
        for parentID in ["zekr-493", "zekr-494"] {
            try withDailyResetFile { url in
                let records = try splitStateRecords(catalog: catalog, parentID: parentID)
                let legacy = try splitStateLegacyFixture(catalog: catalog, calendar: calendar)
                _ = try splitStateWriteOldJSON(legacy, to: url)
                var store = AppStore(catalog: catalog, persistenceURL: url,
                                     now: { self.fixedDate }, calendar: { calendar })
                store.toggleFavorite(records.triad)
                XCTAssertFalse(store.isFavorite(records.triad))
                XCTAssertTrue(store.isFavorite(records.tahlil))
                XCTAssertTrue(store.state.favorites.contains(parentID))
                XCTAssertFalse(store.state.favorites.contains(records.triad.id))
                XCTAssertEqual(store.state.splitFavoriteExclusions, Set([records.triad.id]))
                XCTAssertFalse(store.favoriteEntries.contains { $0.id == records.triad.id || $0.id == parentID })
                let saved = try Data(contentsOf: url)
                store = AppStore(catalog: catalog, persistenceURL: url,
                                 now: { self.fixedDate }, calendar: { calendar })
                XCTAssertFalse(store.isFavorite(records.triad))
                XCTAssertTrue(store.isFavorite(records.tahlil))
                XCTAssertEqual(try Data(contentsOf: url), saved)

                store.toggleFavorite(records.parent)
                XCTAssertFalse(store.isFavorite(records.parent))
                XCTAssertFalse(store.isFavorite(records.triad))
                XCTAssertFalse(store.isFavorite(records.tahlil))
                store.toggleFavorite(records.parent)
                XCTAssertTrue(store.isFavorite(records.parent))
                XCTAssertFalse(store.isFavorite(records.triad), "Re-favoriting the old parent must honor the child's opt-out.")
                XCTAssertTrue(store.isFavorite(records.tahlil))
                XCTAssertEqual(store.state.splitFavoriteExclusions, Set([records.triad.id]))
                store = AppStore(catalog: catalog, persistenceURL: url,
                                 now: { self.fixedDate }, calendar: { calendar })
                XCTAssertFalse(store.isFavorite(records.triad))
                XCTAssertTrue(store.isFavorite(records.tahlil))

                store.toggleFavorite(records.triad)
                XCTAssertTrue(store.isFavorite(records.triad))
                XCTAssertTrue(store.state.favorites.contains(records.triad.id))
                XCTAssertTrue(store.state.splitFavoriteExclusions.isEmpty)
                store.toggleFavorite(records.parent)
                XCTAssertTrue(store.isFavorite(records.triad), "An explicit child favorite survives removing the parent favorite.")
                XCTAssertFalse(store.isFavorite(records.tahlil))
                store = AppStore(catalog: catalog, persistenceURL: url,
                                 now: { self.fixedDate }, calendar: { calendar })
                XCTAssertTrue(store.isFavorite(records.triad))
                XCTAssertFalse(store.isFavorite(records.tahlil))
                store.toggleFavorite(records.triad)
                let finalState = store.state
                store = AppStore(catalog: catalog, persistenceURL: url,
                                 now: { self.fixedDate }, calendar: { calendar })
                XCTAssertFalse(store.isFavorite(records.triad))
                XCTAssertFalse(store.state.favorites.contains(records.triad.id))
                XCTAssertEqual(store.state, finalState)
                XCTAssertEqual(store.state.counts, legacy.counts)
                XCTAssertEqual(store.state.dailyTotals, legacy.dailyTotals)
                XCTAssertEqual(store.state.readingAnchors, legacy.readingAnchors)
            }
        }
    }

    func testSplitNextDayResetsCountsButPreservesFavoritesExclusionsAndHistoricalTotals() throws {
        try withDailyResetFile { url in
            let catalog = try reviewedCatalog()
            let calendar = try dailyResetCalendar(timeZone: "UTC")
            let morning = try splitStateRecords(catalog: catalog, parentID: "zekr-493")
            let evening = try splitStateRecords(catalog: catalog, parentID: "zekr-494")
            var previous = try splitStateLegacyFixture(catalog: catalog, calendar: calendar)
            previous.counts["\(morning.categoryID)::\(morning.triad.id)"] = 23
            previous.counts["\(evening.categoryID)::\(evening.tahlil.id)"] = 17
            previous.favorites.insert(evening.tahlil.id)
            previous.splitFavoriteExclusions.insert(morning.triad.id)
            try JSONEncoder().encode(previous).write(to: url, options: .atomic)
            let tomorrow = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: fixedDate))
            let restored = AppStore(catalog: catalog, persistenceURL: url,
                                    now: { tomorrow }, calendar: { calendar })
            var expected = previous
            expected.counts = [:]
            expected.adhkarDayStamp = try XCTUnwrap(restored.state.adhkarDayStamp)
            XCTAssertNotEqual(expected.adhkarDayStamp, previous.adhkarDayStamp)
            XCTAssertEqual(restored.state, expected)
            XCTAssertEqual(restored.count(for: morning.parent, categoryID: morning.categoryID), 0)
            XCTAssertEqual(restored.count(for: morning.parent), 0)
            XCTAssertEqual(restored.count(for: morning.triad, categoryID: morning.categoryID), 0)
            XCTAssertEqual(restored.count(for: evening.tahlil, categoryID: evening.categoryID), 0)
            XCTAssertFalse(restored.isFavorite(morning.triad))
            XCTAssertTrue(restored.isFavorite(morning.tahlil))
            XCTAssertTrue(restored.isFavorite(evening.tahlil))
            XCTAssertNil(restored.legacySplitProgress(for: morning.triad, categoryID: morning.categoryID))
            XCTAssertEqual(try JSONDecoder().decode(UserState.self, from: Data(contentsOf: url)), expected)
            let bytes = try Data(contentsOf: url)
            let reopened = AppStore(catalog: catalog, persistenceURL: url,
                                   now: { tomorrow }, calendar: { calendar })
            XCTAssertEqual(reopened.state, expected)
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }

    func testSplitLegacyProgressReportsScopedAndBareValuesSeparatelyOnlyOnItsTriad() throws {
        let catalog = try reviewedCatalog()
        let calendar = try dailyResetCalendar(timeZone: "UTC")
        for parentID in ["zekr-493", "zekr-494"] {
            for (scoped, bare) in [(37, 11), (37, 0), (0, 11), (0, 0)] {
                try withDailyResetFile { url in
                    let records = try splitStateRecords(catalog: catalog, parentID: parentID)
                    var legacy = try splitStateLegacyFixture(catalog: catalog, calendar: calendar)
                    legacy.counts["\(records.categoryID)::\(parentID)"] = scoped
                    legacy.counts[parentID] = bare
                    let bytes = try splitStateWriteOldJSON(legacy, to: url)
                    let store = AppStore(catalog: catalog, persistenceURL: url,
                                         now: { self.fixedDate }, calendar: { calendar })
                    let report = store.legacySplitProgress(for: records.triad, categoryID: records.categoryID)
                    if scoped == 0 && bare == 0 {
                        XCTAssertNil(report)
                    } else {
                        let value = try XCTUnwrap(report)
                        XCTAssertEqual(value.parentID, parentID)
                        XCTAssertEqual(value.categoryCount, scoped)
                        XCTAssertEqual(value.unscopedCount, bare)
                    }
                    XCTAssertNil(store.legacySplitProgress(for: records.tahlil, categoryID: records.categoryID))
                    XCTAssertNil(store.legacySplitProgress(for: records.parent, categoryID: records.categoryID))
                    XCTAssertNil(store.legacySplitProgress(for: records.triad,
                                                          categoryID: records.categoryID == "category-137" ? "category-141" : "category-137"))
                    XCTAssertEqual(store.count(for: records.triad, categoryID: records.categoryID), 0)
                    XCTAssertEqual(store.count(for: records.tahlil, categoryID: records.categoryID), 0)
                    XCTAssertEqual(store.state, legacy)
                    XCTAssertEqual(try Data(contentsOf: url), bytes)
                }
            }
        }
    }

    private func splitStateRecords(catalog: Catalog, parentID: String) throws
        -> (parent: DhikrEntry, triad: DhikrEntry, tahlil: DhikrEntry, categoryID: String) {
        let parent = try XCTUnwrap(catalog.entries.first { $0.id == parentID })
        let triad = try XCTUnwrap(catalog.availableEntries.first { $0.id == "\(parentID)-triad" })
        let tahlil = try XCTUnwrap(catalog.availableEntries.first { $0.id == "\(parentID)-tahlil" })
        return (parent, triad, tahlil, try XCTUnwrap(parent.categoryIDs.first))
    }

    private func splitStateLegacyFixture(catalog: Catalog, calendar: Calendar) throws -> UserState {
        var state = AppStore(catalog: catalog, now: { self.fixedDate }, calendar: { calendar }).state
        state.selectedCategoryID = "category-137"
        state.readingAnchors = ["category-137": "zekr-493", "category-141": "zekr-494"]
        state.counts = ["category-137::zekr-493": 37, "zekr-493": 11,
                        "category-141::zekr-494": 29, "zekr-494": 7]
        state.favorites = ["zekr-493", "zekr-494"]
        state.dailyTotals = [try XCTUnwrap(state.adhkarDayStamp): 211, "2000-01-01": 19]
        state.tasbihCount = 43
        state.tasbihGoal = UserState.unlimitedTasbihGoal
        state.language = .fr
        return state
    }

    @discardableResult
    private func splitStateWriteOldJSON(_ state: UserState, to url: URL) throws -> Data {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(state)) as? [String: Any])
        object.removeValue(forKey: "splitFavoriteExclusions")
        let bytes = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try bytes.write(to: url, options: .atomic)
        return bytes
    }
}
