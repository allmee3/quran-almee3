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

/// اقتراح سورة (وآية إن كُتب رقمها)
struct SurahSuggestion: Identifiable, Hashable {
    let surah: Int
    let ayah: Int?
    var id: String { "\(surah)-\(ayah ?? 0)" }
}

/// البحث السريع: اسم السورة أو رقمها ثم رقم الآية، مثل «البقره 214» أو «2 214» أو «الكهف»
enum QuickFind {
    /// «صفحة 50»
    static func page(_ raw: String) -> Int? {
        let text = ArabicSearch.normalize(ArabicSearch.westernDigits(raw))
        guard text.hasPrefix("صفحه") else { return nil }
        guard let n = Int(text.filter(\.isNumber)), (1...QuranStore.pageCount).contains(n) else { return nil }
        return n
    }

    static func hasDigits(_ raw: String) -> Bool {
        ArabicSearch.westernDigits(raw).contains(where: \.isNumber)
    }

    static func suggestions(_ raw: String) -> [SurahSuggestion] {
        guard page(raw) == nil else { return [] }
        let text = ArabicSearch.normalize(ArabicSearch.westernDigits(raw))
        let numbers = text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        var name = String(text.filter { !$0.isNumber && !":/-،,.؛".contains($0) })
            .trimmingCharacters(in: .whitespaces)
        if name.hasPrefix("سوره") {
            name = String(name.dropFirst(4)).trimmingCharacters(in: .whitespaces)
        }
        let key = compact(name)

        // أرقام فقط: «2» أو «2 214» أو «2:214»
        if key.isEmpty {
            guard let s = numbers.first, (1...114).contains(s) else { return [] }
            return [SurahSuggestion(surah: s, ayah: numbers.dropFirst().first)]
        }

        let ayah = numbers.first
        var exact: [Int] = [], prefix: [Int] = [], contains: [Int] = []
        for (i, title) in SurahNames.all.enumerated() {
            let t = compact(ArabicSearch.normalize(title))
            if t == key { exact.append(i + 1) }
            else if t.hasPrefix(key) { prefix.append(i + 1) }
            else if key.count >= 2, t.contains(key) { contains.append(i + 1) }
        }
        return (exact + prefix + contains).prefix(6).map { SurahSuggestion(surah: $0, ayah: ayah) }
    }

    /// بدون مسافات ولا «ال» في البداية، حتى تتطابق «بقره» و«البقرة» و«آل عمران» و«العمران»
    static func compact(_ s: String) -> String {
        var t = s.replacingOccurrences(of: " ", with: "")
        if t.hasPrefix("ال"), t.count > 2 { t.removeFirst(2) }
        return t
    }
}

struct SearchView: View {
    @Environment(QuranStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var index = SearchIndex()
    @State private var query = ""
    @State private var hits: [SearchHit] = []

    private var suggestions: [SurahSuggestion] { QuickFind.suggestions(query) }
    private var pageJump: Int? { QuickFind.page(query) }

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
                        prompt: "اسم السورة أو رقمها ثم الآية، أو كلمات من الآية")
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
                // عند كتابة رقم فالمقصود سورة وآية، لا كلمات
                hits = QuickFind.hasDigits(query) ? [] : index.search(query)
            }
        }
    }

    private var tips: some View {
        List {
            Section("أمثلة") {
                tipRow("البقرة 214", "اسم السورة ثم رقم الآية")
                tipRow("2 214", "رقم السورة ثم رقم الآية")
                tipRow("الكهف", "اسم السورة وحده يفتح أولها")
                tipRow("إياك نعبد", "جزء من الآية، بدون تشكيل")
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
            if let p = pageJump {
                Section {
                    Button { openPage(p) } label: {
                        Label("اذهب إلى صفحة \(p.arabic)", systemImage: "book.pages")
                            .font(.headline)
                            .foregroundStyle(Theme.navy)
                    }
                }
            }

            if !suggestions.isEmpty {
                Section("السور") {
                    ForEach(suggestions) { item in
                        Button { open(item) } label: { suggestionRow(item) }
                            .buttonStyle(.plain)
                    }
                }
            }

            if !QuickFind.hasDigits(query) {
            Section {
                if hits.isEmpty {
                    if suggestions.isEmpty {
                        Text(index.ready ? "لا توجد آيات بهذه الكلمات" : "جارٍ تجهيز البحث…")
                            .foregroundStyle(Theme.muted)
                    }
                } else {
                    ForEach(hits) { hit in
                        Button { open(hit) } label: { row(hit) }
                            .buttonStyle(.plain)
                    }
                }
            } header: {
                if !hits.isEmpty {
                    Text(hits.count >= 200 ? "أول ٢٠٠ آية" : "آيات فيها الكلمات: \(hits.count.arabic)")
                }
            }
            }
            if QuickFind.hasDigits(query), suggestions.isEmpty, pageJump == nil {
                Text("اكتب اسم السورة أو رقمها (١–١١٤) ثم رقم الآية")
                    .foregroundStyle(Theme.muted)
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

    /// الآية المطلوبة بعد ضبطها على عدد آيات السورة
    private func resolvedAyah(_ item: SurahSuggestion) -> Ayah? {
        guard let a = item.ayah, let surah = store.surah(item.surah) else { return nil }
        return surah.ayahs.first(where: { $0.numberInSurah == a }) ?? surah.ayahs.last
    }

    private func suggestionRow(_ item: SurahSuggestion) -> some View {
        let count = store.surah(item.surah)?.ayahs.count ?? 0
        return HStack(alignment: .top, spacing: 12) {
            Text(item.surah.arabic)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.goldDark)
                .frame(width: 38, height: 38)
                .background(Circle().stroke(Theme.gold.opacity(0.6), lineWidth: 1.5))
            VStack(alignment: .leading, spacing: 4) {
                if let ayah = resolvedAyah(item) {
                    Text("سورة \(SurahNames.name(item.surah)) · الآية \(ayah.numberInSurah.arabic)")
                        .font(.headline)
                        .foregroundStyle(Theme.navy)
                    if let a = item.ayah, a > count {
                        Text("عدد آياتها \(count.arabic) فقط، فهذه آخر آية")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                    Text(ayah.text)
                        .font(Theme.mushaf(19))
                        .lineSpacing(6)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text("سورة \(SurahNames.name(item.surah))")
                        .font(.headline)
                        .foregroundStyle(Theme.navy)
                    Text("\(count.arabic) آية · تبدأ صفحة \(store.firstPage(ofSurah: item.surah).arabic)")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func openPage(_ p: Int) {
        app.searchTarget = nil
        app.openMushaf(page: p)
        dismiss()
    }

    private func open(_ item: SurahSuggestion) {
        if let ayah = resolvedAyah(item) {
            app.searchTarget = SearchTarget(surah: item.surah, ayah: ayah.numberInSurah)
            app.openMushaf(page: ayah.page)
        } else {
            app.searchTarget = nil
            app.openMushaf(page: store.firstPage(ofSurah: item.surah))
        }
        dismiss()
    }

    private func open(_ hit: SearchHit) {
        app.searchTarget = SearchTarget(surah: hit.surah, ayah: hit.ayah)
        app.openMushaf(page: hit.page)
        dismiss()
    }
}
