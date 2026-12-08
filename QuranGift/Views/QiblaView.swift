import SwiftUI
import UIKit

struct QiblaView: View {
    @State private var qibla = QiblaManager()

    private var aligned: Bool {
        guard let offset = qibla.offset else { return false }
        return abs(offset) < 4
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 4) {
                    Text("اتجاه القبلة")
                        .font(Theme.quran(32, bold: true))
                        .foregroundStyle(Theme.ink)
                    Label(qibla.city ?? "جارٍ تحديد موقعك…", systemImage: "mappin.and.ellipse")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                .padding(.top, 12)

                if qibla.isDenied {
                    deniedCard
                } else if !qibla.headingAvailable {
                    infoCard(icon: "exclamationmark.triangle", text: "هذا الجهاز لا يدعم البوصلة.")
                } else {
                    compass
                        .frame(width: 310, height: 310)

                    VStack(spacing: 4) {
                        if let bearing = qibla.qiblaBearing {
                            Text("\(Int(bearing.rounded()))°")
                                .font(.system(size: 44, weight: .semibold))
                                .foregroundStyle(Theme.navy)
                            Text(aligned ? "أنت متجه إلى القبلة" : "أدر الجوال حتى يشير السهم إلى الأعلى")
                                .font(.subheadline.weight(aligned ? .semibold : .regular))
                                .foregroundStyle(aligned ? Theme.navy : Theme.muted)
                        } else {
                            ProgressView()
                        }
                    }

                    if qibla.needsCalibration {
                        infoCard(icon: "arrow.triangle.2.circlepath", text: "حرّك الجوال على شكل رقم ٨ لمعايرة البوصلة.")
                    }
                }

                infoCard(icon: "info.circle", text: "ضع الجوال بشكل مستوٍ وأبعده عن المعادن والمغناطيس لدقة أعلى.")
            }
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.ivory)
        .onAppear { qibla.start() }
        .onDisappear { qibla.stop() }
        .sensoryFeedback(.success, trigger: aligned) { _, newValue in newValue }
    }

    private var compass: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let radius = size / 2
            ZStack {
                // القرص: يدور عكس اتجاه الجوال ليبقى الشمال في مكانه
                ZStack {
                    Circle().fill(Theme.card)
                    Circle().stroke(Theme.frameInner, lineWidth: 2)
                    ForEach(0..<72, id: \.self) { i in
                        let major = i % 6 == 0
                        Rectangle()
                            .fill(i == 0 ? Color.red : (major ? Theme.frame : Theme.line))
                            .frame(width: major ? 2 : 1, height: major ? 12 : 6)
                            .offset(y: -(radius - 12))
                            .rotationEffect(.degrees(Double(i) * 5))
                    }
                    ForEach(Self.directions, id: \.letter) { d in
                        Text(d.letter)
                            .font(.headline)
                            .foregroundStyle(d.letter == "ش" ? Color(hex: 0xB23A2E) : Theme.muted)
                            .rotationEffect(.degrees(-d.angle))
                            .offset(y: -(radius - 38))
                            .rotationEffect(.degrees(d.angle))
                    }
                }
                .rotationEffect(.degrees(-qibla.heading))

                // السهم: يشير إلى القبلة
                ZStack {
                    Capsule()
                        .fill(aligned ? Theme.goldDark : Theme.navy)
                        .frame(width: 5, height: radius * 0.62)
                        .offset(y: -radius * 0.31)
                    Triangle()
                        .fill(aligned ? Theme.goldDark : Theme.navy)
                        .frame(width: 20, height: 20)
                        .offset(y: -radius * 0.66)
                    Capsule()
                        .fill(Theme.frame)
                        .frame(width: 5, height: radius * 0.35)
                        .offset(y: radius * 0.175)
                    KaabaIcon(size: 24)
                        .rotationEffect(.degrees(-(qibla.offset ?? 0)))
                        .offset(y: -(radius - 62))
                }
                .rotationEffect(.degrees(qibla.offset ?? 0))
                .opacity(qibla.qiblaBearing == nil ? 0.25 : 1)

                Circle()
                    .fill(Theme.card)
                    .frame(width: 24, height: 24)
                    .overlay(Circle().stroke(Theme.navy, lineWidth: 3))
            }
            .frame(width: size, height: size)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityLabel(qibla.qiblaBearing.map { "اتجاه القبلة \(Int($0.rounded())) درجة" } ?? "بوصلة القبلة")
    }

    private struct Direction { let letter: String; let angle: Double }

    private static let directions: [Direction] = [
        Direction(letter: "ش", angle: 0), Direction(letter: "ق", angle: 90),
        Direction(letter: "ج", angle: 180), Direction(letter: "غ", angle: 270)
    ]

    private var deniedCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "location.slash")
                .font(.largeTitle)
                .foregroundStyle(Theme.muted)
            Text("نحتاج إذن الموقع لتحديد اتجاه القبلة")
                .font(.headline)
                .multilineTextAlignment(.center)
            Button("فتح الإعدادات") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
    }

    private func infoCard(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Theme.navy)
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.navyDark)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.navySoft, in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
