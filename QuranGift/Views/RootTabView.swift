import SwiftUI

struct RootTabView: View {
    @Environment(AppState.self) private var app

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
    }
}
