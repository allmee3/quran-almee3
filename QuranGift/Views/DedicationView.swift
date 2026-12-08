import SwiftUI

/// شاشة الإهداء: أول ما يظهر عند فتح التطبيق
struct DedicationView: View {
    var onStart: () -> Void

    var body: some View {
        ZStack {
            // الزخرفة في الخلفية فقط: لا تؤثر على عرض الشاشة (كانت توسّعها فيُقص الدعاء)
            Theme.ivory
                .overlay(alignment: .topLeading) {
                    EightPointStar(color: Theme.navy.opacity(0.07), lineWidth: 1.5)
                        .frame(width: 520, height: 520)
                        .offset(x: -170, y: -130)
                }
                .clipped()
                .ignoresSafeArea()
                .allowsHitTesting(false)

            // الدعاء في منتصف الشاشة تماماً
            VStack(spacing: 28) {
                EightPointStar(color: Theme.gold, lineWidth: 2)
                    .frame(width: 84, height: 84)
                    .overlay(Circle().fill(Theme.navyFill).frame(width: 8, height: 8))

                Text("اللهم اغفر لي ولهم وارحمهم وأسكنهم فردوسك الأعلى من الجنة")
                    .font(Theme.quran(38, bold: true))
                    .foregroundStyle(Theme.navy)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)

                HStack(spacing: 12) {
                    Rectangle().fill(Theme.frame).frame(width: 56, height: 1)
                    Rectangle().fill(Theme.gold).frame(width: 9, height: 9).rotationEffect(.degrees(45))
                    Rectangle().fill(Theme.frame).frame(width: 56, height: 1)
                }
                .accessibilityHidden(true)
            }
            .padding(.horizontal, 32)
            .frame(maxWidth: .infinity)

            VStack(spacing: 0) {
                Spacer()

                Button(action: onStart) {
                    Text("بسم الله، ابدأ")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Theme.navyFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)

                Text("القرآن الكريم · القبلة · الأذكار")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 14)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 20)
        }
    }
}

#Preview {
    DedicationView {}
        .environment(\.layoutDirection, .rightToLeft)
}
