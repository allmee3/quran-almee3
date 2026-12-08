import SwiftUI

/// خطة الختمة: اختيار المدة، ورد اليوم، وتقدّم الأيام
struct KhatmaView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var days = 30
    @State private var confirmCancel = false
    @State private var showReminders = false

    private var khatma: KhatmaStore { KhatmaStore.shared }

    var body: some View {
        NavigationStack {
            List {
                if khatma.plan == nil {
                    newPlan
                } else {
                    activePlan
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.ivory)
            .navigationTitle("ختمتي")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
            }
            .confirmationDialog("إلغاء الختمة الحالية؟", isPresented: $confirmCancel, titleVisibility: .visible) {
                Button("إلغاء الختمة", role: .destructive) { khatma.cancel() }
                Button("تراجع", role: .cancel) {}
            } message: {
                Text("سيُمسح تقدّمك في هذه الختمة.")
            }
            .sheet(isPresented: $showReminders) { RemindersView() }
        }
    }

    // MARK: - خطة جديدة

    @ViewBuilder
    private var newPlan: some View {
        Section {
            Picker("المدة", selection: $days) {
                ForEach(KhatmaStore.dayOptions, id: \.self) { d in
                    Text("\(d.arabic) يومًا").tag(d)
                }
            }
            .pickerStyle(.menu)
            LabeledContent("الورد اليومي", value: "\(KhatmaStore.pagesPerDay(days: days).arabic) صفحة تقريبًا")
        } header: {
            Text("في كم يومًا تريد أن تختم؟")
        } footer: {
            Text("يقسّم التطبيق المصحف (٦٠٤ صفحات) على الأيام، ويذكّرك بوردك كل يوم إن شئت.")
        }

        Section {
            Button {
                khatma.start(days: days)
            } label: {
                Text("ابدأ الختمة")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - الخطة الحالية

    @ViewBuilder
    private var activePlan: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(khatma.isFinished ? "أتممت الختمة، تقبّل الله منك" : "التقدّم")
                        .font(.headline)
                        .foregroundStyle(Theme.navy)
                    Spacer()
                    Text("\((khatma.plan?.completed.count ?? 0).arabic) من \(khatma.totalDays.arabic) يومًا")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                ProgressView(value: khatma.progress)
                    .tint(Theme.gold)
                if khatma.behindBy > 0 {
                    Text("متأخر \(khatma.behindBy.arabic) يوم عن الخطة، لا بأس، أكمل من حيث وقفت")
                        .font(.caption)
                        .foregroundStyle(Theme.goldDark)
                }
            }
            .padding(.vertical, 4)

            if let day = khatma.currentDay, let range = khatma.range(day: day) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ورد اليوم \(day.arabic)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text("من صفحة \(range.lowerBound.arabic) إلى صفحة \(range.upperBound.arabic)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                Button {
                    app.searchTarget = nil
                    app.openMushaf(page: range.lowerBound)
                    dismiss()
                } label: {
                    Label("اقرأ الورد", systemImage: "book")
                }
                Button {
                    khatma.completeCurrent()
                } label: {
                    Label("أتممت ورد اليوم", systemImage: "checkmark.circle")
                }
            }
        }

        Section {
            Button {
                showReminders = true
            } label: {
                Label("تذكير يومي بالورد", systemImage: "bell")
            }
        }

        Section("الأيام") {
            ForEach(1...max(khatma.totalDays, 1), id: \.self) { day in
                if let range = khatma.range(day: day) {
                    let done = khatma.plan?.completed.contains(day) ?? false
                    Button {
                        khatma.toggle(day: day)
                    } label: {
                        HStack {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(done ? Theme.gold : Theme.muted)
                            Text("اليوم \(day.arabic)")
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Text("ص \(range.lowerBound.arabic)–\(range.upperBound.arabic)")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
            }
        }

        Section {
            if khatma.isFinished {
                Button("ابدأ ختمة جديدة") {
                    let d = khatma.plan?.days ?? 30
                    khatma.start(days: d)
                }
            }
            Button("إلغاء الختمة", role: .destructive) { confirmCancel = true }
        }
    }
}
