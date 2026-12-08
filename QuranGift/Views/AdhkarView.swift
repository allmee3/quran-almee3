import SwiftUI

struct AdhkarView: View {
    @Environment(AppState.self) private var app
    /// عدد مرات القراءة لكل ذكر، مفتاحه: الوقت + المعرّف
    @State private var counts: [String: Int] = [:]
    @State private var tapTick = 0

    private var mode: AdhkarMode { app.adhkarMode }
    private var list: [Dhikr] { AdhkarData.list(for: mode) }

    private func key(_ d: Dhikr) -> String { mode.rawValue + "." + d.id }
    private func done(_ d: Dhikr) -> Int { counts[key(d)] ?? 0 }
    private func finished(_ d: Dhikr) -> Bool { done(d) >= d.count }
    private var finishedCount: Int { list.filter { finished($0) }.count }

    var body: some View {
        @Bindable var app = app
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("الأذكار")
                        .font(Theme.quran(32, bold: true))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Button {
                        for d in list { counts[key(d)] = nil }
                    } label: {
                        Label("إعادة", systemImage: "arrow.counterclockwise")
                            .font(.subheadline)
                    }
                    .foregroundStyle(Theme.navy)
                }

                Picker("نوع الأذكار", selection: $app.adhkarMode) {
                    ForEach(AdhkarMode.allCases) { m in
                        Text(m.title).tag(m)
                    }
                }
                .pickerStyle(.segmented)

                VStack(spacing: 8) {
                    HStack {
                        Text("التقدم")
                        Spacer()
                        Text("\(finishedCount.arabic) من \(list.count.arabic)")
                    }
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    ProgressView(value: Double(finishedCount), total: Double(max(list.count, 1)))
                        .tint(Theme.navy)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 12)

            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(list) { d in
                        card(d)
                    }
                    Text(app.launchDua)
                        .font(Theme.quran(17))
                        .foregroundStyle(Theme.goldText)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 12)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(Theme.ivory)
        .sensoryFeedback(.impact(weight: .light), trigger: tapTick)
    }

    private func card(_ d: Dhikr) -> some View {
        let isDone = finished(d)
        let left = max(d.count - done(d), 0)
        return Button {
            guard !isDone else { return }
            counts[key(d), default: 0] += 1
            tapTick += 1
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                if let title = d.title {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.goldDark)
                }
                Text(d.text(for: mode))
                    .font(Theme.quran(20))
                    .lineSpacing(8)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack {
                    Text(d.countLabel)
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Group {
                        if isDone {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.bold))
                        } else {
                            Text(left.arabic)
                                .font(.body.weight(.semibold))
                        }
                    }
                    .foregroundStyle(isDone ? Theme.navy : .white)
                    .frame(minWidth: 56, minHeight: 44)
                    .padding(.horizontal, 6)
                    .background(isDone ? Theme.navySoft : Theme.navy, in: Capsule())
                }
            }
            .padding(18)
            .background(isDone ? Color(hex: 0xF1F5FA) : .white, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(isDone ? Color(hex: 0xCCD8E8) : Theme.line))
        }
        .buttonStyle(.plain)
        .accessibilityHint(isDone ? "تم" : "اضغط للعد، المتبقي \(left)")
    }
}
