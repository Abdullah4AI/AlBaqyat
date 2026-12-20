import SwiftUI

/// A record can belong to different occasions. Keep its category in every route
/// and identity so browsing never merges the counters of those occurrences.
struct LibraryOccurrence: Identifiable {
    let category: DhikrCategory
    let entry: DhikrEntry
    var id: String { "\(category.id)_\(entry.id)" }
}

struct LibrarySection: Identifiable {
    let category: DhikrCategory
    let occurrences: [LibraryOccurrence]
    var id: String { category.id }
}

struct LibraryIndex {
    let sections: [LibrarySection]

    init(catalog: Catalog) {
        let children = Dictionary(grouping: catalog.categories, by: { $0.parentID ?? "root" })
        let records = Dictionary(uniqueKeysWithValues: catalog.categories.map {
            ($0.id, catalog.entries(in: $0.id))
        })
        func occurrences(_ category: DhikrCategory, visited: Set<String> = []) -> [LibraryOccurrence] {
            guard !visited.contains(category.id) else { return [] }
            let own = (records[category.id] ?? []).map { LibraryOccurrence(category: category, entry: $0) }
            return own + (children[category.id] ?? []).flatMap {
                occurrences($0, visited: visited.union([category.id]))
            }
        }
        let roots = children["root"] ?? []
        let dailyIDs = ["category-137", "category-141"]
        let ordered = dailyIDs.compactMap { id in roots.first { $0.id == id } }
            + roots.filter { !dailyIDs.contains($0.id) }
        sections = ordered.compactMap { category in
            let items = occurrences(category)
            return items.isEmpty ? nil : LibrarySection(category: category, occurrences: items)
        }
    }
}

private enum LibraryRoute: Hashable {
    case category(String)
    case reader(String)
}

