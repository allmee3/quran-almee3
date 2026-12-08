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

/// آية مختارة من نتائج البحث
struct SearchTarget: Equatable {
    let surah: Int
    let ayah: Int
}

/// حالة التنقل المشتركة بين الشاشات
@MainActor
@Observable
final class AppState {
    var tab: AppTab = AppState.initialTab

    /// «-screenshotTab mushaf» عند التشغيل من المحاكي لالتقاط صور المتجر
    private static var initialTab: AppTab {
        switch UserDefaults.standard.string(forKey: "screenshotTab") {
        case "mushaf": return .mushaf
        case "listen": return .listen
        case "qibla": return .qibla
        case "adhkar": return .adhkar
        default: return .home
        }
    }
    var adhkarMode: AdhkarMode = Calendar.current.component(.hour, from: Date()) < 15 ? .morning : .evening
    /// الصفحة المفتوحة حاليًا في المصحف (١...٦٠٤)
    var mushafPage: Int = max(1, UserDefaults.standard.integer(forKey: Keys.lastPage))
    /// دعاء يتغيّر مع كل فتح للتطبيق
    let launchDua: String = Duas.nextForLaunch()
    /// آية وصل إليها المستخدم من البحث، تُبرز في المصحف
    var searchTarget: SearchTarget?

    func openMushaf(page: Int) {
        mushafPage = min(max(page, 1), QuranStore.pageCount)
        tab = .mushaf
    }
}

/// مفاتيح الإعدادات المحفوظة على الجهاز
enum Keys {
    static let nightMode = "reading.night"
    static let tajweed = "reading.tajweed"
    static let fontSize = "reading.fontSize"
    static let lastPage = "reading.lastPage"
    static let lastSurah = "reading.lastSurah"
    static let lastAyah = "reading.lastAyah"
    static let lastPlayedSurah = "audio.lastSurah"
}
