import SwiftUI
import UIKit

/// صفحة «عن المطوّر» بنفس شكل بقية تطبيقات المطوّر
struct DeveloperView: View {
    private let whatsappDisplay = "+965 6580 5555"
    private let whatsappURL = URL(string: "https://wa.me/96565805555")!
    private let email = "almee3@almee3.com"
    private let emailURL = URL(string: "mailto:almee3@almee3.com")!
    private let allAppsURL = URL(string: "https://apps.apple.com/developer/id6839996679")!

    @Environment(\.openURL) private var openURL
    @State private var copied: String?

    var body: some View {
        List {
            Section {
                VStack(spacing: 18) {
                    AppIconMark()
                        .frame(width: 104, height: 104)
                        .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                    Text("عبدالله اللميع")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Theme.navy)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .listRowBackground(Color.clear)
            }

            Section {
                contactRow(icon: "message.fill", tint: Theme.navy, title: "واتساب",
                           value: whatsappDisplay, url: whatsappURL, copy: whatsappDisplay)
                contactRow(icon: "envelope", tint: Theme.goldLight, title: "البريد الإلكتروني",
                           value: email, url: emailURL, copy: email)
            } header: {
                Text("التواصل")
            } footer: {
                Text(copied.map { "تم النسخ: \($0)" } ?? "اضغط للتواصل، أو اضغط مطوّلًا للنسخ")
            }

            Section("تطبيقات أخرى من المطوّر") {
                Button { openURL(allAppsURL) } label: {
                    rowLabel(icon: "square.grid.2x2.fill", tint: Theme.navy,
                             title: "App Store", value: "جميع تطبيقاتي على أبل")
                }
                .buttonStyle(.plain)
            }

            Section {
                HStack(spacing: 14) {
                    dashes
                    Text("لا إله إلا الله")
                        .font(Theme.quran(24, bold: true))
                        .foregroundStyle(Theme.navy)
                        .fixedSize()
                    dashes
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("عن المطوّر")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: copied)
    }

    private var dashes: some View {
        Text("-----")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.goldLight)
            .accessibilityHidden(true)
    }

    private func contactRow(icon: String, tint: Color, title: String, value: String, url: URL, copy: String) -> some View {
        Button { openURL(url) } label: {
            rowLabel(icon: icon, tint: tint, title: title, value: value)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                UIPasteboard.general.string = copy
                copied = copy
            } label: {
                Label("نسخ", systemImage: "doc.on.doc")
            }
        }
    }

    private func rowLabel(icon: String, tint: Color, title: String, value: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(tint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                Text(value)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .environment(\.layoutDirection, .rightToLeft)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

/// شكل أيقونة التطبيق: أسهم ذهبية حول النجمة الثمانية على خلفية كحلية
struct AppIconMark: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.225, style: .continuous)
                    .fill(Color(hex: 0x12304D))
                ArrowRing(lineWidth: s * 0.03)
                    .stroke(LinearGradient(colors: [Color(hex: 0xF4CA70), Color(hex: 0xBA8832)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: s * 0.03, lineCap: .round, lineJoin: .round))
                    .padding(s * 0.12)
                EightPointStar(color: Color(hex: 0xE0B460), lineWidth: s * 0.02)
                    .frame(width: s * 0.5, height: s * 0.5)
                Circle().fill(Color(hex: 0xFAF6EC)).frame(width: s * 0.055, height: s * 0.055)
            }
            .frame(width: s, height: s)
        }
        .accessibilityHidden(true)
    }
}

/// أربعة أسهم منحنية حول الدائرة باتجاه عقارب الساعة
private struct ArrowRing: Shape {
    var lineWidth: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let head = r * 0.18
        for mid in [-95.0, -5.0, 85.0, 175.0] {
            let a0 = Angle.degrees(mid - 34), a1 = Angle.degrees(mid + 34)
            p.addArc(center: c, radius: r, startAngle: a0, endAngle: a1, clockwise: false)
            let end = CGPoint(x: c.x + r * cos(a1.radians), y: c.y + r * sin(a1.radians))
            let back = atan2(-cos(a1.radians), sin(a1.radians))
            for side in [-0.75, 0.75] {
                p.move(to: end)
                p.addLine(to: CGPoint(x: end.x + head * cos(back + side), y: end.y + head * sin(back + side)))
            }
            p.move(to: CGPoint(x: c.x + r * cos(Angle.degrees(mid + 56).radians),
                               y: c.y + r * sin(Angle.degrees(mid + 56).radians)))
        }
        return p
    }
}
