import SwiftUI

/// تحويل النص العربي إلى صورة بسيطة للمقارنة: بدون تشكيل ولا علامات وقف، والألفات والياء والتاء المربوطة موحّدة
enum ArabicSearch {
    static func normalize(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for s in text.unicodeScalars {
            switch s.value {
            case 0x064B...0x065F, 0x0670, 0x06D6...0x06ED, 0x0640:
                continue // تشكيل، ألف خنجرية، علامات المصحف، التطويل
            case 0x0671, 0x0622, 0x0623, 0x0625:
                out.append("ا")
            case 0x0649:
                out.append("ي")
            case 0x0629:
                out.append("ه")
            default:
                out.append(s)
            }
        }
        return String(out)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// يحوّل الأرقام العربية الهندية (١٢٣) إلى 123
    static func westernDigits(_ text: String) -> String {
        let map: [Character: Character] = ["٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4",
                                           "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9"]
        return String(text.map { map[$0] ?? $0 })
    }
}

/// نتيجة بحث
struct SearchHit: Identifiable, Hashable {
    let surah: Int
    let ayah: Int
    let page: Int
    let text: String
    var id: String { "\(surah):\(ayah)" }
}

/// فهرس البحث: يُبنى مرة واحدة عند أول بحث
@MainActor
@Observable
final class SearchIndex {
    private(set) var ready = false
    @ObservationIgnored private var entries: [(hit: SearchHit, normalized: String)] = []

    func buildIfNeeded(from store: QuranStore) async {
        guard !ready, store.state == .ready else { return }
        let source = store.surahs.flatMap { s in
            s.ayahs.map { SearchHit(surah: s.number, ayah: $0.numberInSurah, page: $0.page, text: $0.text) }
        }
        let built = await Task.detached(priority: .userInitiated) {
            source.map { ($0, ArabicSearch.normalize($0.text)) }
        }.value
        entries = built.map { (hit: $0.0, normalized: $0.1) }
        ready = true
    }

    func search(_ query: String, limit: Int = 200) -> [SearchHit] {
        let q = ArabicSearch.normalize(query)
        guard q.count >= 2 else { return [] }
        let words = q.split(separator: " ").map(String.init)
        var result: [SearchHit] = []
        for e in entries where words.allSatisfy({ e.normalized.contains($0) }) {
            result.append(e.hit)
            if result.count >= limit { break }
        }
        return result
    }
}

/// ما يُفهم من كتابة رقم: آية محددة أو صفحة
enum SearchJump: Hashable {
    case ayah(surah: Int, ayah: Int)
    case page(Int)

    static func parse(_ raw: String) -> SearchJump? {
        let text = ArabicSearch.westernDigits(raw).trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }

        // صفحة 50
        if text.hasPrefix("صفحه") || text.hasPrefix("صفحة") || text.hasPrefix("ص ") {
            let digits = text.filter(\.isNumber)
            if let n = Int(digits), (1...QuranStore.pageCount).contains(n) { return .page(n) }
        }

        // 2:255 أو 2/255 أو 2 255
        let parts = text.split(whereSeparator: { ":/ -،,".contains($0) }).map(String.init)
        if parts.count == 2, let s = Int(parts[0]), let a = Int(parts[1]), (1...114).contains(s), a >= 1 {
            return .ayah(surah: s, ayah: a)
        }

        // البقرة 255
        if let a = Int(parts.last ?? ""), parts.count >= 2 {
            let name = ArabicSearch.normalize(parts.dropLast().joined(separator: " "))
            let bare = name.hasPrefix("سوره ") ? String(name.dropFirst(5)) : name
            if let index = SurahNames.all.firstIndex(where: { ArabicSearch.normalize($0) == bare }), a >= 1 {
                return .ayah(surah: index + 1, ayah: a)
            }
        }
        return nil
    }
}

struct SearchView: View {
    @Environment(QuranStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var index = SearchIndex()
    @State private var query = ""
    @State private var hits: [SearchHit] = []

    private var jump: SearchJump? { SearchJump.parse(query) }

    var body: some View {
        NavigationStack {
            Group {
                if store.state != .ready {
                    ContentUnavailableView("المصحف قيد التجهيز", systemImage: "hourglass",
                                           description: Text("افتح المصحف مرة مع الاتصال بالإنترنت، ثم يعمل البحث بدونه."))
                } else if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    tips
                } else {
                    results
                }
            }
            .background(Theme.ivory)
            .navigationTitle("البحث في القرآن")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "كلمة من الآية، أو 2:255، أو صفحة 50")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
            }
            .task { await index.buildIfNeeded(from: store) }
            .task(id: query) {
                // انتظار بسيط حتى يتوقف المستخدم عن الكتابة
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                await index.buildIfNeeded(from: store)
                hits = index.search(query)
            }
        }
    }

    private var tips: some View {
        List {
            Section("أمثلة") {
                tipRow("إياك نعبد", "ابحث بكلمات من الآية بدون تشكيل")
                tipRow("2:255", "رقم السورة ثم رقم الآية")
                tipRow("البقرة 255", "اسم السورة ثم رقم الآية")
                tipRow("صفحة 50", "الانتقال إلى صفحة في المصحف")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private func tipRow(_ example: String, _ note: String) -> some View {
        Button {
            query = example
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(example).font(.headline).foregroundStyle(Theme.navy)
                Text(note).font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }

    private var results: some View {
        List {
            if let jump {
                Section {
                    Button { open(jump) } label: {
                        Label(jumpTitle(jump), systemImage: "arrow.uturn.backward.circle.fill")
                            .font(.headline)
                            .foregroundStyle(Theme.navy)
                    }
                }
            }

            Section {
                if hits.isEmpty {
                    Text(index.ready ? "لا توجد آيات بهذه الكلمات" : "جارٍ تجهيز البحث…")
                        .foregroundStyle(Theme.muted)
                } else {
                    ForEach(hits) { hit in
                        Button { open(hit) } label: { row(hit) }
                            .buttonStyle(.plain)
                    }
                }
            } header: {
                if !hits.isEmpty {
                    Text(hits.count >= 200 ? "أول ٢٠٠ نتيجة" : "\(hits.count.arabic) نتيجة")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private func row(_ hit: SearchHit) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("سورة \(SurahNames.name(hit.surah)) · الآية \(hit.ayah.arabic)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.goldDark)
                Spacer()
                Text("صفحة \(hit.page.arabic)")
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }
            Text(hit.text)
                .font(Theme.mushaf(19))
                .lineSpacing(6)
                .foregroundStyle(Theme.ink)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func jumpTitle(_ jump: SearchJump) -> String {
        switch jump {
        case .ayah(let s, let a): return "اذهب إلى سورة \(SurahNames.name(s)) · الآية \(a.arabic)"
        case .page(let p): return "اذهب إلى صفحة \(p.arabic)"
        }
    }

    private func open(_ jump: SearchJump) {
        switch jump {
        case .page(let p):
            app.searchTarget = nil
            app.openMushaf(page: p)
        case .ayah(let s, let a):
            guard let surah = store.surah(s) else { return }
            let ayah = surah.ayahs.first(where: { $0.numberInSurah == a }) ?? surah.ayahs.last
            guard let ayah else { return }
            app.searchTarget = SearchTarget(surah: s, ayah: ayah.numberInSurah)
            app.openMushaf(page: ayah.page)
        }
        dismiss()
    }

    private func open(_ hit: SearchHit) {
        app.searchTarget = SearchTarget(surah: hit.surah, ayah: hit.ayah)
        app.openMushaf(page: hit.page)
        dismiss()
    }
}
