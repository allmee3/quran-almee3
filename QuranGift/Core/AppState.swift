import SwiftUI
import Observation

enum AppTab: Hashable {
    case home, mushaf, listen, qibla, adhkar
}

enum AdhkarMode: String, CaseIterable, Identifiable {
    case morning, evening
    var id: String { rawValue }
    var title: String { self == .morning ? "أذكار الصباح" : "أذكار المساء" }
}

/// حالة التنقل المشتركة بين الشاشات
@MainActor
@Observable
final class AppState {
    var tab: AppTab = .home
    var adhkarMode: AdhkarMode = Calendar.current.component(.hour, from: Date()) < 15 ? .morning : .evening
    /// الصفحة المفتوحة حاليًا في المصحف (١...٦٠٤)
    var mushafPage: Int = max(1, UserDefaults.standard.integer(forKey: Keys.lastPage))
    /// دعاء يتغيّر مع كل فتح للتطبيق
    let launchDua: String = Duas.nextForLaunch()

    func openMushaf(page: Int) {
        mushafPage = min(max(page, 1), QuranStore.pageCount)
        tab = .mushaf
    }
}

/// مفاتيح الإعدادات المحفوظة على الجهاز
enum Keys {
    static let nightMode = "reading.night"
    static let fontSize = "reading.fontSize"
    static let lastPage = "reading.lastPage"
    static let lastSurah = "reading.lastSurah"
    static let lastAyah = "reading.lastAyah"
    static let lastPlayedSurah = "audio.lastSurah"
}
