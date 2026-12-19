import SwiftUI
import UIKit
import ImageIO
import LinkPresentation
import UniformTypeIdentifiers

struct ImageShareView: View {
    let entry: DhikrEntry
    let title: String
    let languageCode: String

    @Environment(\.dismiss) private var dismiss
    @State private var selectedLanguageCode: String
    @State private var format: DhikrImageRenderer.CardFormat = .portrait
    @State private var document: DhikrImageRenderer.Document?
    @State private var preview: UIImage?
    @State private var pageIndex = 0
    @State private var errorMessage: String?
    @State private var isExporting = false
    @State private var sharePresentation: SharedDhikrImages?
    @State private var exportTask: Task<Void, Never>?
    @State private var exportGeneration = UUID()

    init(entry: DhikrEntry, title: String, languageCode: String) {
        self.entry = entry
        self.title = title
        self.languageCode = languageCode
        let code = DhikrImageRenderer.normalizedLanguageCode(languageCode)
        _selectedLanguageCode = State(initialValue: ["ar", "en", "fr"].contains(code) ? code : "ar")
    }

    private var language: AppLanguage {
        AppLanguage(rawValue: DhikrImageRenderer.normalizedLanguageCode(languageCode)) ?? .ar
    }
    private var request: PreviewRequest {
        PreviewRequest(entry: entry, title: title, languageCode: selectedLanguageCode, format: format)
    }

    private struct PreviewRequest: Hashable {
        let entry: DhikrEntry
        let title: String
        let languageCode: String
        let format: DhikrImageRenderer.CardFormat
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    options
                    if let document {
                        if document.requestedTranslationUnavailable {
                            Label(language.text("الترجمة غير متاحة لهذا الذكر؛ ستُشارك العربية.",
                                                "Translation unavailable for this entry; Arabic will be shared.",
                                                "Traduction indisponible pour ce texte ; l’arabe sera partagé."),
                                  systemImage: "info.circle")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        if let preview {
                            Image(uiImage: preview)
                                .resizable().scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(.secondary.opacity(0.2)))
                                .accessibilityLabel(language.text("معاينة الصورة", "Image preview", "Aperçu de l’image"))
                                .accessibilityValue(document.pages[pageIndex].text)
                                .accessibilityIdentifier("share.imagePreview")
                        }
                        pageControls(document)
                        Button(action: shareImages) {
                            HStack {
                                if isExporting { ProgressView().tint(.white) }
                                Label(language.text("مشاركة الصور", "Share images", "Partager les images"),
                                      systemImage: "square.and.arrow.up")
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent).tint(BaqyatTheme.teal)
                        .disabled(isExporting || preview == nil || sharePresentation != nil)
                        .accessibilityIdentifier("share.renderedImages")
                    } else if errorMessage == nil {
                        ProgressView(language.text("جارٍ إعداد الصور…", "Preparing images…", "Préparation des images…"))
                            .frame(maxWidth: .infinity).padding()
                    }
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red).font(.callout)
                            .accessibilityIdentifier("share.imageError")
                    }
                }
                .frame(maxWidth: 660).padding()
                .frame(maxWidth: .infinity)
            }
            .background(BaqyatTheme.background)
            .navigationTitle(language.text("مشاركة كصورة", "Share as image", "Partager en image"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text("إغلاق", "Close", "Fermer")) { dismiss() }
                        .accessibilityIdentifier("share.imageClose")
                }
            }
            .task(id: request) { preparePreview() }
            .onChange(of: pageIndex) { _, _ in refreshPage() }
            .onDisappear {
                exportTask?.cancel()
                exportGeneration = UUID()
                isExporting = false
            }
            .sheet(item: $sharePresentation) { shared in
                ImageActivitySheet(shared: shared, onError: showSharingError)
                    .ignoresSafeArea(edges: .bottom)
            }
        }
        .environment(\.layoutDirection, language.isArabic ? .rightToLeft : .leftToRight)
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker(language.text("محتوى الصور", "Image content", "Contenu des images"), selection: $selectedLanguageCode) {
                Text(language.text("العربية", "Arabic", "Arabe")).tag("ar")
                Text(language.text("العربية والإنجليزية", "Arabic and English", "Arabe et anglais")).tag("en")
                Text(language.text("العربية والفرنسية", "Arabic and French", "Arabe et français")).tag("fr")
            }
            .pickerStyle(.menu).accessibilityIdentifier("share.imageLanguage")
            Picker(language.text("مقاس الصورة", "Image size", "Taille de l’image"), selection: $format) {
                ForEach(DhikrImageRenderer.CardFormat.allCases) { item in
                    Text(item.dimensions).tag(item)
                }
            }
            .pickerStyle(.menu).accessibilityIdentifier("share.imageFormat")
        }
        .disabled(isExporting)
    }

    private func pageControls(_ document: DhikrImageRenderer.Document) -> some View {
        HStack(spacing: 20) {
            Button { pageIndex -= 1 } label: {
                Image(systemName: "chevron.backward").frame(minWidth: 44, minHeight: 44)
            }
            .disabled(pageIndex == 0 || isExporting)
            .accessibilityLabel(language.text("الصفحة السابقة", "Previous page", "Page précédente"))
            .accessibilityIdentifier("share.imagePreviousPage")
            Spacer(minLength: 0)
            Text("\(pageIndex + 1) / \(document.pages.count)")
                .font(.callout.monospacedDigit())
                .accessibilityLabel(language.text("الصفحة", "Page", "Page"))
                .accessibilityValue("\(pageIndex + 1) / \(document.pages.count)")
                .accessibilityIdentifier("share.imagePageCount")
            Spacer(minLength: 0)
            Button { pageIndex += 1 } label: {
                Image(systemName: "chevron.forward").frame(minWidth: 44, minHeight: 44)
            }
            .disabled(pageIndex + 1 >= document.pages.count || isExporting)
            .accessibilityLabel(language.text("الصفحة التالية", "Next page", "Page suivante"))
            .accessibilityIdentifier("share.imageNextPage")
        }
        .buttonStyle(.bordered)
    }

    private func preparePreview() {
        exportTask?.cancel()
        exportGeneration = UUID()
        isExporting = false
        // An already presented activity owns its exact files and title until
        // UIKit releases it, even if this preview's request changes underneath.
        document = nil
        preview = nil
        errorMessage = nil
        pageIndex = 0
        do {
            let result = try DhikrImageRenderer.layout(entry: entry, title: title,
                                                      languageCode: selectedLanguageCode, format: format)
            let image = try DhikrImageRenderer.image(for: result, pageIndex: 0)
            document = result
            preview = image
        } catch { show(error) }
    }

    private func refreshPage() {
        guard let document, document.pages.indices.contains(pageIndex) else { return }
        do { preview = try DhikrImageRenderer.image(for: document, pageIndex: pageIndex) }
        catch { preview = nil; show(error) }
    }

    private func shareImages() {
        guard let document, !isExporting, sharePresentation == nil else { return }
        errorMessage = nil
        isExporting = true
        let generation = UUID()
        exportGeneration = generation
        exportTask = Task { @MainActor in
            defer { if exportGeneration == generation { isExporting = false } }
            do {
                let result = try await DhikrImageRenderer.export(document)
                guard !Task.isCancelled, exportGeneration == generation else {
                    result.removeTemporaryFiles()
                    return
                }
                sharePresentation = SharedDhikrImages(exported: result, title: title)
            } catch is CancellationError {
                // The renderer removes partial output when this view is dismissed.
            } catch {
                if exportGeneration == generation && !Task.isCancelled { show(error) }
            }
        }
    }

    private func showSharingError(_: Error) {
        errorMessage = language.text("تعذّر حفظ الصورة أو مشاركتها.",
                                     "The image could not be saved or shared.",
                                     "L’image n’a pas pu être enregistrée ou partagée.")
    }

    private func show(_ error: Error) {
        if language.isArabic { errorMessage = error.localizedDescription }
        else {
            errorMessage = language.text("تعذّر إنشاء الصور كاملة.",
                                         "The complete images could not be created. Please try again or choose another size.",
                                         "Impossible de créer les images complètes. Réessayez ou choisissez une autre taille.")
        }
    }
}

