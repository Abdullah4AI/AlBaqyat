import SwiftUI

struct AppRootView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            LibraryView()
                .tabItem { Label(store.language.text("الأذكار", "Adhkar", "Invocations"), systemImage: "book.closed") }
                .accessibilityIdentifier("libraryTab")
                .tag(0)
            NavigationStack { TasbihView() }
                .tabItem { Label(store.language.text("السبحة", "Tasbih", "Chapelet"), systemImage: "circle.dotted.circle") }
                .tag(1)
            NavigationStack { ProgressViewScreen() }
                .tabItem { Label(store.language.text("الإنجازات", "Progress", "Progrès"), systemImage: "chart.bar.xaxis") }
                .tag(2)
            NavigationStack { SettingsView() }
                .tabItem { Label(store.language.text("الإعدادات", "Settings", "Réglages"), systemImage: "slider.horizontal.3") }
                .tag(3)
        }
        // Recreate the native tab bar when switching writing direction. Retain
        // selection outside that identity so its labels never stay mirrored.
        .id(store.language.isArabic)
        .safeAreaInset(edge: .bottom) {
            if let error = store.localizedStorageError {
                Text(error).font(.footnote).padding().background(.regularMaterial)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }
}
