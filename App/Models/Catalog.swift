import Foundation

struct DhikrCategory: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let parentID: String?
    let entryIDs: [String]?
    let translations: [String: String]?

    init(id: String, title: String, parentID: String? = nil, entryIDs: [String]? = nil,
         translations: [String: String]? = nil) {
        self.id = id
        self.title = title
        self.parentID = parentID
        self.entryIDs = entryIDs
        self.translations = translations
    }

    func title(for languageCode: String) -> String {
        guard let translated = translations?[languageCode.catalogLanguageCode],
              !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return title
        }
        return translated
    }
}

struct DhikrEntry: Codable, Hashable, Identifiable {
    let id: String
    let categoryIDs: [String]
    let title: String
    let text: String
    let source: String?
    let targetCount: Int?
    let notes: String?
    let recitationText: String?
    let translations: [String: String]?

    enum SplitComponentRole: String {
        case triad, tahlil
    }

    var splitComponentRole: SplitComponentRole? { Catalog.splitRole(for: id) }

    var readingText: String {
        if let recitationText, !recitationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return recitationText
        }
        return text
    }

    init(id: String, categoryIDs: [String], title: String, text: String, source: String? = nil,
         targetCount: Int? = nil, notes: String? = nil, recitationText: String? = nil,
         translations: [String: String]? = nil) {
        self.id = id; self.categoryIDs = categoryIDs; self.title = title; self.text = text
        self.source = source; self.targetCount = targetCount; self.notes = notes
        self.recitationText = recitationText
        self.translations = translations
    }

    /// The full publisher-authored translation, separate from the Arabic recitation.
    /// Missing translations stay absent instead of silently substituting Arabic.
    func translatedText(for languageCode: String) -> String? {
        let code = languageCode.catalogLanguageCode
        guard code != "ar", let translated = translations?[code],
              !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return translated
    }

    var sharingText: String {
        [title, readingText, source].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }
}

struct Catalog: Codable {
    let schemaVersion: Int
    let categories: [DhikrCategory]
    let entries: [DhikrEntry]

    static let empty = Catalog(schemaVersion: 1, categories: [], entries: [])

