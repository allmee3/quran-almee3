import Foundation
import Observation

struct Ayah: Codable, Hashable, Identifiable {
    let number: Int          // رقم الآية في المصحف كله
    let text: String
    let numberInSurah: Int
    let juz: Int
    let page: Int
    var id: Int { number }
}

struct Surah: Codable, Identifiable {
    let number: Int
    let name: String
    let revelationType: String
    let ayahs: [Ayah]
    var id: Int { number }

    var plainName: String { SurahNames.name(number) }
    var revelationArabic: String { revelationType == "Meccan" ? "مكية" : "مدنية" }
}

/// آية ضمن صفحة من صفحات المصحف
struct PageAyah: Identifiable, Hashable {
    let surah: Int
    let ayah: Ayah
    var id: Int { ayah.number }
}

/// يحمّل نص المصحف (الرسم العثماني) مرة واحدة من الإنترنت ثم يحفظه على الجهاز
/// فيعمل المصحف بعدها بدون إنترنت.
@MainActor
@Observable
final class QuranStore {
    enum LoadState: Equatable { case idle, loading, ready, failed }

    nonisolated static let pageCount = 604
    nonisolated static let sourceURL = URL(string: "https://api.alquran.cloud/v1/quran/quran-uthmani")!

    private(set) var state: LoadState = .idle
    private(set) var surahs: [Surah] = []
    private(set) var pages: [[PageAyah]] = []

    private struct Response: Codable {
        struct Payload: Codable { let surahs: [Surah] }
        let data: Payload
    }

    private struct Built: Sendable {
        let surahs: [Surah]
        let pages: [[PageAyah]]
    }

    nonisolated static var cacheURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("quran-uthmani.json")
    }

    func loadIfNeeded() async {
        guard state != .ready, state != .loading else { return }
        state = .loading
        do {
            let cacheURL = Self.cacheURL
            var data: Data
            var fromNetwork = false
            if let cached = try? Data(contentsOf: cacheURL) {
                data = cached
            } else {
                let (d, response) = try await URLSession.shared.data(from: Self.sourceURL)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                data = d
                fromNetwork = true
            }

            let built: Built
            do {
                built = try await Self.build(from: data)
            } catch {
                // ملف محفوظ تالف: احذفه وأعد التحميل
                try? FileManager.default.removeItem(at: cacheURL)
                guard !fromNetwork else { throw error }
                let (d, _) = try await URLSession.shared.data(from: Self.sourceURL)
                data = d
                fromNetwork = true
                built = try await Self.build(from: data)
            }

            if fromNetwork {
                try? data.write(to: cacheURL, options: .atomic)
                var url = cacheURL
                var values = URLResourceValues()
                values.isExcludedFromBackup = true
                try? url.setResourceValues(values)
            }

            surahs = built.surahs
            pages = built.pages
            state = .ready
        } catch {
            state = .failed
        }
    }

    func retry() async {
        state = .idle
        await loadIfNeeded()
    }

    private nonisolated static func build(from data: Data) async throws -> Built {
        try await Task.detached(priority: .userInitiated) {
            let decoded = try JSONDecoder().decode(Response.self, from: data)
            var pages = Array(repeating: [PageAyah](), count: QuranStore.pageCount)
            for surah in decoded.data.surahs {
                for ayah in surah.ayahs where (1...QuranStore.pageCount).contains(ayah.page) {
                    pages[ayah.page - 1].append(PageAyah(surah: surah.number, ayah: ayah))
                }
            }
            guard decoded.data.surahs.count == 114 else { throw URLError(.cannotParseResponse) }
            return Built(surahs: decoded.data.surahs, pages: pages)
        }.value
    }

    // MARK: - مساعدات

    func ayahs(onPage page: Int) -> [PageAyah] {
        // قبل تجهيز المصحف تكون القائمة فارغة: لا تُنشئ مدى 1...0 لأنه يُسقط التطبيق
        guard pages.indices.contains(page - 1) else { return [] }
        return pages[page - 1]
    }

    func firstPage(ofSurah number: Int) -> Int {
        guard surahs.indices.contains(number - 1) else { return 1 }
        return surahs[number - 1].ayahs.first?.page ?? 1
    }

    func surah(_ number: Int) -> Surah? {
        guard surahs.indices.contains(number - 1) else { return nil }
        return surahs[number - 1]
    }

    /// نص الآية للعرض: تُفصل البسملة عن أول آية في السور (عدا الفاتحة والتوبة)
    /// لأنها تُعرض مستقلة أعلى السورة.
    nonisolated static func displayText(_ item: PageAyah) -> String {
        guard item.ayah.numberInSurah == 1, item.surah != 1, item.surah != 9 else { return item.ayah.text }
        let words = item.ayah.text.split(separator: " ", omittingEmptySubsequences: true)
        guard words.count > 4 else { return item.ayah.text }
        let baseLetters = CharacterSet.letters.subtracting(.nonBaseCharacters)
        let scalars = String(words[0]).unicodeScalars.filter { baseLetters.contains($0) }
        let plain = String(String.UnicodeScalarView(scalars))
        if plain.hasPrefix("بسم") {
            return words.dropFirst(4).joined(separator: " ")
        }
        return item.ayah.text
    }
}
