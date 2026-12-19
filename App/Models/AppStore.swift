import Foundation
import Observation

@MainActor
@Observable
final class AppStore {
    let catalog: Catalog
    private(set) var state: UserState
    private(set) var storageError: String?
    let contentError: String?
    @ObservationIgnored private let persistenceURL: URL?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private var persistenceBlocked = false

    init(catalog: Catalog, persistenceURL: URL? = nil, contentError: String? = nil,
         now: @escaping () -> Date = Date.init,
         calendar: @escaping () -> Calendar = { .autoupdatingCurrent }) {
        self.catalog = catalog
        self.persistenceURL = persistenceURL
        self.contentError = contentError
        self.now = now
        self.calendar = calendar
        state = UserState()
        if let persistenceURL, FileManager.default.fileExists(atPath: persistenceURL.path) {
            do {
                state = try JSONDecoder().decode(UserState.self, from: Data(contentsOf: persistenceURL))
            } catch {
                persistenceBlocked = true
                storageError = "تعذّر قراءة التقدم المحفوظ. احتفظنا بالملف السابق؛ التقدم في هذه الجلسة مؤقت."
            }
        }
        if let id = state.selectedCategoryID, catalog.category(id: id) == nil {
            state.selectedCategoryID = nil
        }
        refreshAdhkarDayIfNeeded()
    }

    var selectedCategoryID: String? {
        get { state.selectedCategoryID }
        set { state.selectedCategoryID = newValue; save() }
    }

    var language: AppLanguage {
        get { state.language }
        set { state.language = newValue; save() }
    }

    var localizedStorageError: String? {
        guard storageError != nil else { return nil }
        if persistenceBlocked {
            return language.text(
                "تعذّر قراءة التقدم المحفوظ. احتفظنا بالملف السابق؛ التقدم في هذه الجلسة مؤقت.",
                "Saved progress could not be read. The previous file has been preserved; progress in this session is temporary.",
                "Impossible de lire la progression enregistrée. Le fichier précédent est conservé ; la progression de cette session est temporaire."
            )
        }
        return language.text(
            "تعذّر حفظ التقدم على الجهاز. تأكد من توفر مساحة تخزين.",
            "Progress could not be saved on this device. Check the available storage space.",
            "Impossible d’enregistrer la progression sur cet appareil. Vérifiez l’espace de stockage disponible."
        )
    }

    var textSize: Double {
        get { state.textSize }
        set { state.textSize = min(max(newValue, 22), 44); save() }
    }

    var showDiacritics: Bool {
        get { state.showDiacritics }
        set { state.showDiacritics = newValue; save() }
    }

    var appearance: AppAppearance {
        get { state.appearance }
        set { state.appearance = newValue; save() }
    }

    var hapticsEnabled: Bool {
        get { state.hapticsEnabled }
        set { state.hapticsEnabled = newValue; save() }
    }

    var tasbihGoal: Int {
        get { state.tasbihGoal }
        set { guard UserState.tasbihGoalOptions.contains(newValue) else { return }; state.tasbihGoal = newValue; save() }
    }

    var tasbihCycleIsComplete: Bool {
        tasbihGoal > 0 && state.tasbihCount > 0 && state.tasbihCount % tasbihGoal == 0
    }

    var tasbihCycleProgress: Double? {
        guard tasbihGoal > 0 else { return nil }
        return tasbihCycleIsComplete ? 1 : Double(state.tasbihCount % tasbihGoal) / Double(tasbihGoal)
    }

    var totalCount: Int { state.dailyTotals.values.reduce(0, +) }
    var todayCount: Int { state.dailyTotals[dayKey(now()), default: 0] }
    func count(on date: Date) -> Int { state.dailyTotals[dayKey(date), default: 0] }
    var activeDays: Int { state.dailyTotals.values.filter { $0 > 0 }.count }
    var favoriteEntries: [DhikrEntry] { catalog.availableEntries.filter { isFavorite($0) } }

    func count(for entry: DhikrEntry, categoryID: String? = nil) -> Int {
        // Reads during SwiftUI rendering must not mutate observed state. A stale
        // day already reads as zero; lifecycle refreshes and actions persist it.
        guard state.adhkarDayStamp == dayKey(now()) else { return 0 }
        return state.counts[counterKey(entry, categoryID: categoryID), default: 0]
    }
    func isFavorite(_ entry: DhikrEntry) -> Bool {
        if state.favorites.contains(entry.id) { return true }
        guard let parentID = catalog.splitParentID(for: entry.id) else { return false }
        return state.favorites.contains(parentID) && !state.splitFavoriteExclusions.contains(entry.id)
    }

    struct LegacySplitProgress: Equatable {
        let parentID: String
        let categoryCount: Int
        let unscopedCount: Int
    }

