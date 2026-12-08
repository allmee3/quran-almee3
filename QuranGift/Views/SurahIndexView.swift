import SwiftUI

/// فهرس السور: الانتقال إلى أول صفحة في أي سورة
struct SurahIndexView: View {
    @Environment(QuranStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var numbers: [Int] {
        let all = Array(1...114)
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all }
        return all.filter { SurahNames.name($0).contains(q) || String($0) == q }
    }

    var body: some View {
        NavigationStack {
            List(numbers, id: \.self) { n in
                Button {
                    app.mushafPage = store.firstPage(ofSurah: n)
                    dismiss()
                } label: {
                    HStack(spacing: 14) {
                        Text(n.arabic)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.goldText)
                            .frame(width: 38, height: 38)
                            .background(Theme.sand, in: RoundedRectangle(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(SurahNames.name(n))
                                .font(Theme.quran(20, bold: true))
                                .foregroundStyle(Theme.ink)
                            if let surah = store.surah(n) {
                                Text("\(surah.revelationArabic) · \(surah.ayahs.count.arabic) آية · صفحة \(store.firstPage(ofSurah: n).arabic)")
                                    .font(.caption)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(Theme.ivory)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.ivory)
            .searchable(text: $query, prompt: "ابحث عن سورة")
            .navigationTitle("فهرس السور")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
            }
        }
    }
}
