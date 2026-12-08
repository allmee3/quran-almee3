import SwiftUI
import UIKit

/// تفعيل التذكيرات واختيار أوقاتها
struct RemindersView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var manager: ReminderManager { ReminderManager.shared }

    var body: some View {
        @Bindable var manager = manager
        NavigationStack {
            List {
                ForEach(ReminderKind.allCases) { kind in
                    Section {
                        Toggle(isOn: Binding(
                            get: { manager.isOn(kind) },
                            set: { on in Task { await manager.setOn(kind, on) } }
                        )) {
                            Label(kind.title, systemImage: kind.symbol)
                        }
                        if manager.isOn(kind) {
                            DatePicker(kind == .kahf ? "الوقت كل جمعة" : "الوقت كل يوم",
                                       selection: Binding(
                                        get: { manager.time(kind) },
                                        set: { manager.setTime(kind, $0) }
                                       ),
                                       displayedComponents: .hourAndMinute)
                        }
                    } footer: {
                        if kind == .khatma {
                            Text("يذكّرك بورد الختمة التي بدأتها من «ختمتي».")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.ivory)
            .navigationTitle("التذكيرات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { dismiss() }
                }
            }
            .alert("الإشعارات متوقفة", isPresented: $manager.deniedAlert) {
                Button("فتح الإعدادات") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Button("لاحقًا", role: .cancel) {}
            } message: {
                Text("اسمح للتطبيق بالإشعارات من إعدادات الجهاز حتى تصلك التذكيرات.")
            }
        }
    }
}
