import SwiftUI

/// اختيار القارئ من جميع قرّاء موقع mp3quran
struct ReciterPickerView: View {
    @Environment(ReciterStore.self) private var reciters
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var filtered: [Reciter] {
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return reciters.all }
        return reciters.all.filter {
            $0.name.localizedStandardContains(q) || $0.riwaya.localizedStandardContains(q)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if reciters.all.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .background(Theme.ivory)
            .navigationTitle("اختر القارئ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                }
            }
            .task { await reciters.refresh() }
        }
    }

    private var list: some View {
        List {
            Section {
                row(current: true, reciters.selected)
            } header: {
                Text("القارئ الحالي")
            }

            Section {
                ForEach(filtered) { r in
                    row(current: false, r)
                }
            } header: {
                Text("جميع القرّاء · \(reciters.all.count)")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "ابحث باسم القارئ أو الرواية")
        .overlay {
            if !search.isEmpty && filtered.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
        .refreshable { await reciters.refresh(force: true) }
    }

    private func isSelected(_ r: Reciter) -> Bool {
        r.server == reciters.selected.server
            || (r.name == reciters.selected.name && r.riwaya == reciters.selected.riwaya)
    }

    private func row(current: Bool, _ r: Reciter) -> some View {
        let selected = isSelected(r)
        return Button {
            reciters.select(r)
            if !current { dismiss() }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "person.wave.2")
                    .font(.body)
                    .foregroundStyle(selected ? .white : Theme.navy)
                    .frame(width: 40, height: 40)
                    .background(selected ? Theme.navyFill : Theme.navySoft, in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(r.name)
                        .font(Theme.quran(20, bold: true))
                        .foregroundStyle(Theme.ink)
                    Text(r.isComplete ? r.riwaya : "\(r.riwaya) · \(r.surahs.count) سورة")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if selected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.navy)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var emptyState: some View {
        if reciters.isLoading {
            ProgressView("جارٍ تحميل قائمة القرّاء")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView {
                Label("لا توجد قائمة", systemImage: "wifi.slash")
            } description: {
                Text(reciters.errorMessage ?? "تعذّر تحميل قائمة القرّاء.")
            } actions: {
                Button("حاول مرة أخرى") {
                    Task { await reciters.refresh(force: true) }
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}
