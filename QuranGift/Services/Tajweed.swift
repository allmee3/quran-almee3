import SwiftUI
import Observation

/// أحكام التجويد السبعة التي تُلوَّن في المصحف
enum TajweedRule: CaseIterable, Identifiable {
    case ghunna, qalqala, lazim, wajib, jaiz, tabii, silent
    var id: Self { self }

    var title: String {
        switch self {
        case .ghunna: return "غنّة وإخفاء وإدغام بغنّة وإقلاب"
        case .qalqala: return "قلقلة"
        case .lazim: return "مدّ لازم ٦"
        case .wajib: return "مدّ واجب ٤–٥"
        case .jaiz: return "مدّ جائز ٢–٦"
        case .tabii: return "مدّ طبيعي ٢"
        case .silent: return "لا يُلفظ"
        }
    }

    /// ألوان أفتح قليلًا في الليل لتبقى واضحة على الخلفية الداكنة
    func color(night: Bool) -> Color {
        switch self {
        case .ghunna: return Color(hex: night ? 0x5CC97A : 0x1E8E3E)
        case .qalqala: return Color(hex: night ? 0x7FB2FF : 0x1F6FD1)
        case .lazim: return Color(hex: night ? 0xFF7A7A : 0xD32F2F)
        case .wajib: return Color(hex: night ? 0xF48FB1 : 0xC2185B)
        case .jaiz: return Color(hex: night ? 0xFFB454 : 0xE07B00)
        case .tabii: return Color(hex: night ? 0xD9B45E : 0xA0781E)
        case .silent: return Color(hex: night ? 0x6F7B8C : 0x9AA0A6)
        }
    }

    /// رموز الأحكام في نص «quran-tajweed»
    static func from(code: Character) -> TajweedRule? {
        switch code {
        case "g", "f", "c", "a", "w", "i": return .ghunna
        case "q": return .qalqala
        case "m": return .lazim
        case "o": return .wajib
        case "p": return .jaiz
        case "n": return .tabii
        case "h", "s", "l", "u", "d", "b": return .silent
        default: return nil
        }
    }
}

/// قطعة من نص الآية، ملوّنة بحكم أو بدون
struct TajweedSegment: Sendable {
    var text: String
    var rule: TajweedRule?
}

enum TajweedParser {
    /// يحوّل «بِسْمِ [h:1[ٱ]للَّهِ» إلى قطع: نص عادي وقطع ملوّنة.
    /// يعمل على الرموز (Unicode scalars) لأن الحركة بعد «[» أو «]» تلتصق بها في الحروف المركّبة.
    static func segments(_ source: String, dropBasmala: Bool) -> [TajweedSegment] {
        let u = Array(source.unicodeScalars)
        var result: [TajweedSegment] = []
        var plain = String.UnicodeScalarView()
        func flush() {
            if !plain.isEmpty { result.append(TajweedSegment(text: String(plain), rule: nil)); plain = String.UnicodeScalarView() }
        }
        var i = 0
        while i < u.count {
            // الصيغة: [رمز(:رقم)?[نص]
            if u[i] == "[", i + 1 < u.count, let rule = TajweedRule.from(code: Character(u[i + 1])),
               let open = u[(i + 2)...].firstIndex(of: "["),
               let close = u[(open + 1)...].firstIndex(of: "]") {
                let between = u[(i + 2)..<open]
                if between.isEmpty || (between.first == ":" && between.dropFirst().allSatisfy { $0.value >= 48 && $0.value <= 57 }) {
                    flush()
                    var inner = String.UnicodeScalarView()
                    inner.append(contentsOf: u[(open + 1)..<close])
                    result.append(TajweedSegment(text: String(inner), rule: rule))
                    i = close + 1
                    continue
                }
            }
            plain.append(u[i])
            i += 1
        }
        flush()
        return dropBasmala ? removingBasmala(result) : result
    }

    /// أول آية في السورة قد تبدأ بالبسملة، وهي تُعرض فوق السورة، فتُحذف من الآية
    private static func removingBasmala(_ segs: [TajweedSegment]) -> [TajweedSegment] {
        let full = segs.map(\.text).joined()
        let words = full.split(separator: " ", omittingEmptySubsequences: true)
        guard words.count > 4 else { return segs }
        let letters = CharacterSet.letters.subtracting(.nonBaseCharacters)
        let first = String(String.UnicodeScalarView(String(words[0]).unicodeScalars.filter { letters.contains($0) }))
        guard first.hasPrefix("بسم") else { return segs }

        // عدد الرموز حتى بداية الكلمة الخامسة (بالرموز لا بالحروف المركّبة، لأن الحركة قد تبدأ قطعة)
        var spaces = 0
        var cut = 0
        var seenWord = false
        for scalar in full.unicodeScalars {
            if scalar == " " {
                if seenWord { spaces += 1; seenWord = false }
            } else {
                if spaces == 4 { break }
                seenWord = true
            }
            cut += 1
        }
        var remaining = cut
        var out: [TajweedSegment] = []
        for seg in segs {
            let scalars = seg.text.unicodeScalars
            if remaining >= scalars.count {
                remaining -= scalars.count
                continue
            }
            var s = seg
            if remaining > 0 {
                s.text = String(String.UnicodeScalarView(scalars.dropFirst(remaining)))
                remaining = 0
            }
            out.append(s)
        }
        return out
    }
}

