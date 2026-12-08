import Foundation
import Observation
import UserNotifications

/// أنواع التذكير اليومية والأسبوعية
enum ReminderKind: String, CaseIterable, Identifiable {
    case morning, evening, kahf, khatma
    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: return "أذكار الصباح"
        case .evening: return "أذكار المساء"
        case .kahf: return "سورة الكهف يوم الجمعة"
        case .khatma: return "ورد الختمة"
        }
    }

    var symbol: String {
        switch self {
        case .morning: return "sun.max"
        case .evening: return "moon"
        case .kahf: return "book.closed"
        case .khatma: return "checklist"
        }
    }

    var body: String {
        switch self {
        case .morning: return "حان وقت أذكار الصباح، حصّن يومك بذكر الله"
        case .evening: return "حان وقت أذكار المساء"
        case .kahf: return "لا تنسَ قراءة سورة الكهف اليوم"
        case .khatma: return "حان وقت وردك اليومي من القرآن"
        }
    }

    /// الوقت الافتراضي بالدقائق منذ منتصف الليل
    var defaultMinutes: Int {
        switch self {
        case .morning: return 6 * 60
        case .evening: return 17 * 60
        case .kahf: return 10 * 60
        case .khatma: return 21 * 60
        }
    }

    /// يوم الجمعة لسورة الكهف (الأحد = ١)
    var weekday: Int? { self == .kahf ? 6 : nil }
}

@MainActor
@Observable
final class ReminderManager {
    static let shared = ReminderManager()

    private(set) var enabled: [ReminderKind: Bool] = [:]
    private(set) var minutes: [ReminderKind: Int] = [:]
    /// رفض المستخدم الإشعارات من إعدادات الجهاز
    var deniedAlert = false

    private init() {
        let d = UserDefaults.standard
        for kind in ReminderKind.allCases {
            enabled[kind] = d.bool(forKey: "reminder.\(kind.rawValue).on")
            let m = d.object(forKey: "reminder.\(kind.rawValue).minutes") as? Int
            minutes[kind] = m ?? kind.defaultMinutes
        }
    }

    func isOn(_ kind: ReminderKind) -> Bool { enabled[kind] ?? false }

    func time(_ kind: ReminderKind) -> Date {
        let m = minutes[kind] ?? kind.defaultMinutes
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }

    func setOn(_ kind: ReminderKind, _ on: Bool) async {
        if on {
            let granted = await requestPermission()
            guard granted else {
                enabled[kind] = false
                deniedAlert = true
                return
            }
        }
        enabled[kind] = on
        UserDefaults.standard.set(on, forKey: "reminder.\(kind.rawValue).on")
        schedule(kind)
    }

    func setTime(_ kind: ReminderKind, _ date: Date) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        minutes[kind] = m
        UserDefaults.standard.set(m, forKey: "reminder.\(kind.rawValue).minutes")
        schedule(kind)
    }

    /// يعيد جدولة التذكيرات المفعّلة (عند فتح التطبيق)
    func rescheduleAll() {
        for kind in ReminderKind.allCases { schedule(kind) }
    }

    private func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        default:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    private func schedule(_ kind: ReminderKind) {
        let center = UNUserNotificationCenter.current()
        let id = "reminder.\(kind.rawValue)"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard isOn(kind) else { return }

        let content = UNMutableNotificationContent()
        content.title = kind.title
        content.body = kind.body
        content.sound = .default
        content.userInfo = ["route": kind.rawValue]

        let m = minutes[kind] ?? kind.defaultMinutes
        var when = DateComponents()
        when.hour = m / 60
        when.minute = m % 60
        when.weekday = kind.weekday
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

/// وجهة يفتحها التطبيق عند الضغط على تذكير
@MainActor
@Observable
final class RouteInbox {
    static let shared = RouteInbox()
    var pending: ReminderKind?
}

/// يستقبل الضغط على الإشعارات ويعرضها والتطبيق مفتوح
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let raw = response.notification.request.content.userInfo["route"] as? String
        Task { @MainActor in
            RouteInbox.shared.pending = raw.flatMap(ReminderKind.init(rawValue:))
        }
        completionHandler()
    }
}
