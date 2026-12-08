import SwiftUI
import UserNotifications

@main
struct QuranGiftApp: App {
    // «-skipIntro YES» عند التشغيل من المحاكي لالتقاط صور المتجر
    @State private var showDedication = !UserDefaults.standard.bool(forKey: "skipIntro")
    @State private var store = QuranStore()
    @State private var appState = AppState()
    @State private var audio = AudioManager.shared
    @State private var downloads = DownloadManager.shared
    @State private var reciters = ReciterStore.shared
    @AppStorage(Keys.nightMode) private var night = false

    init() {
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootTabView()

                // شاشة الإهداء: تظهر في كل مرة يُفتح فيها التطبيق
                if showDedication {
                    DedicationView {
                        withAnimation(.easeInOut(duration: 0.45)) { showDedication = false }
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
            .environment(store)
            .environment(appState)
            .environment(audio)
            .environment(downloads)
            .environment(reciters)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar"))
            .preferredColorScheme(night ? .dark : .light)
            .tint(Theme.navy)
            .task { await store.loadIfNeeded() }
            .task { await reciters.refresh() }
            .task { ReminderManager.shared.rescheduleAll() }
        }
    }
}
