import Foundation
import Observation

/// قارئ برواية معيّنة. كل سورة ملف باسم رقمها من ثلاث خانات داخل مجلد القارئ: 001.mp3 ... 114.mp3
struct Reciter: Codable, Hashable, Identifiable {
    /// رقم المصحف في موقع mp3quran (القارئ الواحد قد يكون له أكثر من رواية)
    let id: Int
    let name: String
    let riwaya: String
    let server: String
    let surahs: [Int]

    /// الافتراضي عند أول فتح للتطبيق: الشيخ ياسر الدوسري
    static let yasser = Reciter(
        id: 0,
        name: "ياسر الدوسري",
        riwaya: "حفص عن عاصم - مرتل",
        server: "https://server11.mp3quran.net/yasser/",
        surahs: Array(1...114)
    )

    func remoteURL(for surah: Int) -> URL {
        let base = server.hasSuffix("/") ? server : server + "/"
        return URL(string: base + String(format: "%03d.mp3", surah))!
    }

    func has(_ surah: Int) -> Bool { surahs.contains(surah) }

    var isComplete: Bool { surahs.count >= 114 }

    /// اسم مجلد التحميلات الخاص بهذا القارئ وروايته
    var folderName: String {
        let path = URL(string: server)?.path ?? server
        let cleaned = path.split(separator: "/").joined(separator: "_")
        return cleaned.isEmpty ? "reciter_\(id)" : cleaned
    }
}

/// قائمة القرّاء من موقع mp3quran، واختيار المستخدم
@MainActor
@Observable
final class ReciterStore {
    static let shared = ReciterStore()

    private(set) var all: [Reciter] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var selected: Reciter

    private static let apiURL = URL(string: "https://www.mp3quran.net/api/v3/reciters?language=ar")!
    private static let selectedKey = "audio.reciter"

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.selectedKey),
           let saved = try? JSONDecoder().decode(Reciter.self, from: data) {
            selected = saved
        } else {
            selected = .yasser
        }
        if let cached = try? Data(contentsOf: Self.cacheURL),
           let list = try? JSONDecoder().decode([Reciter].self, from: cached) {
            all = list
        }
    }

    nonisolated private static var cacheURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("reciters.json")
    }

    func select(_ reciter: Reciter) {
        guard reciter != selected else { return }
        selected = reciter
        if let data = try? JSONEncoder().encode(reciter) {
            UserDefaults.standard.set(data, forKey: Self.selectedKey)
        }
        DownloadManager.shared.reciterChanged()
        AudioManager.shared.reciterChanged()
    }

    /// يحدّث القائمة من الإنترنت (مرة في كل فتح للتطبيق تكفي)
    func refresh(force: Bool = false) async {
        guard !isLoading, force || all.isEmpty || !refreshedThisLaunch else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let (data, response) = try await URLSession.shared.data(from: Self.apiURL)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let list = try Self.parse(data)
            guard !list.isEmpty else { throw URLError(.cannotParseResponse) }
            all = list
            refreshedThisLaunch = true
            try? JSONEncoder().encode(list).write(to: Self.cacheURL, options: .atomic)
        } catch {
            if all.isEmpty {
                errorMessage = "تعذّر تحميل قائمة القرّاء. تأكد من الاتصال بالإنترنت."
            }
        }
    }

    @ObservationIgnored private var refreshedThisLaunch = false

    // MARK: - قراءة رد الموقع

    private struct APIResponse: Decodable {
        let reciters: [APIReciter]
    }

    private struct APIReciter: Decodable {
        let id: Int
        let name: String
        let moshaf: [APIMoshaf]
    }

    private struct APIMoshaf: Decodable {
        let id: Int
        let name: String
        let server: String
        let surah_list: String
    }

    nonisolated private static func parse(_ data: Data) throws -> [Reciter] {
        let response = try JSONDecoder().decode(APIResponse.self, from: data)
        var result: [Reciter] = []
        for r in response.reciters {
            for m in r.moshaf {
                let surahs = m.surah_list
                    .split(separator: ",")
                    .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                    .filter { (1...114).contains($0) }
                guard !surahs.isEmpty, URL(string: m.server) != nil else { continue }
                result.append(Reciter(
                    id: m.id,
                    name: r.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    riwaya: m.name.trimmingCharacters(in: .whitespacesAndNewlines),
                    server: m.server,
                    surahs: surahs.sorted()
                ))
            }
        }
        return result.sorted {
            $0.name.compare($1.name, locale: Locale(identifier: "ar")) == .orderedAscending
        }
    }
}
