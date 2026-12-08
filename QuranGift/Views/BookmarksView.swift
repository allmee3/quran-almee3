import SwiftUI

/// قائمة العلامات المحفوظة
struct BookmarksView: View {
    @Environment(QuranStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    private var bookmarks: BookmarkStore { BookmarkStore.shared }

    var body: some View {
        NavigationStack {
            Group {
                if bookmarks.items.isEmpty {
                    ContentUnavailableView {
                        Label("لا توجد علامات", systemImage: "bookmark")
                    } description: {
                        Text("المس أي آية في المصحف ثم اختر «إضافة علامة».")
                    }
                } else {
                    List {
                        ForEach(bookmarks.items) { mark in
                            Button { open(mark) } label: { row(mark) }
                                .buttonStyle(.plain)
                        }
                        .onDelete { bookmarks.remove(atOffsets: $0) }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Theme.ivory)
            .navigationTitle("العلامات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
                if !bookmarks.items.isEmpty {
                    ToolbarItem(placement: .primaryAction) { EditButton() }
                }
            }
        }
    }

    private func row(_ mark: Bookmark) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("سورة \(SurahNames.name(mark.surah)) · الآية \(mark.ayah.arabic)", systemImage: "bookmark.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.goldDark)
                Spacer()
                Text("صفحة \(mark.page.arabic)")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }
            if let text = store.surah(mark.surah)?.ayahs.first(where: { $0.numberInSurah == mark.ayah })?.text {
                Text(text)
                    .font(Theme.mushaf(19))
                    .lineSpacing(6)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func open(_ mark: Bookmark) {
        app.searchTarget = SearchTarget(surah: mark.surah, ayah: mark.ayah)
        app.openMushaf(page: mark.page)
        dismiss()
    }
}
