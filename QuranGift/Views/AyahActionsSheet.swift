import SwiftUI
import UIKit

/// آية اختارها المستخدم بلمسها في المصحف
struct AyahSelection: Identifiable {
    let item: PageAyah
    let page: Int
    var id: Int { item.id }
    var surah: Int { item.surah }
    var ayah: Int { item.ayah.numberInSurah }
    var text: String { QuranStore.displayText(item) }
    var reference: String { "سورة \(SurahNames.name(surah)) · الآية \(ayah.arabic)" }
}

/// قائمة الآية: علامة، نسخ، مشاركة كصورة، استماع، والتفسير الميسر
struct AyahActionsSheet: View {
    let selection: AyahSelection

    @Environment(AppState.self) private var app
    @Environment(AudioManager.self) private var audio
    @Environment(\.dismiss) private var dismiss

    @State private var tafsir: String?
    @State private var tafsirFailed = false
    @State private var shareImage: Image?
    @State private var copied = false

    private var bookmarks: BookmarkStore { BookmarkStore.shared }
    private var isBookmarked: Bool { bookmarks.contains(surah: selection.surah, ayah: selection.ayah) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(selection.text + " ﴿\(selection.ayah.arabic)﴾")
                        .font(Theme.mushaf(24))
                        .lineSpacing(12)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(18)
                        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.frameInner))

                    actions

                    VStack(alignment: .leading, spacing: 8) {
                        Text("التفسير الميسر")
                            .font(.headline)
                            .foregroundStyle(Theme.navy)
                        if let tafsir {
                            Text(tafsir)
                                .font(.body)
                                .lineSpacing(6)
                                .foregroundStyle(Theme.ink)
                                .textSelection(.enabled)
                        } else if tafsirFailed {
                            HStack {
                                Text("تعذّر تحميل التفسير، يحتاج الإنترنت أول مرة.")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.muted)
                                Spacer()
                                Button("حاول مجددًا") { Task { await loadTafsir() } }
                                    .font(.subheadline)
                            }
                        } else {
                            ProgressView().frame(maxWidth: .infinity)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line))
                }
                .padding(20)
            }
            .background(Theme.ivory)
            .navigationTitle(selection.reference)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
            }
            .task { await loadTafsir() }
            .task { renderShareImage() }
            .sensoryFeedback(.success, trigger: copied)
            .sensoryFeedback(.selection, trigger: isBookmarked)
        }
    }

    private var actions: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            actionButton(isBookmarked ? "إزالة العلامة" : "إضافة علامة",
                         isBookmarked ? "bookmark.fill" : "bookmark") {
                bookmarks.toggle(surah: selection.surah, ayah: selection.ayah, page: selection.page)
            }

            actionButton(copied ? "تم النسخ" : "نسخ الآية", copied ? "checkmark" : "doc.on.doc") {
                UIPasteboard.general.string = "\(selection.text) ﴿\(selection.ayah.arabic)﴾\n[\(selection.reference)]"
                copied = true
            }

            Group {
                if let shareImage {
                    ShareLink(item: shareImage,
                              preview: SharePreview(selection.reference, image: shareImage)) {
                        actionLabel("مشاركة كصورة", "square.and.arrow.up")
                    }
                } else {
                    ShareLink(item: "\(selection.text) ﴿\(selection.ayah.arabic)﴾\n[\(selection.reference)]") {
                        actionLabel("مشاركة", "square.and.arrow.up")
                    }
                }
            }
            .buttonStyle(.plain)

            actionButton("استماع للسورة", "play.fill") {
                if audio.currentSurah != selection.surah || !audio.isPlaying { audio.play(surah: selection.surah) }
                dismiss()
                app.tab = .listen
            }
        }
    }

    private func actionButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { actionLabel(title, symbol) }
            .buttonStyle(.plain)
    }

    private func actionLabel(_ title: String, _ symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.goldDark)
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.navy)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
        .contentShape(Rectangle())
    }

    private func loadTafsir() async {
        tafsirFailed = false
        do {
            let items = try await TafsirService.load(page: selection.page)
            if let match = items.first(where: { $0.surah == selection.surah && $0.ayah == selection.ayah }) {
                tafsir = match.text
            } else {
                tafsirFailed = true
            }
        } catch {
            tafsirFailed = true
        }
    }

    private func renderShareImage() {
        let card = AyahShareCard(text: selection.text, ayah: selection.ayah, reference: selection.reference)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let ui = renderer.uiImage {
            shareImage = Image(uiImage: ui)
        }
    }
}

/// بطاقة الآية التي تُشارك كصورة
struct AyahShareCard: View {
    let text: String
    let ayah: Int
    let reference: String

    var body: some View {
        VStack(spacing: 18) {
            EightPointStar(color: Theme.gold, lineWidth: 1.6, showCircle: false)
                .frame(width: 40, height: 40)
            Text(text + " ﴿\(ayah.arabic)﴾")
                .font(Theme.mushaf(25))
                .lineSpacing(14)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(reference)
                .font(Theme.quran(18, bold: true))
                .foregroundStyle(Theme.goldDark)
            Text("القرآن الكريم - almee3")
                .font(.caption)
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 32)
        .frame(width: 390)
        .background(Theme.paper)
        .overlay(RoundedRectangle(cornerRadius: 0).stroke(Theme.frame, lineWidth: 6))
    }
}
