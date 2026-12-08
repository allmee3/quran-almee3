import Foundation
import Observation

/// خطة ختمة: عدد الأيام، وتاريخ البدء، والأيام التي أُتمّ وردها
struct KhatmaPlan: Codable, Equatable {
    var days: Int
    var start: Date
    var completed: Set<Int> = []
}

@MainActor
@Observable
final class KhatmaStore {
    static let shared = KhatmaStore()
    static let dayOptions = [3, 7, 10, 15, 20, 30, 60]

    private(set) var plan: KhatmaPlan?
    @ObservationIgnored private let key = "khatma.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(KhatmaPlan.self, from: data) {
            plan = saved
        }
    }

    static func pagesPerDay(days: Int) -> Int {
        Int((Double(QuranStore.pageCount) / Double(max(days, 1))).rounded(.up))
    }

    /// صفحات ورد يوم معيّن (١...عدد الأيام)
    func range(day: Int) -> ClosedRange<Int>? {
        guard let plan else { return nil }
        let per = Self.pagesPerDay(days: plan.days)
        let first = (day - 1) * per + 1
        guard first <= QuranStore.pageCount else { return nil }
        return first...min(day * per, QuranStore.pageCount)
    }

    /// أيام الخطة الفعلية (قد تقل عن المختار إذا انتهت الصفحات مبكرًا)
    var totalDays: Int {
        guard let plan else { return 0 }
        return (1...plan.days).last(where: { range(day: $0) != nil }) ?? plan.days
    }

    /// الورد الحالي: أول يوم لم يُتمّ بعد
    var currentDay: Int? {
        guard plan != nil else { return nil }
        return (1...totalDays).first { !(plan?.completed.contains($0) ?? false) }
    }

    /// اليوم بحسب التاريخ منذ بدء الخطة
    var calendarDay: Int {
        guard let plan else { return 1 }
        let start = Calendar.current.startOfDay(for: plan.start)
        let today = Calendar.current.startOfDay(for: Date())
        let diff = Calendar.current.dateComponents([.day], from: start, to: today).day ?? 0
        return min(max(diff + 1, 1), totalDays)
    }

    /// كم يومًا تأخر المستخدم عن الخطة
    var behindBy: Int {
        guard let current = currentDay else { return 0 }
        return max(0, calendarDay - current)
    }

    var progress: Double {
        guard let plan, totalDays > 0 else { return 0 }
        return Double(plan.completed.count) / Double(totalDays)
    }

    var isFinished: Bool { plan != nil && currentDay == nil }

    func start(days: Int) {
        plan = KhatmaPlan(days: days, start: Date())
        save()
    }

    func cancel() {
        plan = nil
        UserDefaults.standard.removeObject(forKey: key)
    }

    func completeCurrent() {
        guard let day = currentDay else { return }
        plan?.completed.insert(day)
        save()
    }

    func toggle(day: Int) {
        guard plan != nil else { return }
        if plan!.completed.contains(day) { plan!.completed.remove(day) } else { plan!.completed.insert(day) }
        save()
    }

    private func save() {
        guard let plan, let data = try? JSONEncoder().encode(plan) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
