import XCTest
@testable import Baqyat

@MainActor
final class LanguagePreferenceTests: XCTestCase {
    func testLanguageChangesPersistWithoutLosingProgress() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("BaqyatLanguageTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("progress.json")
        let store = AppStore(catalog: .empty, persistenceURL: url)
        XCTAssertEqual(store.language, .ar)
        store.incrementTasbih()
        store.textSize = 35
        store.language = .en

        let englishSession = AppStore(catalog: .empty, persistenceURL: url)
        XCTAssertEqual(englishSession.language, .en)
        XCTAssertEqual(englishSession.state.tasbihCount, 1)
        XCTAssertEqual(englishSession.textSize, 35)
        englishSession.language = .fr

        let frenchSession = AppStore(catalog: .empty, persistenceURL: url)
        XCTAssertEqual(frenchSession.language, .fr)
        XCTAssertEqual(frenchSession.state.tasbihCount, 1)
        XCTAssertEqual(frenchSession.totalCount, 1)
        XCTAssertNil(frenchSession.storageError)
    }

    func testOlderSavedStateDefaultsToArabicAndPreservesProgress() throws {
        var previousState = UserState()
        previousState.tasbihCount = 42
        previousState.tasbihGoal = 100
        previousState.favorites = ["existing-entry"]
        previousState.counts = ["existing-category::existing-entry": 3]
        previousState.appearance = .dark
        previousState.textSize = 36
        previousState.language = .fr

        let encoded = try JSONEncoder().encode(previousState)
        var legacyObject = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        legacyObject.removeValue(forKey: "language")
        let legacyData = try JSONSerialization.data(withJSONObject: legacyObject)
        let restored = try JSONDecoder().decode(UserState.self, from: legacyData)

        XCTAssertEqual(restored.language, .ar)
        previousState.language = .ar
        XCTAssertEqual(restored, previousState, "Adding a language preference must preserve previously saved user state.")
    }
}
