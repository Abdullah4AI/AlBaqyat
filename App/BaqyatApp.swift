import SwiftUI
import UIKit

@main
struct BaqyatApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store: AppStore
    @State private var dayScheduleRevision = 0

    init() {
        let args = ProcessInfo.processInfo.arguments
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Baqyat", isDirectory: true)
        let stateURL = directory.appendingPathComponent(args.contains("-ui-testing") ? "ui-testing.json" : "progress.json")
        if args.contains("-ui-testing") && args.contains("-reset-state") {
            try? FileManager.default.removeItem(at: stateURL)
        }
        do {
            guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json") else {
                throw Catalog.CatalogError.invalidStructure
            }
            _store = State(initialValue: AppStore(catalog: try Catalog.load(from: url), persistenceURL: stateURL))
        } catch {
            _store = State(initialValue: AppStore(catalog: .empty, persistenceURL: stateURL,
                                                contentError: "تعذّر تحميل الأذكار. يرجى إعادة فتح التطبيق."))
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environment(store)
                .environment(\.locale, store.language.locale)
                .environment(\.layoutDirection, store.language.isArabic ? .rightToLeft : .leftToRight)
                .preferredColorScheme(store.appearance == .system ? nil : (store.appearance == .dark ? .dark : .light))
                .tint(BaqyatTheme.accent)
                .task(id: DayScheduleID(isActive: scenePhase == .active, revision: dayScheduleRevision)) {
                    guard scenePhase == .active else { return }
                    store.refreshAdhkarDayIfNeeded()
                    while !Task.isCancelled {
                        guard let boundary = store.nextAdhkarDayBoundary else { return }
                        do {
                            try await Task.sleep(for: .seconds(max(boundary.timeIntervalSinceNow, 0.05)))
                        } catch { return }
                        guard !Task.isCancelled else { return }
                        store.refreshAdhkarDayIfNeeded()
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification).receive(on: RunLoop.main)) { _ in
                    refreshDaySchedule()
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange).receive(on: RunLoop.main)) { _ in
                    refreshDaySchedule()
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
                    refreshDaySchedule()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification).receive(on: RunLoop.main)) { _ in
                    refreshDaySchedule()
                }
        }
    }

    private func refreshDaySchedule() {
        store.refreshAdhkarDayIfNeeded()
        dayScheduleRevision += 1
    }

    private struct DayScheduleID: Hashable {
        let isActive: Bool
        let revision: Int
    }
}
