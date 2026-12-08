import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var app
    @Environment(AudioManager.self) private var audio
    @AppStorage(Keys.lastPage) private var lastPage = 1
    @AppStorage(Keys.lastSurah) private var lastSurah = 1
    @AppStorage(Keys.lastAyah) private var lastAyah = 1
    @State private var showSearch = false
    @State private var showDeveloper = false
    @State private var showKhatma = false
    @State private var showBookmarks = false
    @State private var showReminders = false

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .center, spacing: 4) {
                    Text("السلام عليكم ورحمة الله وبركاته")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                    Text("القرآن الكريم")
                        .font(Theme.quran(34, bold: true))
                        .foregroundStyle(Theme.ink)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 12)

                Button { showSearch = true } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                        Text("ابحث في القرآن: كلمة، أو رقم آية")
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("البحث في القرآن")

                continueCard

                khatmaCard

                LazyVGrid(columns: columns, spacing: 12) {
                    HomeTile(title: "المصحف", subtitle: "١١٤ سورة", symbol: "book", tint: Theme.navy, background: Theme.navySoft) {
                        app.openMushaf(page: app.mushafPage)
                    }
                    HomeTile(title: "القبلة", subtitle: "بوصلة الاتجاه", symbol: "location.north.circle", tint: Theme.goldDark, background: Theme.sand) {
                        app.tab = .qibla
                    }
                    HomeTile(title: "أذكار الصباح", subtitle: "بعد الفجر", symbol: "sun.max", tint: Theme.goldDark, background: Theme.sand) {
                        app.adhkarMode = .morning
                        app.tab = .adhkar
                    }
                    HomeTile(title: "أذكار المساء", subtitle: "بعد العصر", symbol: "moon", tint: Theme.navy, background: Theme.navySoft) {
                        app.adhkarMode = .evening
                        app.tab = .adhkar
                    }
                }

                Button {
                    app.tab = .listen
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "headphones")
                            .font(.title3)
                            .foregroundStyle(Theme.navy)
                            .frame(width: 44, height: 44)
                            .background(Theme.navySoft, in: RoundedRectangle(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("الاستماع · \(ReciterStore.shared.selected.name)")
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                            Text(audio.isPlaying ? "يُتلى الآن: سورة \(SurahNames.name(audio.currentSurah))" : "تلاوة كاملة مع التحميل بدون إنترنت")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.forward")
                            .foregroundStyle(Theme.muted)
                    }
                    .padding(16)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.line))
                }
                .buttonStyle(.plain)

                HStack(spacing: 12) {
                    EightPointStar(color: Theme.gold, lineWidth: 1.5, showCircle: false)
                        .frame(width: 24, height: 24)
                    Text(app.launchDua)
                        .font(Theme.quran(17))
                        .foregroundStyle(Theme.goldText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Theme.sand, in: RoundedRectangle(cornerRadius: 16))

                VStack(spacing: 0) {
                    homeRow("العلامات", "bookmark",
                            detail: BookmarkStore.shared.items.isEmpty ? nil : BookmarkStore.shared.items.count.arabic) {
                        showBookmarks = true
                    }
                    Divider().padding(.leading, 52)
                    homeRow("التذكيرات", "bell") { showReminders = true }
                    Divider().padding(.leading, 52)
                    homeRow("عن المطوّر", "person.crop.circle") { showDeveloper = true }
                }
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line))
            }
            .padding(20)
        }
        .background(Theme.ivory)
        .sheet(isPresented: $showSearch) { SearchView() }
        .sheet(isPresented: $showKhatma) { KhatmaView() }
        .sheet(isPresented: $showBookmarks) { BookmarksView() }
        .sheet(isPresented: $showReminders) { RemindersView() }
        .sheet(isPresented: $showDeveloper) {
            NavigationStack {
                DeveloperView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("إغلاق") { showDeveloper = false }
                        }
                    }
            }
        }
    }

    private func homeRow(_ title: String, _ symbol: String, detail: String? = nil,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .foregroundStyle(Theme.goldDark)
                    .frame(width: 28)
                Text(title)
                Spacer()
                if let detail {
                    Text(detail).foregroundStyle(Theme.muted)
                }
                Image(systemName: "chevron.forward").foregroundStyle(Theme.muted)
            }
            .font(.subheadline)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .frame(height: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// بطاقة الختمة: ورد اليوم والتقدّم، أو دعوة لبدء ختمة
    @ViewBuilder
    private var khatmaCard: some View {
        let khatma = KhatmaStore.shared
        if khatma.plan == nil {
            Button { showKhatma = true } label: {
                HStack(spacing: 14) {
                    Image(systemName: "checklist")
                        .font(.title3)
                        .foregroundStyle(Theme.goldDark)
                        .frame(width: 44, height: 44)
                        .background(Theme.sand, in: RoundedRectangle(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ابدأ ختمة")
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                        Text("قسّم المصحف على أيام بورد يومي وتذكير")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.forward").foregroundStyle(Theme.muted)
                }
                .padding(16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.line))
            }
            .buttonStyle(.plain)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Button { showKhatma = true } label: {
                    HStack {
                        Text("ختمتي")
                            .font(.headline)
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Text("\((khatma.plan?.completed.count ?? 0).arabic) / \(khatma.totalDays.arabic) يومًا")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                        Image(systemName: "chevron.forward").foregroundStyle(Theme.muted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ProgressView(value: khatma.progress).tint(Theme.gold)

                if let day = khatma.currentDay, let range = khatma.range(day: day) {
                    HStack {
                        Text("ورد اليوم: صفحة \(range.lowerBound.arabic)–\(range.upperBound.arabic)")
                            .font(.subheadline)
                            .foregroundStyle(Theme.goldText)
                        Spacer()
                        Button("اقرأ") {
                            app.searchTarget = nil
                            app.openMushaf(page: range.lowerBound)
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(height: 34)
                        .background(Theme.navyFill, in: RoundedRectangle(cornerRadius: 10))
                        .buttonStyle(.plain)
                    }
                } else {
                    Text("أتممت الختمة، تقبّل الله منك")
                        .font(.subheadline)
                        .foregroundStyle(Theme.goldText)
                }
            }
            .padding(16)
            .background(Theme.sand, in: RoundedRectangle(cornerRadius: 20))
        }
    }

    private var continueCard: some View {
        Button {
            app.openMushaf(page: lastPage)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                Text("آخر قراءة")
                    .font(.footnote)
                    .foregroundStyle(Theme.navyMist)
                Text("سورة \(SurahNames.name(lastSurah))")
                    .font(Theme.quran(28, bold: true))
                    .foregroundStyle(.white)
                HStack {
                    Text("الآية \(lastAyah.arabic) · صفحة \(lastPage.arabic)")
                        .font(.footnote)
                        .foregroundStyle(Theme.navyMist)
                    Spacer()
                    Text("تابع")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.navy)
                        .padding(.horizontal, 18)
                        .frame(height: 36)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(alignment: .topTrailing) {
                EightPointStar(color: .white.opacity(0.14), lineWidth: 1.4)
                    .frame(width: 180, height: 180)
                    .offset(x: -40, y: -40)
            }
            .background(Theme.navyFill)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct HomeTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    let background: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 44, height: 44)
                    .background(background, in: RoundedRectangle(cornerRadius: 14))
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.line))
        }
        .buttonStyle(.plain)
    }
}