struct LibraryView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var query = ""
    @State private var favoritesOnly = false
    @State private var path: [LibraryRoute] = []
    @State private var index: LibraryIndex?
    @State private var originalEntry: DhikrEntry?
    @FocusState private var searchFocused: Bool

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geometry in
                let usesGrid = geometry.size.width >= 700 && !dynamicTypeSize.isAccessibilitySize
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 28) {
                        searchControls.padding(.horizontal, 20)
                        if let error = store.contentError {
                            ContentUnavailableView(store.language.text("تعذّر تحميل المحتوى", "Content unavailable", "Contenu indisponible"),
                                                   systemImage: "exclamationmark.triangle", description: Text(error))
                        } else if !query.isEmpty || favoritesOnly {
                            searchResults(usesGrid: usesGrid).padding(.horizontal, 20)
                        } else if let index {
                            ForEach(index.sections) { section in
                                LibrarySectionView(section: section, width: geometry.size.width,
                                                   usesGrid: usesGrid,
                                                   viewAll: { showCategory(section.id) },
                                                   open: openOccurrence)
                            }
                        } else {
                            ProgressView().frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.top, 12).padding(.bottom, 28)
                    .frame(maxWidth: 1320).frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier("libraryScrollView")
                .scrollDismissesKeyboard(.interactively)
            }
            .background(BaqyatTheme.background)
            .navigationTitle(store.language.appDisplayName)
            .navigationDestination(for: LibraryRoute.self) { route in
                switch route {
                case .category(let id):
                    if let section = index?.sections.first(where: { $0.id == id }) {
                        CategoryCollectionView(section: section, open: openOccurrence, resume: openSavedCategory)
                    }
                case .reader(let id):
                    if let category = store.catalog.category(id: id) {
                        ReaderView(category: category).id(category.id)
                    }
                }
            }
        }
        .task {
            // The immutable corpus is indexed once, not on every count update.
            if index == nil { index = LibraryIndex(catalog: store.catalog) }
        }
        .sheet(item: $originalEntry) { entry in OriginalDhikrView(entry: entry) }
    }

    private var searchControls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField(store.language.text("ابحث في الأذكار", "Search remembrances", "Rechercher une invocation"), text: $query)
                    .focused($searchFocused)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .submitLabel(.search).onSubmit { searchFocused = false }
                    .accessibilityIdentifier("catalogSearchField")
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .accessibilityLabel(store.language.text("مسح البحث", "Clear search", "Effacer la recherche"))
                }
            }
            .frame(minHeight: 44).padding(.horizontal, 16).padding(.vertical, 8)
            .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 18))
            Toggle(isOn: $favoritesOnly) {
                Label(store.language.text("المفضلة", "Favorites", "Favoris"), systemImage: "bookmark")
            }
            .accessibilityIdentifier("favoritesFilter")
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private var filteredEntries: [DhikrEntry] {
        let entries = query.isEmpty ? store.catalog.availableEntries : store.catalog.search(query)
        return favoritesOnly ? entries.filter { store.isFavorite($0) } : entries
    }

    private func searchResults(usesGrid: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(store.language.text("النتائج · \(filteredEntries.count.formatted(.number.locale(store.language.locale)))", "Results · \(filteredEntries.count.formatted(.number.locale(store.language.locale)))", "Résultats · \(filteredEntries.count.formatted(.number.locale(store.language.locale)))"))
                .font(.headline).accessibilityAddTraits(.isHeader)
            if filteredEntries.isEmpty {
                ContentUnavailableView(store.language.text("لا توجد نتائج", "No results", "Aucun résultat"), systemImage: "magnifyingglass")
            }
            LazyVGrid(columns: usesGrid ? [GridItem(.adaptive(minimum: 280), spacing: 16)] : [GridItem(.flexible())], spacing: 16) {
                ForEach(filteredEntries) { entry in
                    Button { openEntry(entry) } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(entry.title).font(.headline).environment(\.layoutDirection, .rightToLeft)
                            Text(entry.translatedText(for: store.language.code) ?? entry.readingText)
                                .font(.body).foregroundStyle(.secondary).lineLimit(3)
                                .environment(\.layoutDirection, entry.translatedText(for: store.language.code) == nil ? .rightToLeft : .leftToRight)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(20)
                        .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 22))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("searchResult_\(entry.id)")
                }
            }
        }
    }

    private func showCategory(_ id: String) {
        searchFocused = false
        let route = LibraryRoute.category(id)
        guard path.last != route else { return }
        path.append(route)
    }

    private func openOccurrence(_ occurrence: LibraryOccurrence) {
        searchFocused = false
        store.setReadingAnchor(occurrence.entry.id, for: occurrence.category.id)
        openSavedCategory(occurrence.category.id)
    }

    private func openSavedCategory(_ categoryID: String) {
        store.selectedCategoryID = categoryID
        let route = LibraryRoute.reader(categoryID)
        guard path.last != route else { return }
        path.append(route)
    }

    private func openEntry(_ entry: DhikrEntry) {
        searchFocused = false
        guard let category = store.catalog.firstVisibleCategory(for: entry) else {
            originalEntry = entry
            return
        }
        openOccurrence(LibraryOccurrence(category: category, entry: entry))
    }
}