/// SwiftUI owns the adaptive sheet presentation; no key-window lookup or
/// manually anchored global presenter is needed on iPad or either Duo display.
struct ImageActivitySheet: UIViewControllerRepresentable {
    let shared: SharedDhikrImages
    let onError: (Error) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let items = shared.urls.map { DhikrImageActivityItem(url: $0, title: shared.title, lifetime: shared) }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.modalPresentationStyle = .pageSheet
        controller.view.accessibilityIdentifier = "share.nativeActivitySheet"
        controller.completionWithItemsHandler = { _, _, _, error in
            if let error { Task { @MainActor in onError(error) } }
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// Both the SwiftUI presentation and UIKit's lazy activity items retain this
/// session. A replacement preview cannot remove files that UIKit still needs.
final class SharedDhikrImages: Identifiable {
    let id: UUID
    let urls: [URL]
    let title: String
    private let directory: URL

    @MainActor
    init(exported: DhikrImageRenderer.ExportedImages, title: String) {
        id = exported.id
        urls = exported.urls
        directory = exported.directory
        self.title = title
    }

    deinit { try? FileManager.default.removeItem(at: directory) }
}

/// The activity contract is an image, not a generic file URL. Full-resolution
/// images are loaded only when an activity requests them; the sheet's metadata
/// uses a bounded thumbnail, and export files remain alive until dismissal.
final class DhikrImageActivityItem: NSObject, UIActivityItemSource {
    let url: URL
    let title: String
    private let lifetime: SharedDhikrImages?

    init(url: URL, title: String, lifetime: SharedDhikrImages? = nil) {
        self.url = url
        self.title = title
        self.lifetime = lifetime
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        UIImage()
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        UIImage(contentsOfFile: url.path)
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                dataTypeIdentifierForActivityType activityType: UIActivity.ActivityType?) -> String {
        UTType.png.identifier
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
        title
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        if let thumbnail {
            metadata.imageProvider = NSItemProvider(object: thumbnail)
        }
        return metadata
    }

    private var thumbnail: UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 240,
                kCGImageSourceCreateThumbnailWithTransform: true
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}
