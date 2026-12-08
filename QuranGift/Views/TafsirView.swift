import SwiftUI

/// تفسير آية من التفسير الميسر
struct TafsirItem: Identifiable, Codable, Hashable {
    let surah: Int
    let ayah: Int
    let text: String
    var id: String { "\(surah):\(ayah)" }
}

/// يجلب التفسير الميسر لصفحة من المصحف، ويحفظه على الجهاز ليعمل بعدها بدون إنترنت
enum TafsirService {
    private struct Response: Decodable {
        struct Payload: Decodable { let ayahs: [APIAyah] }
        struct APIAyah: Decodable {
            let numberInSurah: Int
            let text: String
            let surah: SurahRef
        }
        struct SurahRef: Decodable { let number: Int }
        let data: Payload
    }

    private static func cacheURL(page: Int) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Tafsir", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("page-\(page).json")
    }

    static func load(page: Int) async throws -> [TafsirItem] {
        let cache = cacheURL(page: page)
        if let data = try? Data(contentsOf: cache),
           let items = try? JSONDecoder().decode([TafsirItem].self, from: data), !items.isEmpty {
            return items
        }
        let url = URL(string: "https://api.alquran.cloud/v1/page/\(page)/ar.muyassar")!
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        let items = decoded.data.ayahs.map {
            TafsirItem(surah: $0.surah.number, ayah: $0.numberInSurah, text: $0.text)
        }
        if let encoded = try? JSONEncoder().encode(items) {
            try? encoded.write(to: cache, options: .atomic)
        }
        return items
    }
}

/// تفسير آيات الصفحة الحالية
struct TafsirView: View {
    let page: Int
    @Environment(\.dismiss) private var dismiss
    @State private var items: [TafsirItem] = []
    @State private var failed = false
    @State private var loading = true

    var body: some View {
        NavigationStack {
            Group {
                if loading {
                    ProgressView("جارٍ تحميل التفسير")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if failed {
                    ContentUnavailableView {
                        Label("تعذّر تحميل التفسير", systemImage: "wifi.slash")
                    } description: {
                        Text("يحتاج الإنترنت أول مرة لكل صفحة، ثم يعمل بدونه.")
                    } actions: {
                        Button("حاول مرة أخرى") { Task { await load() } }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List(items) { item in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("سورة \(SurahNames.name(item.surah)) · الآية \(item.ayah.arabic)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.goldDark)
                            Text(item.text)
                                .font(.body)
                                .lineSpacing(6)
                                .foregroundStyle(Theme.ink)
                        }
                        .padding(.vertical, 6)
                        .listRowBackground(Theme.ivory)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Theme.ivory)
            .navigationTitle("التفسير الميسر · صفحة \(page.arabic)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
            }
            .task { await load() }
        }
    }

    private func load() async {
        loading = true
        failed = false
        do {
            items = try await TafsirService.load(page: page)
        } catch {
            failed = true
        }
        loading = false
    }
}
