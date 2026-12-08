import SwiftUI

struct RootTabView: View {
    @Environment(AppState.self) private var app
    @Environment(QuranStore.self) private var store

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.tab) {
            HomeView()
                .tabItem { Label("الرئيسية", systemImage: "house") }
                .tag(AppTab.home)

            MushafView()
                .tabItem { Label("المصحف", systemImage: "book") }
                .tag(AppTab.mushaf)

            ListenView()
                .tabItem { Label("الاستماع", systemImage: "headphones") }
                .tag(AppTab.listen)

            QiblaView()
                .tabItem { Label("القبلة", systemImage: "location.north.circle") }
                .tag(AppTab.qibla)

            AdhkarView()
                .tabItem { Label("الأذكار", systemImage: "sun.max") }
                .tag(AppTab.adhkar)
        }
        .onChange(of: RouteInbox.shared.pending, initial: true) { _, kind in
            guard let kind else { return }
            open(kind)
            RouteInbox.shared.pending = nil
        }
    }

    /// فتح الشاشة المناسبة عند الضغط على تذكير
    private func open(_ kind: ReminderKind) {
        switch kind {
        case .morning:
            app.adhkarMode = .morning
            app.tab = .adhkar
        case .evening:
            app.adhkarMode = .evening
            app.tab = .adhkar
        case .kahf:
            app.searchTarget = nil
            app.openMushaf(page: store.state == .ready ? store.firstPage(ofSurah: 18) : 293)
        case .khatma:
            let khatma = KhatmaStore.shared
            if let day = khatma.currentDay, let range = khatma.range(day: day) {
                app.searchTarget = nil
                app.openMushaf(page: range.lowerBound)
            } else {
                app.tab = .home
            }
        }
    }
}
