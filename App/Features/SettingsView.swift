import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        @Bindable var store = store
        let language = store.language

        Form {
            Section(language.text("اللغة", "Language", "Langue")) {
                Picker(language.text("لغة التطبيق", "App language", "Langue de l’app"), selection: $store.language) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.nativeName)
                            .tag(option)
                            .accessibilityIdentifier("language_\(option.code)")
                    }
                }
                .pickerStyle(.navigationLink)
                .accessibilityIdentifier("languagePicker")
            }

            Section {
                ReadingPreview(textSize: store.textSize, showDiacritics: store.showDiacritics, language: language)
                    .listRowBackground(
                        BaqyatTheme.highlightedSurface.overlay {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(BaqyatTheme.highlightedBorder, lineWidth: 1)
                        }
                    )
            }

            Section {
                VStack(alignment: .leading, spacing: 12) {
                    LabeledContent(language.text("حجم خط الأذكار", "Reading text size", "Taille du texte")) {
                        Text(Int(store.textSize), format: .number.locale(language.locale))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $store.textSize, in: 22...44, step: 1) {
                        Text(language.text("حجم خط الأذكار", "Reading text size", "Taille du texte"))
                    } minimumValueLabel: {
                        Image(systemName: "textformat.size.smaller")
                            .accessibilityHidden(true)
                    } maximumValueLabel: {
                        Image(systemName: "textformat.size.larger")
                            .accessibilityHidden(true)
                    }
                    .accessibilityIdentifier("textSizeSlider")
                    .accessibilityValue(Text(Int(store.textSize), format: .number.locale(language.locale)))
                }
                .padding(.vertical, 4)

                Toggle(language.text("إظهار التشكيل", "Show Arabic diacritics", "Afficher les signes diacritiques arabes"), isOn: $store.showDiacritics)
                    .accessibilityIdentifier("diacriticsToggle")
            } header: {
                Text(language.text("القراءة", "Reading", "Lecture"))
            }

            Section(language.text("المظهر والتفاعل", "Appearance and feedback", "Apparence et retour tactile")) {
                Picker(language.text("المظهر", "Appearance", "Apparence"), selection: $store.appearance) {
                    ForEach(AppAppearance.allCases, id: \.rawValue) { appearance in
                        Text(appearance.title(for: language)).tag(appearance)
                    }
                }
                .accessibilityIdentifier("appearancePicker")

                Toggle(language.text("اهتزاز عند العدّ", "Haptics when counting", "Retour tactile pendant le comptage"), isOn: $store.hapticsEnabled)
                    .accessibilityIdentifier("hapticsToggle")
                    .accessibilityHint(language.text(
                        "اهتزاز خفيف عند العدّ وإشارة مميزة عند الاكتمال، على الأجهزة المدعومة.",
                        "Light feedback while counting and a distinct completion signal on supported devices.",
                        "Un retour léger pendant le comptage et un signal distinct à la fin, sur les appareils compatibles."
                    ))
            }

            Section {
                HStack(alignment: .center, spacing: 14) {
                    Image(systemName: "book.closed.fill")
                        .font(.title2)
                        .foregroundStyle(BaqyatTheme.accent)
                        .padding(12)
                        .background(BaqyatTheme.teal.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
                        .accessibilityHidden(true)
                    Text(language.appDisplayName)
                        .font(.headline)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("aboutAppName")
                }
                .padding(.vertical, 4)

                HStack(spacing: 8) {
                    Image(systemName: "person.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text(language.text("المطور", "Developer", "Développeur"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Link("Abdullah4AI", destination: URL(string: "https://x.com/Abdullah4AI")!)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.primary)
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityLabel(language.text("المطور: Abdullah4AI", "Developer: Abdullah4AI", "Développeur : Abdullah4AI"))
                        .accessibilityIdentifier("developerAccountLink")
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 4)
            } header: {
                Text(language.text("عن الباقيات الصالحات", "About AlBaqyat AlSalehat", "À propos de AlBaqyat AlSalehat"))
            }
        }
        .navigationTitle(language.text("الإعدادات", "Settings", "Réglages"))
        .scrollContentBackground(.hidden)
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
        .background(BaqyatTheme.background)
        .accessibilityIdentifier("settingsScreen")
    }
}

private struct ReadingPreview: View {
    let textSize: Double
    let showDiacritics: Bool
    let language: AppLanguage
    @ScaledMetric(relativeTo: .body) private var textScale = 1.0

    private var previewText: String {
        let text = language.text("أَ بَ تَ ثَ جَ حَ خَ · ١٢٣", "Aa Bb Cc Dd Ee · 123", "Aa Éé Èè Çç Œœ · 123")
        return showDiacritics || !language.isArabic ? text : text.withoutDiacritics
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(language.text("معاينة القراءة", "Reading preview", "Aperçu de lecture"), systemImage: "textformat")
                .font(.caption.weight(.semibold))
                .foregroundStyle(BaqyatTheme.accent)
            Text(previewText)
                .font(.system(size: textSize * textScale))
                .foregroundStyle(.primary)
                .lineSpacing(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("readingPreview")
        }
        .padding(.vertical, 12)
    }
}
