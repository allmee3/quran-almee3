import Foundation
import Observation

/// علامة على آية يحفظها المستخدم
struct Bookmark: Codable, Identifiable, Hashable {
    let surah: Int
    let ayah: Int
    let page: Int
    let date: Date
    var id: String { "\(surah):\(ayah)" }
}

/// العلامات المحفوظة على الجهاز، الأحدث أولًا
@MainActor
@Observable
final class BookmarkStore {
    static let shared = BookmarkStore()

    private(set) var items: [Bookmark] = []
    @ObservationIgnored private let key = "bookmarks.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([Bookmark].self, from: data) {
            items = saved
        }
    }

    func contains(surah: Int, ayah: Int) -> Bool {
        items.contains { $0.surah == surah && $0.ayah == ayah }
    }

    /// يضيف العلامة إن لم تكن موجودة، ويزيلها إن كانت
    func toggle(surah: Int, ayah: Int, page: Int) {
        if let i = items.firstIndex(where: { $0.surah == surah && $0.ayah == ayah }) {
            items.remove(at: i)
        } else {
            items.insert(Bookmark(surah: surah, ayah: ayah, page: page, date: Date()), at: 0)
        }
        save()
    }

    func remove(atOffsets offsets: IndexSet) {
        items.remove(atOffsets: offsets)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