    /// Report the two old keys once per group, without assigning either to a child.
    func legacySplitProgress(for entry: DhikrEntry, categoryID: String) -> LegacySplitProgress? {
        guard entry.splitComponentRole == .triad,
              let parentID = catalog.splitParentID(for: entry.id),
              let parent = catalog.entries.first(where: { $0.id == parentID }),
              entry.categoryIDs.contains(categoryID) else { return nil }
        let categoryCount = count(for: parent, categoryID: categoryID)
        let unscopedCount = count(for: parent)
        guard categoryCount > 0 || unscopedCount > 0 else { return nil }
        return LegacySplitProgress(parentID: parentID, categoryCount: categoryCount, unscopedCount: unscopedCount)
    }

    @discardableResult
    func increment(_ entry: DhikrEntry, categoryID: String? = nil) -> CounterFeedback? {
        let date = now()
        refreshAdhkarDayIfNeeded(at: date)
        let count = state.counts[counterKey(entry, categoryID: categoryID), default: 0]
        guard entry.targetCount == nil || count < entry.targetCount! else { return nil }
        state.counts[counterKey(entry, categoryID: categoryID)] = count + 1
        recordIncrement(on: date)
        return entry.targetCount == count + 1 ? .completion : .increment
    }

    func reset(_ entry: DhikrEntry, categoryID: String? = nil) {
        refreshAdhkarDayIfNeeded()
        state.counts[counterKey(entry, categoryID: categoryID)] = 0
        save()
    }

    func toggleFavorite(_ entry: DhikrEntry) {
        if let parentID = catalog.splitParentID(for: entry.id) {
            if isFavorite(entry) {
                state.favorites.remove(entry.id)
                if state.favorites.contains(parentID) { state.splitFavoriteExclusions.insert(entry.id) }
            } else {
                state.favorites.insert(entry.id)
                state.splitFavoriteExclusions.remove(entry.id)
            }
        } else if state.favorites.contains(entry.id) {
            state.favorites.remove(entry.id)
        } else {
            state.favorites.insert(entry.id)
        }
        save()
    }

    @discardableResult
    func incrementTasbih() -> CounterFeedback {
        let date = now()
        refreshAdhkarDayIfNeeded(at: date)
        state.tasbihCount += 1
        recordIncrement(on: date)
        return tasbihCycleIsComplete ? .completion : .increment
    }

    func resetTasbih() {
        state.tasbihCount = 0
        save()
    }

    func readingAnchor(for categoryID: String) -> String? {
        guard let saved = state.readingAnchors[categoryID] else { return nil }
        return catalog.presentedEntryID(for: saved, in: categoryID) ?? saved
    }

    func setReadingAnchor(_ id: String?, for categoryID: String) {
        guard let id, state.readingAnchors[categoryID] != id else { return }
        state.readingAnchors[categoryID] = id
        save()
    }

    func lastSevenDays(ending date: Date? = nil) -> [(date: Date, count: Int)] {
        let calendar = calendar()
        let endDate = date ?? now()
        return (-6...0).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: endDate) else { return nil }
            return (date, state.dailyTotals[dayKey(date), default: 0])
        }
    }

    /// The end of today's actual local calendar interval accounts for 23- and
    /// 25-hour days. Recompute after foreground, clock, or timezone changes.
    var nextAdhkarDayBoundary: Date? {
        calendar().dateInterval(of: .day, for: now())?.end
    }

    @discardableResult
    func refreshAdhkarDayIfNeeded() -> Bool {
        refreshAdhkarDayIfNeeded(at: now())
    }

    @discardableResult
    private func refreshAdhkarDayIfNeeded(at date: Date) -> Bool {
        let today = dayKey(date)
        guard state.adhkarDayStamp != today else { return false }
        // Existing versions did not record the counts' date. Preserve that
        // first known session, then apply daily resets from its adopted date.
        if state.adhkarDayStamp != nil { state.counts.removeAll() }
        state.adhkarDayStamp = today
        save()
        return true
    }

    private func recordIncrement(on date: Date) {
        state.dailyTotals[dayKey(date), default: 0] += 1
        save()
    }

    private func counterKey(_ entry: DhikrEntry, categoryID: String?) -> String {
        categoryID.map { "\($0)::\(entry.id)" } ?? entry.id
    }

    private func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        // Canonical date labels keep calendar-display preference changes from
        // resetting progress. The day itself always uses the device timezone.
        formatter.timeZone = calendar().timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func save() {
        guard let persistenceURL, !persistenceBlocked else { return }
        do {
            try FileManager.default.createDirectory(at: persistenceURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(state).write(to: persistenceURL, options: .atomic)
            storageError = nil
        } catch {
            storageError = "تعذّر حفظ التقدم على الجهاز. تأكد من توفر مساحة تخزين."
        }
    }
}
