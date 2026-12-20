import SwiftUI

struct ReaderView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let category: DhikrCategory
    @State private var sourceEntry: DhikrEntry?
    @State private var readerWidth: CGFloat = 0

    private var entries: [DhikrEntry] { store.catalog.entries(in: category.id) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ReaderHeader(title: category.title(for: store.language.code), count: entries.count)
                        .frame(maxWidth: 680, alignment: .leading)
                        .frame(maxWidth: .infinity)
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        DhikrCard(entry: entry, categoryID: category.id,
                                  titleOverride: store.language.isArabic
                                    ? (["category-137", "category-141"].contains(category.id) ? "أذكار \(category.title)" : nil)
                                    : category.title(for: store.language.code),
                                  position: index + 1, showSource: { sourceEntry = entry },
                                  didIncrement: { feedback in
                                      advance(after: entry.id, feedback: feedback, proxy: proxy)
                                  })
                            // The scroll target spans the container; only the visible card is capped.
                            .frame(maxWidth: 680)
                            .frame(maxWidth: .infinity)
                            .id(entry.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 20).padding(.vertical, 24)
            }
            .scrollPosition(id: Binding(get: { store.readingAnchor(for: category.id) },
                                        set: { store.setReadingAnchor($0, for: category.id) }), anchor: .top)
            .accessibilityIdentifier("readerScrollView")
            .onGeometryChange(for: CGFloat.self) { geometry in
                geometry.size.width
            } action: { width in
                // Re-anchor after width reflow, without interfering with vertical gestures.
                guard width.isFinite, width > 0, abs(width - readerWidth) > 1 else { return }
                readerWidth = width
                guard let anchor = store.readingAnchor(for: category.id) else { return }
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    proxy.scrollTo(anchor, anchor: .top)
                }
            }
        }
        .background(BaqyatTheme.background)
        .navigationTitle(category.title(for: store.language.code))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sourceEntry) { entry in SourceSheet(entry: entry) }
    }

    private func advance(after entryID: String, feedback: CounterFeedback?, proxy: ScrollViewProxy) {
        guard let nextID = ReaderAdvance.target(after: entryID, feedback: feedback, visibleEntries: entries) else { return }
        var transaction = Transaction(animation: reduceMotion ? nil : .easeInOut(duration: 0.35))
        transaction.disablesAnimations = reduceMotion
        withTransaction(transaction) {
            store.setReadingAnchor(nextID, for: category.id)
            proxy.scrollTo(nextID, anchor: .top)
        }
    }
}

/// Called only with feedback from a user's accepted counter action, never from
/// an observed count change, restoration, or daily reset.
enum ReaderAdvance {
    static func target(after entryID: String, feedback: CounterFeedback?, visibleEntries: [DhikrEntry]) -> String? {
        guard feedback == .completion,
              let index = visibleEntries.firstIndex(where: { $0.id == entryID }),
              let target = visibleEntries[index].targetCount, target > 0,
              visibleEntries.indices.contains(index + 1) else { return nil }
        return visibleEntries[index + 1].id
    }
}

/// Presents an exact original record independently of the category's reviewed
/// display list. Its favorite and counter retain the original entry identity.
struct OriginalDhikrView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let entry: DhikrEntry
    @State private var showingSource = false

    var body: some View {
        NavigationStack {
            ScrollView {
                DhikrCard(entry: entry, categoryID: entry.categoryIDs.first ?? "original",
                          titleOverride: nil, position: 1,
                          showSource: { showingSource = true }, didIncrement: { _ in })
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 24)
            }
            .background(BaqyatTheme.background)
            .accessibilityIdentifier("originalReaderScrollView")
            .navigationTitle(entry.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.language.text("تم", "Done", "Terminé")) { dismiss() }
                }
            }
            .sheet(isPresented: $showingSource) { SourceSheet(entry: entry) }
        }
    }
}