private struct LibrarySectionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let section: LibrarySection
    let width: CGFloat
    let usesGrid: Bool
    let viewAll: () -> Void
    let open: (LibraryOccurrence) -> Void

    private var preview: [LibraryOccurrence] {
        // A single complete grid row avoids an orphan card on a second row.
        let count = usesGrid ? max(2, min(4, Int((min(width, 1320) - 24) / 276))) : 4
        return Array(section.occurrences.prefix(count))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    title
                    Spacer(minLength: 0)
                    allButton
                }
                VStack(alignment: .leading, spacing: 4) { title; allButton }
            }
            .padding(.horizontal, 20)
            if usesGrid {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], spacing: 16) {
                    ForEach(preview) { item in card(item) }
                }
                .padding(.horizontal, 20)
                .accessibilityIdentifier("categoryGrid_\(section.id)")
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(preview) { item in
                            card(item).frame(width: max(220, min(width - 72, 360)))
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.vertical, 1)
                }
                .contentMargins(.horizontal, 20, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .accessibilityIdentifier("categoryCarousel_\(section.id)")
            }
        }
    }

    private var title: some View {
        Text(section.category.title(for: store.language.code))
            .font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var allButton: some View {
        Button(action: viewAll) {
            HStack(spacing: 6) {
                Text(store.language.text("عرض الكل", "View All", "Tout voir"))
                Image(systemName: "arrow.forward").accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
            .fixedSize(horizontal: true, vertical: false).frame(minHeight: 44)
        }
        .foregroundStyle(BaqyatTheme.accent)
        .accessibilityLabel(store.language.text("عرض الكل", "View All", "Tout voir") + ": " + section.category.title(for: store.language.code))
        .accessibilityIdentifier("category_\(section.id)")
    }

    private func card(_ item: LibraryOccurrence) -> some View {
        DhikrPreviewCard(occurrence: item, open: { open(item) })
    }
}

private struct CategoryCollectionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let section: LibrarySection
    let open: (LibraryOccurrence) -> Void
    let resume: (String) -> Void

    private var savedCategoryID: String? {
        guard let categoryID = store.selectedCategoryID,
              let anchor = store.readingAnchor(for: categoryID),
              section.occurrences.contains(where: { $0.category.id == categoryID && $0.entry.id == anchor }) else { return nil }
        return categoryID
    }

    var body: some View {
        GeometryReader { geometry in
            let usesGrid = geometry.size.width >= 700 && !dynamicTypeSize.isAccessibilitySize
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let savedCategoryID {
                        Button { resume(savedCategoryID) } label: {
                            Label(store.language.text("متابعة القراءة", "Continue reading", "Continuer la lecture"), systemImage: "book")
                                .font(.headline).frame(minHeight: 44)
                        }
                        .foregroundStyle(BaqyatTheme.accent)
                        .accessibilityIdentifier("resumeReading_\(section.id)")
                    }
                    LazyVGrid(columns: usesGrid ? [GridItem(.adaptive(minimum: 280), spacing: 20)] : [GridItem(.flexible())], spacing: 20) {
                        ForEach(section.occurrences) { item in
                            DhikrPreviewCard(occurrence: item, open: { open(item) })
                        }
                    }
                }
                .padding(20).frame(maxWidth: 1320).frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("categoryCollection_\(section.id)")
        }
        .background(BaqyatTheme.background)
        .navigationTitle(section.category.title(for: store.language.code))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct DhikrPreviewCard: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let occurrence: LibraryOccurrence
    let open: () -> Void

    private var previewText: String {
        if let translated = occurrence.entry.translatedText(for: store.language.code) { return translated }
        return store.showDiacritics ? occurrence.entry.readingText : occurrence.entry.readingText.withoutDiacritics
    }
    private var translated: Bool { occurrence.entry.translatedText(for: store.language.code) != nil }
    private var count: Int { store.count(for: occurrence.entry, categoryID: occurrence.category.id) }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: BaqyatTheme.icon(for: occurrence.category.title))
                        .foregroundStyle(BaqyatTheme.accent).accessibilityHidden(true)
                    Text(occurrence.category.title(for: store.language.code))
                        .font(.headline).lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if store.isFavorite(occurrence.entry) {
                        Image(systemName: "bookmark.fill").foregroundStyle(BaqyatTheme.accent).accessibilityHidden(true)
                    }
                }
                Text(previewText)
                    .font(.body).lineSpacing(4)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 5 : 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, translated ? .leftToRight : .rightToLeft)
                Spacer(minLength: 0)
                HStack(spacing: 12) {
                    if let target = occurrence.entry.targetCount {
                        Text("\(count.formatted(.number.locale(store.language.locale))) / \(target.formatted(.number.locale(store.language.locale)))")
                            .font(.subheadline.weight(.medium)).monospacedDigit()
                    } else {
                        Image(systemName: "book.pages").accessibilityHidden(true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.forward").accessibilityHidden(true)
                }
                .foregroundStyle(BaqyatTheme.accent)
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: dynamicTypeSize.isAccessibilitySize ? 0 : 218, alignment: .topLeading)
            .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 24))
            .overlay { RoundedRectangle(cornerRadius: 24).stroke(BaqyatTheme.highlightedBorder, lineWidth: 0.5) }
            .contentShape(RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("entryCard_\(occurrence.id)")
        .accessibilityHint(store.language.text("فتح الذكر", "Open remembrance", "Ouvrir l’invocation"))
    }
}
