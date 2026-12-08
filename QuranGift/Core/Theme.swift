import SwiftUI
import UIKit

enum Theme {
    // الألوان: أرضية عاجية فاتحة، كحلي أساسي، ولمسات ذهبية
    // كل لون له قيمة نهارية وأخرى ليلية، فيتبدّل التطبيق كله مع الوضع الليلي
    static let navy = Color(light: 0x1F3A5F, dark: 0x9DB8E0)          // نصوص وأيقونات
    static let navyFill = Color(light: 0x1F3A5F, dark: 0x2A4C78)      // خلفيات الأزرار الممتلئة (نص أبيض فوقها)
    static let navyDark = Color(light: 0x152A45, dark: 0x7FA0CF)
    static let navySoft = Color(light: 0xE6ECF5, dark: 0x1C2C47)
    static let navyMist = Color(hex: 0xD3DDEB)                         // نص فاتح فوق الكحلي في الحالتين
    static let ivory = Color(light: 0xFBF8F1, dark: 0x0F1A2B)
    static let paper = Color(light: 0xFFFDF8, dark: 0x15233A)
    static let card = Color(light: 0xFFFFFF, dark: 0x15233A)
    static let bar = Color(light: 0xFFFFFF, dark: 0x0C1524)
    static let sand = Color(light: 0xF5EEDF, dark: 0x1C2C47)
    static let line = Color(light: 0xECE5D6, dark: 0x22324D)
    static let frame = Color(light: 0xCDB892, dark: 0x34507A)
    static let frameInner = Color(light: 0xE6D8BC, dark: 0x26395A)
    static let doneCard = Color(light: 0xF1F5FA, dark: 0x1A2B45)
    static let doneLine = Color(light: 0xCCD8E8, dark: 0x34507A)
    static let gold = Color(light: 0xA8834A, dark: 0xC9A45C)
    static let goldDark = Color(light: 0x8A6A35, dark: 0xD9B45E)
    static let goldText = Color(light: 0x5E4A26, dark: 0xE3C98F)
    static let goldLight = Color(hex: 0xC9A45C)
    static let ink = Color(light: 0x1F2A24, dark: 0xECE6D8)
    static let muted = Color(light: 0x6B7069, dark: 0xA9B3C2)

    /// خط المصحف: يستخدم خط Amiri إن أُضيف للمشروع، وإلا خط النسخ المدمج في iOS
    static func quran(_ size: CGFloat, bold: Bool = false) -> Font {
        let name = bold ? "Amiri-Bold" : "Amiri-Regular"
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .custom(bold ? "GeezaPro-Bold" : "GeezaPro", size: size)
    }

    /// خط نص المصحف (الرسم العثماني): Amiri Quran مصمم لعلامات المصحف، وإلا Amiri
    static func mushaf(_ size: CGFloat) -> Font {
        if UIFont(name: "AmiriQuran-Regular", size: size) != nil {
            return .custom("AmiriQuran-Regular", size: size)
        }
        return quran(size)
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Color {
    /// لون يتغيّر تلقائيًا بين الوضع النهاري والليلي
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - أرقام عربية

enum ArabicNumber {
    static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "ar_SA@numbers=arab")
        f.usesGroupingSeparator = false
        return f
    }()

    static func digits(_ text: String) -> String {
        let map: [Character: Character] = ["0": "٠", "1": "١", "2": "٢", "3": "٣", "4": "٤",
                                           "5": "٥", "6": "٦", "7": "٧", "8": "٨", "9": "٩"]
        return String(text.map { map[$0] ?? $0 })
    }

    static func time(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "٠:٠٠" }
        let total = Int(seconds)
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        let raw = h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
        return digits(raw)
    }
}

extension Int {
    var arabic: String { ArabicNumber.formatter.string(from: NSNumber(value: self)) ?? ArabicNumber.digits("\(self)") }
}

// MARK: - زخرفة النجمة الثمانية

struct EightPointStar: View {
    var color: Color = Theme.gold
    var lineWidth: CGFloat = 2
    var showCircle = true

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height) * 0.56
            ZStack {
                Rectangle().stroke(color, lineWidth: lineWidth).frame(width: side, height: side)
                Rectangle().stroke(color, lineWidth: lineWidth).frame(width: side, height: side).rotationEffect(.degrees(45))
                if showCircle {
                    Circle().stroke(color, lineWidth: lineWidth).frame(width: side * 0.5, height: side * 0.5)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityHidden(true)
    }
}

struct KaabaIcon: View {
    var size: CGFloat = 26
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.08).fill(Color(hex: 0x14181A))
            Rectangle().fill(Theme.goldLight).frame(height: size * 0.16).offset(y: -size * 0.18)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