    static func load(from url: URL) throws -> Catalog {
        let result = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: url))
        try result.validate()
        return result
    }

    func validate() throws {
        guard schemaVersion == 1,
              Set(categories.map(\.id)).count == categories.count,
              Set(entries.map(\.id)).count == entries.count else {
            throw CatalogError.invalidStructure
        }
        let categoryIDs = Set(categories.map(\.id))
        let entryLookup = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        guard categories.allSatisfy({ category in
            (category.parentID == nil || categoryIDs.contains(category.parentID!))
                && (category.entryIDs ?? []).allSatisfy { entryLookup[$0]?.categoryIDs.contains(category.id) == true }
                && validTranslations(category.translations)
        }) else { throw CatalogError.invalidStructure }
        guard entries.allSatisfy({ !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !$0.categoryIDs.isEmpty && Set($0.categoryIDs).isSubset(of: categoryIDs)
            && ($0.targetCount == nil || $0.targetCount! > 0)
            && validTranslations($0.translations) }) else {
            throw CatalogError.invalidStructure
        }
    }

    private func validTranslations(_ translations: [String: String]?) -> Bool {
        (translations ?? [:]).allSatisfy { language, text in
            ["en", "fr"].contains(language)
                && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    func category(id: String?) -> DhikrCategory? {
        categories.first { $0.id == id }
    }

    /// Original corpus order, retained intact for provenance and saved records.
    func originalEntries(in categoryID: String) -> [DhikrEntry] {
        if let orderedIDs = category(id: categoryID)?.entryIDs {
            let lookup = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
            return orderedIDs.compactMap { lookup[$0] }
        }
        return entries.filter { $0.categoryIDs.contains(categoryID) }
    }

    /// Only explicitly reviewed occurrences are consolidated. Matching text is
    /// not enough: different occasions, sequences and source counts stay distinct.
    func entries(in categoryID: String) -> [DhikrEntry] {
        let original = originalEntries(in: categoryID)
        let available = Set(original.map(\.id))
        let omitted = Set(Self.reviewedPresentationChoices
            .filter { $0.categoryID == categoryID && available.contains($0.retainedID) }
            .flatMap(\.omittedIDs))
        return original.filter { !omitted.contains($0.id) }.flatMap { entry in
            let components = splitComponents(for: entry.id).filter { $0.categoryIDs.contains(categoryID) }
            return components.isEmpty ? [entry] : components
        }
    }

    func presentedEntryID(for originalID: String, in categoryID: String) -> String? {
        let visible = entries(in: categoryID)
        if visible.contains(where: { $0.id == originalID }) { return originalID }
        let originalIDs = Set(originalEntries(in: categoryID).map(\.id))
        guard originalIDs.contains(originalID) else { return nil }
        let retainedID = Self.reviewedPresentationChoices.first(where: {
            $0.categoryID == categoryID && $0.omittedIDs.contains(originalID)
                && originalIDs.contains($0.retainedID)
        })?.retainedID ?? originalID
        return splitComponents(for: retainedID).first(where: { $0.categoryIDs.contains(categoryID) })?.id ?? retainedID
    }

    func firstVisibleCategory(for entry: DhikrEntry) -> DhikrCategory? {
        entry.categoryIDs.lazy.compactMap { self.category(id: $0) }.first { category in
            self.entries(in: category.id).contains { $0.id == entry.id }
        }
    }

    struct PresentationChoice: Equatable {
        let categoryID: String
        let retainedID: String
        let omittedIDs: [String]
    }

    // Reviewed whole-record presentation choices; the original JSON is unchanged.
    // Evidence and exclusions: analysis/reader-update/duplicate-review.md.
    static let reviewedPresentationChoices: [PresentationChoice] = [
        .init(categoryID: "category-137", retainedID: "zekr-493", omittedIDs: ["zekr-95"]),
        .init(categoryID: "category-137", retainedID: "zekr-2986", omittedIDs: ["zekr-3001"]),
        .init(categoryID: "category-141", retainedID: "zekr-494", omittedIDs: ["zekr-2983"]),
        .init(categoryID: "category-141", retainedID: "zekr-98", omittedIDs: ["zekr-3027"]),
        .init(categoryID: "category-141", retainedID: "zekr-89", omittedIDs: ["zekr-90"]),
        .init(categoryID: "category-263", retainedID: "zekr-23", omittedIDs: ["zekr-2996"]),
        .init(categoryID: "category-352", retainedID: "zekr-309", omittedIDs: ["zekr-2998"]),
        .init(categoryID: "category-3068", retainedID: "zekr-2923", omittedIDs: ["zekr-2917"]),
        .init(categoryID: "category-199", retainedID: "zekr-127", omittedIDs: ["zekr-3005"])
    ]

    /// Search and favorites use split cards; the raw corpus retains their originals.
    var availableEntries: [DhikrEntry] {
        entries.flatMap { entry in
            let components = splitComponents(for: entry.id)
            return components.isEmpty ? [entry] : components
        }
    }

    func splitComponentIDs(for parentID: String) -> [String] {
        splitComponents(for: parentID).map(\.id)
    }

    func splitParentID(for entryID: String) -> String? {
        guard let definition = Self.splitDefinitions.first(where: { $0.id == entryID }),
              splitComponentIDs(for: definition.parentID).contains(entryID) else { return nil }
        return definition.parentID
    }

    func isSplitOriginal(_ entry: DhikrEntry) -> Bool {
        !splitComponentIDs(for: entry.id).isEmpty
    }

    static func splitRole(for entryID: String) -> DhikrEntry.SplitComponentRole? {
        splitDefinitions.first { $0.id == entryID }?.role
    }

    private func splitComponents(for parentID: String) -> [DhikrEntry] {
        guard Self.splitParentIDs.contains(parentID),
              let parent = entries.first(where: { $0.id == parentID }) else { return [] }
        let definitions = Self.splitDefinitions.filter { $0.parentID == parentID }
        let components = definitions.compactMap { definition -> DhikrEntry? in
            // Fail closed if a future corpus changes the reviewed source or IDs.
            guard parent.categoryIDs.contains(definition.categoryID), parent.targetCount == 100,
                  parent.source == definition.source,
                  parent.text.contains(definition.text), parent.readingText.contains(definition.readingText),
                  !entries.contains(where: { $0.id == definition.id }) else { return nil }
            let translations = definition.readingTranslations.filter { language, excerpt in
                parent.translations?[language]?.contains(excerpt) == true
            }
            return DhikrEntry(id: definition.id, categoryIDs: [definition.categoryID], title: parent.title,
                              text: definition.text, source: parent.source, targetCount: 100,
                              notes: nil, recitationText: definition.readingText,
                              translations: translations.isEmpty ? nil : translations)
        }
        return components.count == 2 ? components : []
    }

    private struct SplitDefinition {
        let parentID: String
        let categoryID: String
        let role: DhikrEntry.SplitComponentRole
        let text: String
        let readingText: String
        let source: String
        let readingTranslations: [String: String]
        var id: String { "\(parentID)-\(role.rawValue)" }
    }

    private static let splitParentIDs = ["zekr-493", "zekr-494"]
    // Exact excerpts of these two publisher records, reviewed against Nasai 10588.
    // The full originals and their independent saved identities are never replaced.
    private static let splitDefinitions: [SplitDefinition] = [
        .init(parentID: "zekr-493", categoryID: "category-137", role: .triad,
              text: "مَنْ قَالَ : سُبْحَانَ اللَّهِ . مِائَةَ مَرَّةٍ قَبْلَ طُلُوعِ الشَّمْسِ وَقَبْلَ غُرُوبِهَا ، كَانَ أَفْضَلَ مِنْ مِائَةِ بَدَنَةٍ ، وَمَنْ قَالَ : الْحَمْدُ لِلَّهِ . مِائَةَ مَرَّةٍ قَبْلَ طُلُوعِ الشَّمْسِ وَقَبْلَ غُرُوبِهَا ، كَانَ أَفْضَلَ مِنْ مِائَةِ فَرَسٍ يَحْمِلُ عَلَيْهَا ، وَمَنْ قَالَ : اللَّهُ أَكْبَرُ . مِائَةَ مَرَّةٍ قَبْلَ طُلُوعِ الشَّمْسِ وَقَبْلَ غُرُوبِهَا ، كَانَ أَفْضَلَ مِنْ عِتْقِ مِائَةِ رَقَبَةٍ",
              readingText: "سُبْحَانَ اللَّهِ \nالْحَمْدُ لِلَّهِ \nاللَّهُ أَكْبَرُ",
              source: "أخرجه النسائي في الكبرى (10588).",
              readingTranslations: [
                "en": "Subẖâna Allâh [How prefect Allah is]\nAl-Ḥamdu Lillâh [All praise is due to Allah]\nAllâhu Akbar [Allah is the Greatest]",
                "fr": "Gloire à Allah (Subẖãna Allah)\nLouange à Allah (Al-Ḥamdu Lillah)\nAllah est Plus Grand (Allahu Akbar)"
              ]),
        .init(parentID: "zekr-493", categoryID: "category-137", role: .tahlil,
              text: "وَمَنْ قَالَ : لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ . مِائَةَ مَرَّةٍ قَبْلَ طُلُوعِ الشَّمْسِ وَقَبْلَ غُرُوبِهَا ، لَمْ يَجِئْ يَوْمَ الْقِيَامَةِ أَحَدٌ بِعَمَلٍ أَفْضَلَ مِنْ عَمَلِهِ ، إِلَّا مَنْ قَالَ قَوْلَهُ أَوْ زَادَ",
              readingText: "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
              source: "أخرجه النسائي في الكبرى (10588).",
              readingTranslations: [
                "en": "Lâ Ilâha Illâ Allâh, Waẖdahu Lâ Shariîa Lah, Lahu Al-Mulku Wa Lahu Al-Ḥamd, Wa Huwa `Alâ Kulli Shay'in Qadîr [There is no god but Allah, alone without any partner. The Kingdom and Praise belong to Him and He has power over everything]",
                "fr": "Il n'y a point de divinité en dehors d'Allah, à Lui la royauté et à Lui la louange, et Il est capable de toute chose (Lã Ilãha Illã Allah Waẖdahu Lã Charîka Lah, Lahu Al-Mulk Wa Lahu Al-Ḥamd, Wa Houwa `Alã Kulli Chay'in Qadîr)"
              ]),
        .init(parentID: "zekr-494", categoryID: "category-141", role: .triad,
              text: "مَنْ قَالَ : سُبْحَانَ اللَّهِ . مِائَةَ مَرَّةٍ قَبْلَ طُلُوعِ الشَّمْسِ وَقَبْلَ غُرُوبِهَا ، كَانَ أَفْضَلَ مِنْ مِائَةِ بَدَنَةٍ ، وَمَنْ قَالَ : الْحَمْدُ لِلَّهِ . مِائَةَ مَرَّةٍ قَبْلَ طُلُوعِ الشَّمْسِ وَقَبْلَ غُرُوبِهَا ، كَانَ أَفْضَلَ مِنْ مِائَةِ فَرَسٍ يَحْمِلُ عَلَيْهَا ، وَمَنْ قَالَ : اللَّهُ أَكْبَرُ . مِائَةَ مَرَّةٍ قَبْلَ طُلُوعِ الشَّمْسِ وَقَبْلَ غُرُوبِهَا ، كَانَ أَفْضَلَ مِنْ عِتْقِ مِائَةِ رَقَبَةٍ",
              readingText: "سُبْحَانَ اللَّهِ \nالْحَمْدُ لِلَّهِ \nاللَّهُ أَكْبَرُ",
              source: "أخرجه النسائي في الكبرى (10588).",
              readingTranslations: [
                "en": "Subẖâna Allâh [How prefect Allah is]\nAl-Ḥamdu Lillâh [All Praise is due to Allah]\nAllâhu Akbar [Allah is the Greatest]",
                "fr": "Gloire à Allah\nLouange à Allah\nAllah est le plus Grand"
              ]),
        .init(parentID: "zekr-494", categoryID: "category-141", role: .tahlil,
              text: "وَمَنْ قَالَ : لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ . مِائَةَ مَرَّةٍ قَبْلَ طُلُوعِ الشَّمْسِ وَقَبْلَ غُرُوبِهَا ، لَمْ يَجِئْ يَوْمَ الْقِيَامَةِ أَحَدٌ بِعَمَلٍ أَفْضَلَ مِنْ عَمَلِهِ ، إِلَّا مَنْ قَالَ قَوْلَهُ أَوْ زَادَ",
              readingText: "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
              source: "أخرجه النسائي في الكبرى (10588).",
              readingTranslations: [
                "en": "Lâ Ilâha Illâ Allâh, Waẖdahu Lâ Shariîa Lah, Lahu Al-Mulku Wa Lahu Al-Ḥamd, Wa Huwa `Alâ Kulli Shay'in Qadîr [There is no god but Allah, alone without any partner. The Kingdom and Praise belong to Him and He has power over everything]",
                "fr": "Il n'y a point de divinité en dehors d'Allah, à Lui la royauté et à Lui la louange, et Il est capable de toute chose"
              ]),
    ]

    func search(_ query: String) -> [DhikrEntry] {
        let needle = query.searchWords
        guard !needle.isEmpty else { return [] }
        return availableEntries.filter { entry in
            let texts = [entry.title, entry.text, entry.readingText] + Array((entry.translations ?? [:]).values)
            return texts.contains { $0.searchWords.contains(needle) }
        }
    }

    enum CatalogError: LocalizedError {
        case invalidStructure
        var errorDescription: String? { "تعذّر التحقق من ملف الأذكار." }
    }
}

extension String {
    fileprivate var catalogLanguageCode: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0 == "-" || $0 == "_" })
            .first.map(String.init) ?? ""
    }

    var withoutDiacritics: String {
        String(String.UnicodeScalarView(unicodeScalars.filter {
            ![Unicode.GeneralCategory.nonspacingMark, .spacingMark, .enclosingMark].contains($0.properties.generalCategory)
        }))
    }

    /// The words of `searchKey` alone: every run of characters that are neither letters nor numbers is one space.
    var searchWords: String {
        searchKey
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .joined(separator: " ")
    }

    var searchKey: String {
        folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "ar"))
            .withoutDiacritics
            .replacingOccurrences(of: "ـ", with: "")
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ى", with: "ي")
            .replacingOccurrences(of: "ة", with: "ه")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
