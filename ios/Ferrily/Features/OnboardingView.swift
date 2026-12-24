import SwiftData
import SwiftUI

struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @State private var medicine = ""
    @State private var dose = ""
    @State private var schedule = Schedule(anchorDay: DayKey.of(Date(), calendar: .current))
    @State private var rules = GapRule.starting

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Ferrily keeps coffee, milk and other medicines away from the iron you were told to take. It doesn't tell you whether you need iron or how much.")
                        .foregroundStyle(Palette.muted)
                }
                Section("Your iron") {
                    TextField("Name on the pack", text: $medicine)
                    TextField("Dose on the label", text: $dose)
                }
                ScheduleSection(schedule: $schedule)
                RulesSection(rules: $rules)
            }
            .navigationTitle("Set up your plan")
            .safeAreaInset(edge: .bottom) {
                Button("Start") { start() }
                    .buttonStyle(FilledButton())
                    .disabled(!schedule.hasDays)
                    .padding()
                    .background(.bar)
            }
        }
    }

    private func start() {
        let plan = Plan()
        plan.medicine = medicine.trimmingCharacters(in: .whitespaces)
        plan.dose = dose.trimmingCharacters(in: .whitespaces)
        plan.schedule = schedule
        plan.rules = rules
        context.insert(plan)
        try? context.save()
        Task {
            await ReminderScheduler.requestPermission()
            await ReminderScheduler.sync(context)
        }
    }
}
