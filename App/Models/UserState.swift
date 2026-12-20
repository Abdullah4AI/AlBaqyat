import Foundation

enum AppAppearance: String, Codable, CaseIterable {
    case system, light, dark
    var title: String {
        switch self { case .system: "تلقائي"; case .light: "فاتح"; case .dark: "داكن" }
    }

    func title(for language: AppLanguage) -> String {
        switch self {
        case .system: language.text("تلقائي", "System", "Système")
        case .light: language.text("فاتح", "Light", "Clair")
        case .dark: language.text("داكن", "Dark", "Sombre")
        }
    }
}

struct UserState: Codable, Equatable {
    // Keep the existing integer storage format; zero represents no cycle target.
    static let unlimitedTasbihGoal = 0
    static let tasbihGoalOptions = [33, 100, 1000, unlimitedTasbihGoal]

    var selectedCategoryID: String?
    var readingAnchors: [String: String] = [:]
    var counts: [String: Int] = [:]
    var adhkarDayStamp: String?
    var favorites: Set<String> = []
    var splitFavoriteExclusions: Set<String> = []
    var tasbihCount = 0
    var tasbihGoal = 33
    var dailyTotals: [String: Int] = [:]
    var textSize = 28.0
    var showDiacritics = true
    var appearance: AppAppearance = .system
    var hapticsEnabled = true
    var language: AppLanguage = .ar

    init() {}

    private enum CodingKeys: String, CodingKey {
        case selectedCategoryID, readingAnchors, counts, adhkarDayStamp, favorites, splitFavoriteExclusions, tasbihCount,
             tasbihGoal, dailyTotals, textSize, showDiacritics, appearance,
             hapticsEnabled, language
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        selectedCategoryID = try values.decodeIfPresent(String.self, forKey: .selectedCategoryID)
        readingAnchors = try values.decode([String: String].self, forKey: .readingAnchors)
        counts = try values.decode([String: Int].self, forKey: .counts)
        adhkarDayStamp = try values.decodeIfPresent(String.self, forKey: .adhkarDayStamp)
        favorites = try values.decode(Set<String>.self, forKey: .favorites)
        splitFavoriteExclusions = try values.decodeIfPresent(Set<String>.self, forKey: .splitFavoriteExclusions) ?? []
        tasbihCount = try values.decode(Int.self, forKey: .tasbihCount)
        tasbihGoal = try values.decode(Int.self, forKey: .tasbihGoal)
        dailyTotals = try values.decode([String: Int].self, forKey: .dailyTotals)
        textSize = try values.decode(Double.self, forKey: .textSize)
        showDiacritics = try values.decode(Bool.self, forKey: .showDiacritics)
        let savedAppearance = try values.decodeIfPresent(String.self, forKey: .appearance)
        appearance = savedAppearance.flatMap(AppAppearance.init(rawValue:)) ?? .system
        hapticsEnabled = try values.decode(Bool.self, forKey: .hapticsEnabled)
        let savedLanguage = try values.decodeIfPresent(String.self, forKey: .language)
        language = savedLanguage.flatMap(AppLanguage.init(rawValue:)) ?? .ar
    }
}
