import SwiftUI

/// صفحة المطوّر: الموقع، وتطبيقات أخرى، وتقييم التطبيق ومشاركته
struct DeveloperView: View {
    private struct OtherApp: Identifiable {
        let name: String
        let symbol: String
        let appID: String
        var id: String { appID }
        var url: URL { URL(string: "https://apps.apple.com/app/id\(appID)")! }
    }

    private let thisAppURL = URL(string: "https://apps.apple.com/app/id6844613784")!
    private let reviewURL = URL(string: "https://apps.apple.com/app/id6844613784?action=write-review")!
    private let website = URL(string: "https://almee3.com")!

    private let apps: [OtherApp] = [
        OtherApp(name: "أذكاري", symbol: "sun.max", appID: "6839996377"),
        OtherApp(name: "ولذكر الله أكبر", symbol: "sparkles", appID: "6843340302"),
        OtherApp(name: "حالتي", symbol: "text.bubble", appID: "6842486921"),
        OtherApp(name: "أرقامي", symbol: "number", appID: "6841378630"),
    ]

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    EightPointStar(color: Theme.gold, lineWidth: 2)
                        .frame(width: 64, height: 64)
                    Text("عبدالله العازمي")
                        .font(Theme.quran(26, bold: true))
                        .foregroundStyle(Theme.ink)
                    Text("تطبيقات إسلامية بسيطة، بلا إعلانات ولا جمع بيانات")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .listRowBackground(Color.clear)
            }

            Section {
                Link(destination: website) {
                    Label("الموقع: almee3.com", systemImage: "globe")
                }
                Link(destination: reviewURL) {
                    Label("قيّم التطبيق في المتجر", systemImage: "star")
                }
                ShareLink(item: thisAppURL,
                          message: Text("تطبيق القرآن الكريم: المصحف والتلاوة والقبلة والأذكار")) {
                    Label("شارك التطبيق", systemImage: "square.and.arrow.up")
                }
            }

            Section("تطبيقات أخرى") {
                ForEach(apps) { app in
                    Link(destination: app.url) {
                        HStack(spacing: 14) {
                            Image(systemName: app.symbol)
                                .foregroundStyle(Theme.navy)
                                .frame(width: 40, height: 40)
                                .background(Theme.navySoft, in: RoundedRectangle(cornerRadius: 12))
                            Text(app.name).font(.headline).foregroundStyle(Theme.ink)
                            Spacer()
                            Image(systemName: "arrow.up.forward")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
            }

            Section {
                Text("نسأل الله أن يجعله صدقة جارية، وأن ينفع به")
                    .font(Theme.quran(17))
                    .foregroundStyle(Theme.goldText)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .listRowBackground(Color.clear)
            }
        }
        .tint(Theme.navy)
        .scrollContentBackground(.hidden)
        .background(Theme.ivory)
        .navigationTitle("عن المطوّر")
        .navigationBarTitleDisplayMode(.inline)
    }
}