private struct ReaderHeader: View {
    @Environment(AppStore.self) private var store
    let title: String
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.largeTitle.weight(.bold)).fixedSize(horizontal: false, vertical: true)
            Text(store.language.entryCount(count))
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
    }
}

struct DhikrCard: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let entry: DhikrEntry
    let categoryID: String
    let titleOverride: String?
    let position: Int
    let showSource: () -> Void
    let didIncrement: (CounterFeedback?) -> Void
    @State private var resetRequested = false
    @State private var imageShareRequested = false
    @ScaledMetric(relativeTo: .title2) private var typeScale = 1.0

    private var count: Int { store.count(for: entry, categoryID: categoryID) }
    private var isComplete: Bool { entry.targetCount.map { count >= $0 } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .top, spacing: 12) {
                CountBadge(count: position)
                Text(titleOverride ?? entry.title).font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, titleOverride == nil || store.language.isArabic ? .rightToLeft : .leftToRight)
                    .accessibilityIdentifier("readerHeading_\(entry.id)")
                Button { store.toggleFavorite(entry) } label: {
                    Image(systemName: store.isFavorite(entry) ? "bookmark.fill" : "bookmark")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel(store.isFavorite(entry)
                    ? store.language.text("إزالة من المفضلة", "Remove favorite", "Retirer des favoris")
                    : store.language.text("إضافة إلى المفضلة", "Add favorite", "Ajouter aux favoris"))
                .accessibilityIdentifier("favorite_\(entry.id)")
            }
            Text(store.showDiacritics ? entry.readingText : entry.readingText.withoutDiacritics)
                .font(.system(size: store.textSize * typeScale, weight: .regular, design: .default))
                .lineSpacing(12).frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .environment(\.layoutDirection, .rightToLeft)
                .accessibilityIdentifier("dhikrText_\(entry.id)")
            if !store.language.isArabic {
                if let translation = entry.translatedText(for: store.language.code) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(translation)
                            .font(.system(size: store.textSize * typeScale))
                            .lineSpacing(8).fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("translationText_\(entry.id)")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, .leftToRight)
                } else {
                    Label(store.language.text("الترجمة غير متاحة؛ يُعرض النص العربي الأصلي.", "Translation unavailable; the original Arabic is shown.", "Traduction indisponible ; le texte arabe original est affiché."), systemImage: "text.bubble")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("translationFallback_\(entry.id)")
                }
            }
            if let instruction = store.language.splitCountingInstruction(for: entry) {
                Text(instruction)
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("countHint_\(entry.id)")
            }
            if let legacy = store.legacySplitProgress(for: entry, categoryID: categoryID) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.language.text("العدد السابق اليوم للنص المجموع", "Today's previous combined count", "Ancien compte groupé du jour"))
                        .fontWeight(.semibold)
                    if legacy.categoryCount > 0 {
                        Text(store.language.text("في هذه الفئة: \(legacy.categoryCount.formatted(.number.locale(store.language.locale)))", "In this category: \(legacy.categoryCount.formatted(.number.locale(store.language.locale)))", "Dans cette catégorie : \(legacy.categoryCount.formatted(.number.locale(store.language.locale)))"))
                    }
                    if legacy.unscopedCount > 0 {
                        Text(store.language.text("من العداد القديم: \(legacy.unscopedCount.formatted(.number.locale(store.language.locale)))", "From the earlier counter: \(legacy.unscopedCount.formatted(.number.locale(store.language.locale)))", "Du compteur antérieur : \(legacy.unscopedCount.formatted(.number.locale(store.language.locale)))"))
                    }
                    Text(store.language.text("تقدّمك السابق محفوظ. لكل جزء عدّه المستقل الآن.", "Your previous progress is preserved. Each part now has its own counter.", "Votre progression précédente est conservée. Chaque partie a maintenant son compteur."))
                }
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(BaqyatTheme.highlightedSurface, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("legacyCombinedProgress_\(legacy.parentID)")
            }
            Divider()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { sourceButton; Spacer(minLength: 0); shareButton; resetButton }
                VStack(alignment: .leading, spacing: 12) { sourceButton; shareButton; resetButton }
            }
            Button(action: increment) {
                HStack(spacing: 12) {
                    Image(systemName: isComplete ? "checkmark.circle.fill" : "plus.circle.fill")
                        .font(.title2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(isComplete ? store.language.text("أتممت الذكر", "Completed", "Terminé") : store.language.text("عدّ مرة", "Count once", "Compter une fois")).font(.headline)
                        Text(counterDescription).font(.subheadline).monospacedDigit()
                    }
                    Spacer(minLength: 0)
                    if let target = entry.targetCount {
                        Text("\(count.formatted(.number.locale(store.language.locale))) / \(target.formatted(.number.locale(store.language.locale)))")
                            .font(.title3.weight(.semibold)).monospacedDigit()
                    }
                }
                .padding(16).frame(maxWidth: .infinity, minHeight: 64)
                .foregroundStyle(.white)
                .background(isComplete ? BaqyatTheme.teal.opacity(0.75) : BaqyatTheme.teal,
                            in: RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
            .disabled(isComplete)
            .accessibilityLabel(isComplete ? store.language.text("اكتمل تكرار الذكر", "Repetitions completed", "Répétitions terminées") : store.language.text("عدّ مرة", "Count once", "Compter une fois"))
            .accessibilityValue(counterDescription)
            .accessibilityHint(store.language.splitCountingInstruction(for: entry) ?? "")
            .accessibilityIdentifier("increment_\(entry.id)")
        }
        .padding(dynamicTypeSize.isAccessibilitySize ? 18 : 24)
        .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(BaqyatTheme.teal.opacity(0.08), lineWidth: 1))
        .confirmationDialog(store.language.text("إعادة عدّ هذا الذكر من البداية؟", "Restart this counter?", "Recommencer ce compteur ?"), isPresented: $resetRequested, titleVisibility: .visible) {
            Button(store.language.text("إعادة العدّ", "Restart", "Recommencer"), role: .destructive) { store.reset(entry, categoryID: categoryID) }
            Button(store.language.text("إلغاء", "Cancel", "Annuler"), role: .cancel) {}
        }
        .sheet(isPresented: $imageShareRequested) {
            ImageShareView(entry: entry, title: titleOverride ?? entry.title, languageCode: store.language.code)
        }
    }

    private var counterDescription: String {
        if let target = entry.targetCount {
            return store.language.text("\(count.formatted(.number.locale(store.language.locale))) من \(target.formatted(.number.locale(store.language.locale)))", "\(count.formatted(.number.locale(store.language.locale))) of \(target.formatted(.number.locale(store.language.locale)))", "\(count.formatted(.number.locale(store.language.locale))) sur \(target.formatted(.number.locale(store.language.locale)))")
        }
        return store.language.text("\(count.formatted(.number.locale(store.language.locale))) · عدّ حر", "\(count.formatted(.number.locale(store.language.locale))) · Free count", "\(count.formatted(.number.locale(store.language.locale))) · Compteur libre")
    }

    private var sourceButton: some View {
        Button(action: showSource) { Label(store.language.text("المصدر والتفاصيل", "Source and details", "Source et détails"), systemImage: "text.book.closed") }
            .font(.subheadline).frame(minHeight: 44).accessibilityIdentifier("source_\(entry.id)")
    }

    private var shareButton: some View {
        Menu {
            ShareLink(item: sharingText) {
                Label(store.language.text("مشاركة النص", "Share text", "Partager le texte"), systemImage: "text.alignleft")
            }
            .accessibilityIdentifier("shareText_\(entry.id)")
            Button { imageShareRequested = true } label: {
                Label(store.language.text("مشاركة صورة", "Share image", "Partager une image"), systemImage: "photo")
            }
            .accessibilityIdentifier("shareImage_\(entry.id)")
        } label: {
            Label(store.language.text("مشاركة", "Share", "Partager"), systemImage: "square.and.arrow.up")
        }
        .font(.subheadline).frame(minHeight: 44)
        .accessibilityIdentifier("shareMenu_\(entry.id)")
    }

    private var sharingText: String {
        store.language.sharingText(for: entry, title: titleOverride)
    }

    private var resetButton: some View {
        Button { resetRequested = true } label: { Image(systemName: "arrow.counterclockwise").frame(width: 44, height: 44) }
            .accessibilityLabel(store.language.text("إعادة عدّ هذا الذكر", "Restart this counter", "Recommencer ce compteur"))
            .disabled(count == 0)
    }

    private func increment() {
        let feedback = store.increment(entry, categoryID: categoryID)
        CountingHaptics.system.play(feedback, enabled: store.hapticsEnabled)
        if feedback == .completion {
            UIAccessibility.post(notification: .announcement,
                                 argument: store.language.text("اكتمل عدد الذكر", "Dhikr count complete", "Nombre d’invocations atteint"))
        }
        didIncrement(feedback)
    }
}

