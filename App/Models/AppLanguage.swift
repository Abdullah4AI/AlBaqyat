import Foundation

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case ar, en, fr

    var id: String { code }
    var code: String { rawValue }
    var isArabic: Bool { self == .ar }
    var locale: Locale { Locale(identifier: code) }
    var appDisplayName: String { isArabic ? "الباقيات الصالحات" : "AlBaqyat AlSalehat" }

    var nativeName: String {
        switch self {
        case .ar: "العربية"
        case .en: "English"
        case .fr: "Français"
        }
    }

    func text(_ ar: String, _ en: String, _ fr: String) -> String {
        switch self {
        case .ar: ar
        case .en: en
        case .fr: fr
        }
    }

    /// The number of texts on a page, worded by the grammar of the app's language.
    func entryCount(_ count: Int) -> String {
        let number = count.formatted(.number.locale(locale))
        switch self {
        case .ar:
            if count == 1 { return "ذكر واحد" }
            if count == 2 { return "ذكران" }
            let lastTwo = abs(count) % 100
            let word: String
            switch lastTwo {
            case 3...10: word = "أذكار"
            case 11...99: word = "ذكرًا"
            default: word = "ذكر"
            }
            return "\(number) \(word)"
        case .en:
            return "\(number) \(count == 1 ? "entry" : "entries")"
        case .fr:
            return "\(number) \(abs(count) < 2 ? "texte" : "textes")"
        }
    }

    /// Share the installed app's version, independently of editions cited in the content.
    func shareAttribution(bundle: Bundle = .main) -> String {
        guard let version = (bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines), !version.isEmpty else {
            return appDisplayName
        }
        return "\(appDisplayName) · \(text("الإصدار", "Version", "Version")) \(version)"
    }

    func splitCountingInstruction(for entry: DhikrEntry) -> String? {
        guard entry.splitComponentRole == .triad, let target = entry.targetCount else { return nil }
        return text("كرّر كل صيغة \(target.formatted(.number.locale(locale))) مرة. عُدّ مرة بعد قول الصيغ الثلاث.",
                    "Repeat each formula \(target.formatted(.number.locale(locale))) times. Count once after saying all three.",
                    "Répétez chaque formule \(target.formatted(.number.locale(locale))) fois. Comptez une fois après avoir dit les trois.")
    }

    func sharingText(for entry: DhikrEntry, title: String? = nil, bundle: Bundle = .main) -> String {
        var sections = [title ?? entry.title, entry.readingText]
        if !isArabic {
            sections.append(entry.translatedText(for: code)
                ?? text("الترجمة غير متاحة؛ يُعرض النص العربي الأصلي.",
                        "Translation unavailable; the original Arabic is shown.",
                        "Traduction indisponible ; le texte arabe original est affiché."))
        }
        if let instruction = splitCountingInstruction(for: entry) { sections.append(instruction) }
        if let source = entry.source, !source.isEmpty { sections.append(source) }
        sections.append(shareAttribution(bundle: bundle))
        return sections.joined(separator: "\n\n")
    }
}