/// نص المصحف بعلامات التجويد: يُحمَّل مرة واحدة ثم يعمل بدون إنترنت
@MainActor
@Observable
final class TajweedStore {
    static let shared = TajweedStore()
    enum LoadState: Equatable { case idle, loading, ready, failed }

    private(set) var state: LoadState = .idle
    @ObservationIgnored private var texts: [String] = []

    nonisolated static let ayahCount = 6236
    nonisolated static let sourceURL = URL(string: "https://api.alquran.cloud/v1/quran/quran-tajweed")!

    private struct Response: Decodable {
        struct Payload: Decodable { let surahs: [SurahItem] }
        struct SurahItem: Decodable { let ayahs: [AyahItem] }
        struct AyahItem: Decodable { let number: Int; let text: String }
        let data: Payload
    }

    nonisolated static var cacheURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("quran-tajweed.json")
    }

    /// نص الآية برقمها في المصحف كله (١...٦٢٣٦)
    func text(number: Int) -> String? {
        guard texts.indices.contains(number - 1) else { return nil }
        let t = texts[number - 1]
        return t.isEmpty ? nil : t
    }

    func loadIfNeeded() async {
        guard state == .idle || state == .failed else { return }
        state = .loading
        let loaded = await Self.load()
        if let loaded {
            texts = loaded
            state = .ready
        } else {
            state = .failed
        }
    }

    private nonisolated static func load() async -> [String]? {
        await Task.detached(priority: .utility) { () -> [String]? in
            let url = Self.cacheURL
            if let data = try? Data(contentsOf: url),
               let saved = try? JSONDecoder().decode([String].self, from: data),
               saved.count == Self.ayahCount {
                return saved
            }
            guard let fetched = try? await URLSession.shared.data(from: Self.sourceURL),
                  (fetched.1 as? HTTPURLResponse)?.statusCode == 200,
                  let decoded = try? JSONDecoder().decode(Response.self, from: fetched.0) else { return nil }
            var all = Array(repeating: "", count: Self.ayahCount)
            for surah in decoded.data.surahs {
                for ayah in surah.ayahs where (1...Self.ayahCount).contains(ayah.number) {
                    all[ayah.number - 1] = ayah.text
                }
            }
            guard all.filter({ !$0.isEmpty }).count == Self.ayahCount else { return nil }
            if let encoded = try? JSONEncoder().encode(all) {
                try? encoded.write(to: url, options: .atomic)
                var u = url
                var values = URLResourceValues()
                values.isExcludedFromBackup = true
                try? u.setResourceValues(values)
            }
            return all
        }.value
    }
}

/// قائمة ألوان التجويد المنسدلة: تشغيل/إطفاء ودليل الألوان
struct TajweedMenu: View {
    @Binding var isOn: Bool
    let night: Bool
    private var store: TajweedStore { TajweedStore.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: $isOn) {
                Text("إظهار ألوان التجويد")
                    .font(.subheadline.weight(.semibold))
            }
            .tint(Color(hex: 0x34A853))
            .frame(minHeight: 44)

            if isOn {
                switch store.state {
                case .loading:
                    Label("جارٍ تجهيز الألوان لأول مرة…", systemImage: "arrow.down.circle")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                case .failed:
                    HStack {
                        Text("تعذّر التحميل، يحتاج الإنترنت أول مرة.")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                        Spacer()
                        Button("أعد المحاولة") { Task { await store.loadIfNeeded() } }
                            .font(.caption.weight(.semibold))
                    }
                default:
                    EmptyView()
                }
            }

            Divider().padding(.vertical, 4)

            ForEach(TajweedRule.allCases) { rule in
                HStack(spacing: 10) {
                    Circle()
                        .fill(rule.color(night: night))
                        .frame(width: 12, height: 12)
                    Text(rule.title)
                        .font(.subheadline)
                        .foregroundStyle(Theme.ink)
                }
                .frame(minHeight: 30)
                .opacity(isOn ? 1 : 0.45)
            }
        }
        .padding(16)
        .frame(width: 290)
    }
}