private struct SourceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppStore.self) private var store
    let entry: DhikrEntry

    private var splitParent: DhikrEntry? {
        guard let parentID = store.catalog.splitParentID(for: entry.id) else { return nil }
        return store.catalog.entries.first { $0.id == parentID }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.language.text("العنوان في المصدر", "Original title", "Titre d’origine")).font(.caption).foregroundStyle(.secondary)
                        Text(entry.title).font(.title2.bold())
                            .frame(maxWidth: .infinity, alignment: .leading).environment(\.layoutDirection, .rightToLeft)
                    }
                    if let source = entry.source, !source.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(store.language.text("المصدر", "Source", "Source")).font(.headline).foregroundStyle(BaqyatTheme.accent)
                            Text(source).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading).environment(\.layoutDirection, .rightToLeft)
                                .accessibilityIdentifier("sourceText_\(entry.id)")
                        }
                    } else {
                        Text(store.language.text("لم يُذكر مرجع إضافي لهذا النص في المحتوى المتاح.", "No additional citation was supplied in the original content.", "Aucune référence supplémentaire ne figure dans le contenu original.")).foregroundStyle(.secondary)
                    }
                    if let notes = entry.notes, !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(store.language.text("تفاصيل الذكر", "Original Arabic details", "Détails arabes d’origine")).font(.headline).foregroundStyle(BaqyatTheme.accent)
                            Text(notes).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading).environment(\.layoutDirection, .rightToLeft)
                        }
                    }
                    if entry.readingText != entry.text {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(splitParent == nil
                                 ? store.language.text("النص الكامل في المصدر", "Full original Arabic narration", "Texte arabe d’origine intégral")
                                 : store.language.text("المقطع الخاص بهذا الذكر", "Relevant original excerpt", "Extrait d’origine correspondant"))
                                .font(.headline).foregroundStyle(BaqyatTheme.accent)
                            Text(entry.text).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading).environment(\.layoutDirection, .rightToLeft)
                                .accessibilityIdentifier("sourceNarration_\(entry.id)")
                        }
                    }
                    if let parent = splitParent {
                        DisclosureGroup(store.language.text("عرض الرواية الأصلية كاملة", "Show the complete original narration", "Afficher le récit d’origine complet")) {
                            VStack(alignment: .leading, spacing: 16) {
                                Text(parent.text).textSelection(.enabled)
                                if let notes = parent.notes { Text(notes).textSelection(.enabled) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .environment(\.layoutDirection, .rightToLeft)
                            .padding(.top, 12)
                        }
                        .accessibilityIdentifier("sourceOriginal_\(entry.id)")
                    }
                }
                .frame(maxWidth: 680, alignment: .leading).frame(maxWidth: .infinity)
                .padding(24)
            }
            .navigationTitle(store.language.text("المصدر والتفاصيل", "Source and details", "Source et détails")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.language.text("تم", "Done", "Terminé")) { dismiss() }
                        .accessibilityIdentifier("sourceClose_\(entry.id)")
                }
            }
        }
    }
}
