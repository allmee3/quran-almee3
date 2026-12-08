import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var app
    @Environment(AudioManager.self) private var audio
    @AppStorage(Keys.lastPage) private var lastPage = 1
    @AppStorage(Keys.lastSurah) private var lastSurah = 1
    @AppStorage(Keys.lastAyah) private var lastAyah = 1
    @State private var showSearch = false
    @State private var showDeveloper = false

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
                    .background(.white, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("البحث في القرآن")

                continueCard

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
                    .background(.white, in: RoundedRectangle(cornerRadius: 20))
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

                Button { showDeveloper = true } label: {
                    HStack {
                        Label("عن المطوّر", systemImage: "person.crop.circle")
                        Spacer()
                        Image(systemName: "chevron.forward").foregroundStyle(Theme.muted)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16)
                    .frame(height: 50)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line))
                }
                .buttonStyle(.plain)
            }
            .padding(20)
        }
        .background(Theme.ivory)
        .sheet(isPresented: $showSearch) { SearchView() }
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

    private var continueCard: some View {
        Button {
            app.openMushaf(page: lastPage)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                Text("أين توقفت")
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
                        .background(.white, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(alignment: .topTrailing) {
                EightPointStar(color: .white.opacity(0.14), lineWidth: 1.4)
                    .frame(width: 180, height: 180)
                    .offset(x: -40, y: -40)
            }
            .background(Theme.navy)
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
            .background(.white, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.line))
        }
        .buttonStyle(.plain)
    }
}
