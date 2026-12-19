import SwiftUI

struct ProgressViewScreen: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            ProgressDashboard(date: context.date)
        }
    }
}

private struct ProgressDashboard: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let date: Date

    private var language: AppLanguage { store.language }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 240 : 150), spacing: 14)], spacing: 14) {
                    ProgressMetric(title: language.text("اليوم", "Today", "Aujourd’hui"), count: store.count(on: date), symbol: "sun.max", id: "todayCount", language: language)
                    ProgressMetric(title: language.text("المجموع", "Total", "Total"), count: store.totalCount, symbol: "sparkles", id: "totalCount", language: language)
                    ProgressMetric(title: language.text("أيام الذكر", "Active days", "Jours actifs"), count: store.activeDays, symbol: "calendar", id: "activeDays", language: language)
                }

                WeeklyProgressCard(days: store.lastSevenDays(ending: date), showRows: dynamicTypeSize.isAccessibilitySize, language: language)

            }
            .frame(maxWidth: 820)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .background(BaqyatTheme.background)
        .navigationTitle(language.text("الإنجازات", "Progress", "Progrès"))
    }
}

private struct ProgressMetric: View {
    let title: String
    let count: Int
    let symbol: String
    let id: String
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            Text(count, format: .number.locale(language.locale))
                .font(.largeTitle.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(BaqyatTheme.accent)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }
}

private struct WeeklyProgressCard: View {
    let days: [(date: Date, count: Int)]
    let showRows: Bool
    let language: AppLanguage

    private var maximum: Int { max(days.map(\.count).max() ?? 0, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(language.text("آخر سبعة أيام", "Last seven days", "Les sept derniers jours"))
                .font(.headline)
            if showRows {
                VStack(spacing: 16) {
                    ForEach(days, id: \.date) { day in
                        HStack(alignment: .firstTextBaseline) {
                            Text(day.date, format: .dateTime.weekday(.wide).locale(language.locale))
                            Spacer(minLength: 12)
                            Text(day.count, format: .number.locale(language.locale)).monospacedDigit()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } else {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(days, id: \.date) { day in
                        DayProgressBar(date: day.date, count: day.count, maximum: maximum, language: language)
                    }
                }
            }
        }
        .padding(22)
        .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 22))
    }
}

private struct DayProgressBar: View {
    let date: Date
    let count: Int
    let maximum: Int
    let language: AppLanguage

    private var label: String {
        date.formatted(Date.FormatStyle().weekday(.wide).locale(language.locale))
    }

    var body: some View {
        VStack(spacing: 10) {
            Text(count, format: .number.locale(language.locale))
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            RoundedRectangle(cornerRadius: 7)
                .fill(Calendar.current.isDateInToday(date) ? BaqyatTheme.gold : BaqyatTheme.accent)
                .frame(height: max(5, 120 * Double(count) / Double(maximum)))
                .frame(height: 120, alignment: .bottom)
            Text(date, format: .dateTime.weekday(.narrow).locale(language.locale))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(count.formatted(.number.locale(language.locale)))
    }
}
