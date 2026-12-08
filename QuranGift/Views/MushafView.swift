import SwiftUI
import UIKit

/// ألوان المصحف في الوضع النهاري والليلي
struct MushafPalette {
    let night: Bool
    var background: Color { night ? Color(hex: 0x0F1A2B) : Theme.ivory }
    var paper: Color { night ? Color(hex: 0x15233A) : Theme.paper }
    var text: Color { night ? Color(hex: 0xECE6D8) : Theme.ink }
    var muted: Color { night ? Color(hex: 0xA9B3C2) : Theme.muted }
    var frame: Color { night ? Color(hex: 0x34507A) : Theme.frame }
    var frameInner: Color { night ? Color(hex: 0x26395A) : Theme.frameInner }
    var band: Color { night ? Color(hex: 0x1C2C47) : Theme.sand }
    var bandText: Color { night ? Color(hex: 0xE3C98F) : Theme.goldText }
    var gold: Color { night ? Theme.goldLight : Theme.gold }
    var accent: Color { night ? Color(hex: 0x9DB8E0) : Theme.navy }
    var chip: Color { night ? Color(hex: 0x1C2C47) : Theme.navySoft }
    var control: Color { night ? Color(hex: 0x15233A) : .white }
    var line: Color { night ? Color(hex: 0x1E2C44) : Theme.line }
    var highlight: Color { night ? Color(hex: 0xC9A45C, opacity: 0.25) : Color(hex: 0xA8834A, opacity: 0.2) }
    var searchHighlight: Color { night ? Color(hex: 0x9DB8E0, opacity: 0.3) : Color(hex: 0x1F3A5F, opacity: 0.14) }
}

private struct AyahGroup: Identifiable {
    let surah: Int
    let items: [PageAyah]
    var id: Int { items.first?.id ?? surah }
    var startsSurah: Bool { items.first?.ayah.numberInSurah == 1 }
}

struct MushafView: View {
    @Environment(QuranStore.self) private var store
    @Environment(AppState.self) private var app
    @Environment(AudioManager.self) private var audio

    @AppStorage(Keys.nightMode) private var night = false
    @AppStorage(Keys.fontSize) private var fontSize: Double = 24
    @AppStorage(Keys.tajweed) private var tajweedOn = true
    @AppStorage(Keys.lastPage) private var lastPage = 1
    @AppStorage(Keys.lastSurah) private var lastSurah = 1
    @AppStorage(Keys.lastAyah) private var lastAyah = 1

    @State private var showIndex = false
    @State private var showTafsir = false
    @State private var showSearch = false
    @State private var showBookmarks = false
    @State private var showTajweedMenu = false
    @State private var selected: AyahSelection?

    private let minFont: Double = 16
    private let maxFont: Double = 36

