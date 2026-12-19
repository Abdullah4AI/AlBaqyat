import SwiftUI

enum BaqyatTheme {
    static let teal = Color(red: 0.08, green: 0.42, blue: 0.38)
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.43, green: 0.81, blue: 0.72, alpha: 1)
            : UIColor(red: 0.08, green: 0.42, blue: 0.38, alpha: 1)
    })
    static let gold = Color(red: 0.68, green: 0.48, blue: 0.19)
    static let background = Color(uiColor: UIColor { traits in
        guard traits.userInterfaceStyle == .dark else {
            return UIColor.systemGroupedBackground.resolvedColor(with: traits)
        }
        // Keep page canvases at the system's base level, including split-view
        // columns. Cards and native materials retain their own surface hierarchy.
        let baseTraits = traits.modifyingTraits { $0.userInterfaceLevel = .base }
        return UIColor.systemBackground.resolvedColor(with: baseTraits)
    })
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let highlightedSurface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.secondarySystemGroupedBackground.resolvedColor(with: traits)
            : UIColor(red: 0.08, green: 0.42, blue: 0.38, alpha: 0.07)
    })
    static let highlightedBorder = Color(uiColor: UIColor { traits in
        guard traits.userInterfaceStyle == .dark else { return .clear }
        let separator: UIColor = traits.accessibilityContrast == .high ? .opaqueSeparator : .separator
        return separator.resolvedColor(with: traits)
    })

    static func icon(for title: String) -> String {
        if title.contains("صباح") { return "sun.max" }
        if title.contains("مساء") || title.contains("نوم") { return "moon.stars" }
        if title.contains("صلاة") || title.contains("مسجد") { return "building.2" }
        if title.contains("سفر") || title.contains("ركوب") { return "airplane" }
        if title.contains("طعام") || title.contains("أكل") { return "fork.knife" }
        if title.contains("منزل") || title.contains("بيت") { return "house" }
        return "book.closed"
    }
}

struct CountBadge: View {
    let count: Int
    var body: some View {
        Text(count, format: .number)
            .font(.caption.weight(.semibold)).monospacedDigit()
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(BaqyatTheme.teal.opacity(0.09), in: Capsule())
            .foregroundStyle(BaqyatTheme.accent)
    }
}
