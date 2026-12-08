import SwiftUI

struct RootTabView: View {
    @Environment(AppState.self) private var app
    @Environment(QuranStore.self) private var store

    var body: some View {
        @Bindable var app = app
        VStack(spacing: 0) {
            TabView(selection: $app.tab) {
                HomeView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(AppTab.home)

                MushafView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(AppTab.mushaf)

                ListenView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(AppTab.listen)

                QiblaView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(AppTab.qibla)

                AdhkarView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(AppTab.adhkar)
            }
            AppTabBar()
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

/// الشريط السفلي: الأقسام الخمسة، وبجانب «الأذكار» زر الوضع الليلي للتطبيق كله
struct AppTabBar: View {
    @Environment(AppState.self) private var app
    @AppStorage(Keys.nightMode) private var night = false

    var body: some View {
        HStack(spacing: 0) {
            item(.home, "الرئيسية", "house")
            item(.mushaf, "المصحف", "book")
            item(.listen, "الاستماع", "headphones")
            item(.qibla, "القبلة", "location.north.circle")
            item(.adhkar, "الأذكار", "sun.max")

            Button {
                withAnimation(.easeInOut(duration: 0.25)) { night.toggle() }
            } label: {
                label(night ? "نهاري" : "ليلي", night ? "sun.max.fill" : "moon.fill", Theme.gold, bold: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(night ? "الوضع النهاري" : "الوضع الليلي")
        }
        .padding(.top, 6)
        .padding(.horizontal, 4)
        .background(Theme.bar.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line).frame(height: 0.5)
        }
        .sensoryFeedback(.selection, trigger: night)
    }

    private func item(_ tab: AppTab, _ title: String, _ symbol: String) -> some View {
        let selected = app.tab == tab
        return Button {
            app.tab = tab
        } label: {
            label(title, symbol, selected ? Theme.navy : Theme.muted, bold: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func label(_ title: String, _ symbol: String, _ color: Color, bold: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: bold ? .semibold : .regular))
                .frame(height: 24)
            Text(title)
                .font(.system(size: 10, weight: bold ? .semibold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity, minHeight: 49)
        .contentShape(Rectangle())
    }
}