    private var palette: MushafPalette { MushafPalette(night: night) }
    private var page: Int { app.mushafPage }
    private var items: [PageAyah] { store.ayahs(onPage: page) }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            toolsRow
            content
            pagerRow
            actionsRow
        }
        .background(palette.background.ignoresSafeArea())
        .task(id: tajweedOn) {
            if tajweedOn { await TajweedStore.shared.loadIfNeeded() }
        }
        .sheet(isPresented: $showIndex) { SurahIndexView() }
        .sheet(isPresented: $showTafsir) { TafsirView(page: page) }
        .sheet(isPresented: $showSearch) { SearchView() }
        .sheet(isPresented: $showBookmarks) { BookmarksView() }
        .sheet(item: $selected) { selection in
            AyahActionsSheet(selection: selection)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sensoryFeedback(.selection, trigger: selected?.id)
        .onChange(of: items.first?.id, initial: true) { _, _ in saveLastRead() }
        .animation(.easeInOut(duration: 0.25), value: night)
    }

    // MARK: - الشريط العلوي

    private var topBar: some View {
        HStack {
            Button { app.tab = .home } label: {
                Image(systemName: "chevron.backward")
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .foregroundStyle(palette.text)
            .accessibilityLabel("رجوع إلى الرئيسية")

            Spacer()

            VStack(spacing: 2) {
                Text(pageTitle)
                    .font(.headline)
                    .foregroundStyle(palette.text)
                    .lineLimit(1)
                Text(pageSubtitle)
                    .font(.caption)
                    .foregroundStyle(palette.muted)
            }

            Spacer()

            Button { showSearch = true } label: {
                Image(systemName: "magnifyingglass")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .foregroundStyle(palette.text)
            .accessibilityLabel("البحث في القرآن")

            Button { showBookmarks = true } label: {
                Image(systemName: BookmarkStore.shared.items.isEmpty ? "bookmark" : "bookmark.fill")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .foregroundStyle(palette.gold)
            .accessibilityLabel("العلامات")
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private var pageTitle: String {
        var surahs: [Int] = []
        for s in items.map(\.surah) where !surahs.contains(s) { surahs.append(s) }
        if surahs.isEmpty { return "المصحف" }
        return surahs.map { SurahNames.name($0) }.joined(separator: " · ")
    }

    private var pageSubtitle: String {
        let juz = items.first?.ayah.juz ?? 1
        return "الجزء \(juz.arabic) · صفحة \(page.arabic)"
    }

    // MARK: - أين توقفت + حجم الخط

    private var toolsRow: some View {
        HStack(spacing: 10) {
            Button {
                showTajweedMenu.toggle()
            } label: {
                HStack(spacing: 7) {
                    Circle()
                        .fill(tajweedOn
                              ? AnyShapeStyle(AngularGradient(colors: [TajweedRule.ghunna.color(night: night),
                                                                       TajweedRule.qalqala.color(night: night),
                                                                       TajweedRule.lazim.color(night: night),
                                                                       TajweedRule.jaiz.color(night: night),
                                                                       TajweedRule.ghunna.color(night: night)],
                                                              center: .center))
                              : AnyShapeStyle(palette.line))
                        .frame(width: 14, height: 14)
                    Text("ألوان التجويد")
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.bold))
                        .rotationEffect(.degrees(showTajweedMenu ? 180 : 0))
                }
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(tajweedOn ? palette.chip : palette.control, in: Capsule())
                .overlay(Capsule().stroke(tajweedOn ? palette.gold : palette.line))
            }
            .foregroundStyle(tajweedOn ? palette.accent : palette.muted)
            .accessibilityLabel("ألوان التجويد")
            .popover(isPresented: $showTajweedMenu, arrowEdge: .top) {
                TajweedMenu(isOn: $tajweedOn, night: night)
                    .presentationCompactAdaptation(.popover)
            }

            if let day = KhatmaStore.shared.currentDay,
               let range = KhatmaStore.shared.range(day: day),
               range.contains(page) {
                Button {
                    if page == range.upperBound { KhatmaStore.shared.completeCurrent() }
                } label: {
                    Label(page == range.upperBound ? "أتممت الورد" : "الورد \((range.upperBound - page).arabic) ص",
                          systemImage: page == range.upperBound ? "checkmark.circle" : "checklist")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(palette.band, in: Capsule())
                }
                .foregroundStyle(palette.bandText)
                .disabled(page != range.upperBound)
                .accessibilityLabel(page == range.upperBound ? "أتممت ورد اليوم" : "بقي من الورد \(range.upperBound - page) صفحة")
            }

            Spacer()

            HStack(spacing: 0) {
                Button { fontSize = max(minFont, fontSize - 2) } label: {
                    Text("أ−").font(.system(size: 14, weight: .semibold)).frame(width: 44, height: 38)
                }
                .disabled(fontSize <= minFont)
                .accessibilityLabel("تصغير الخط")

                Text(Int(fontSize).arabic)
                    .font(.caption)
                    .foregroundStyle(palette.muted)
                    .frame(minWidth: 24)

                Button { fontSize = min(maxFont, fontSize + 2) } label: {
                    Text("أ+").font(.system(size: 19, weight: .semibold)).frame(width: 44, height: 38)
                }
                .disabled(fontSize >= maxFont)
                .accessibilityLabel("تكبير الخط")
            }
            .foregroundStyle(palette.text)
            .padding(2)
            .background(palette.control, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.line))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    // MARK: - صفحة المصحف

    @ViewBuilder
    private var content: some View {
        switch store.state {
        case .ready:
            pageView
        case .failed:
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(palette.muted)
                Text("تعذّر تجهيز المصحف").font(.headline).foregroundStyle(palette.text)
                Text("يحتاج التطبيق للإنترنت في أول مرة فقط، ثم يعمل المصحف بدونه.")
                    .font(.subheadline).foregroundStyle(palette.muted).multilineTextAlignment(.center)
                Button("إعادة المحاولة") { Task { await store.retry() } }
                    .buttonStyle(.borderedProminent)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        default:
            VStack(spacing: 12) {
                ProgressView()
                Text("جارٍ تجهيز المصحف لأول مرة…").font(.subheadline).foregroundStyle(palette.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var groups: [AyahGroup] {
        var result: [AyahGroup] = []
        var current: [PageAyah] = []
        for item in items {
            if let last = current.last, last.surah != item.surah {
                result.append(AyahGroup(surah: last.surah, items: current))
                current = []
            }
            current.append(item)
        }
        if let last = current.last { result.append(AyahGroup(surah: last.surah, items: current)) }
        return result
    }

    private var pageView: some View {
        ScrollView {
            VStack(spacing: 16) {
                ForEach(groups) { group in
                    if group.startsSurah {
                        surahHeader(group.surah)
                    }
                    Text(attributedText(for: group))
                        .font(Theme.mushaf(CGFloat(fontSize)))
                        .lineSpacing(CGFloat(fontSize * 0.55))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(palette.text)
                        .tint(palette.text)
                        .frame(maxWidth: .infinity)
                        .environment(\.openURL, OpenURLAction { url in
                            select(url)
                            return .handled
                        })
                }

                Text("المس أي آية للتفسير والمشاركة والعلامات")
                    .font(.caption)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 6)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
        }
        .id(page)
        .background(RoundedRectangle(cornerRadius: 13).stroke(palette.frameInner, lineWidth: 1))
        .padding(6)
        .background(palette.paper, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(palette.frame, lineWidth: 2))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .simultaneousGesture(
            DragGesture(minimumDistance: 30).onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                guard abs(dx) > 70, abs(dx) > abs(dy) * 1.5 else { return }
                // مثل المصحف الورقي: السحب لليمين يقلب للصفحة التالية
                if dx > 0 { goNext() } else { goPrevious() }
            }
        )
    }

    private func surahHeader(_ surah: Int) -> some View {
        VStack(spacing: 10) {
            Text("سورة \(SurahNames.name(surah))")
                .font(Theme.quran(22, bold: true))
                .foregroundStyle(palette.bandText)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(palette.band, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.frameInner))

            if surah != 1 && surah != 9 {
                Text("بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ")
                    .font(Theme.mushaf(CGFloat(fontSize + 2)))
                    .foregroundStyle(palette.text)
            }
        }
    }

    private func attributedText(for group: AyahGroup) -> AttributedString {
        var result = AttributedString()
        let tajweed = TajweedStore.shared
        let useTajweed = tajweedOn && tajweed.state == .ready
        for item in group.items {
            let number = item.ayah.numberInSurah
            var components = URLComponents()
            components.scheme = "quranayah"
            components.host = "mark"
            components.queryItems = [
                URLQueryItem(name: "s", value: String(item.surah)),
                URLQueryItem(name: "a", value: String(number))
            ]
            var piece: AttributedString
            if useTajweed, let source = tajweed.text(number: item.ayah.number) {
                // الأجزاء الملوّنة بلا رابط حتى يظهر لونها (الرابط يفرض لونًا واحدًا)، وبقية الآية تُلمس كالعادة
                piece = AttributedString()
                let dropBasmala = number == 1 && item.surah != 1 && item.surah != 9
                for seg in TajweedParser.segments(source, dropBasmala: dropBasmala) {
                    var run = AttributedString(seg.text)
                    if let rule = seg.rule {
                        run.foregroundColor = rule.color(night: night)
                    } else {
                        run.link = components.url
                    }
                    piece += run
                }
                var tail = AttributedString(" ﴿\(number.arabic)﴾ ")
                tail.link = components.url
                piece += tail
            } else {
                piece = AttributedString(QuranStore.displayText(item) + " ﴿\(number.arabic)﴾ ")
                piece.link = components.url
            }
            if let target = app.searchTarget, target.surah == item.surah, target.ayah == number {
                piece.backgroundColor = palette.searchHighlight
            } else if selected?.id == item.id {
                piece.backgroundColor = palette.searchHighlight
            } else if BookmarkStore.shared.contains(surah: item.surah, ayah: number) {
                piece.backgroundColor = palette.highlight
            }
            result += piece
        }
        return result
    }

    /// لمس آية يفتح قائمتها
    private func select(_ url: URL) {
        guard let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let s = query.first(where: { $0.name == "s" })?.value.flatMap(Int.init),
              let a = query.first(where: { $0.name == "a" })?.value.flatMap(Int.init),
              let item = items.first(where: { $0.surah == s && $0.ayah.numberInSurah == a }) else { return }
        selected = AyahSelection(item: item, page: page)
    }

    /// آخر قراءة تُحفظ تلقائيًا مع كل صفحة
    private func saveLastRead() {
        guard let first = items.first else { return }
        lastPage = page
        lastSurah = first.surah
        lastAyah = first.ayah.numberInSurah
    }

    // MARK: - السابق والتالي

    private var pagerRow: some View {
        HStack(spacing: 10) {
            Button(action: goPrevious) {
                Label("السابق", systemImage: "chevron.backward")
                    .labelStyle(PagerLabelStyle(iconFirst: true))
            }
            .buttonStyle(PagerButtonStyle(palette: palette))
            .disabled(page <= 1)
            .accessibilityLabel("الصفحة السابقة")

            Spacer(minLength: 0)

            Text("صفحة \(page.arabic)")
                .font(.footnote)
                .foregroundStyle(palette.muted)
                .lineLimit(1)

            Spacer(minLength: 0)

            Button(action: goNext) {
                Label("التالي", systemImage: "chevron.forward")
                    .labelStyle(PagerLabelStyle(iconFirst: false))
            }
            .buttonStyle(PagerButtonStyle(palette: palette))
            .disabled(page >= QuranStore.pageCount)
            .accessibilityLabel("الصفحة التالية")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    /// الفهرس · تفسير · استماع
    private var actionsRow: some View {
        HStack(spacing: 10) {
            Button("الفهرس") { showIndex = true }
                .buttonStyle(GhostButtonStyle(palette: palette))

            Button("تفسير") { showTafsir = true }
                .buttonStyle(GhostButtonStyle(palette: palette))

            Button {
                let surah = items.first?.surah ?? 1
                if audio.currentSurah != surah || !audio.isPlaying { audio.play(surah: surah) }
                app.tab = .listen
            } label: {
                Label("استماع", systemImage: "play.fill")
                    .lineLimit(1)
                    .fixedSize()
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(Theme.navyFill, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private func goNext() {
        guard page < QuranStore.pageCount else { return }
        app.searchTarget = nil
        app.mushafPage = page + 1
    }

    private func goPrevious() {
        guard page > 1 else { return }
        app.searchTarget = nil
        app.mushafPage = page - 1
    }
}

private struct PagerLabelStyle: LabelStyle {
    let iconFirst: Bool
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            if iconFirst { configuration.icon }
            configuration.title
            if !iconFirst { configuration.icon }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

private struct PagerButtonStyle: ButtonStyle {
    let palette: MushafPalette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isEnabled ? palette.accent : palette.muted)
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(palette.control, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.line))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }
}

private struct GhostButtonStyle: ButtonStyle {
    let palette: MushafPalette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.footnote)
            .foregroundStyle(palette.text)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(palette.control, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.line))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
