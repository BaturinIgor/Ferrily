import SwiftData
import SwiftUI

extension Schedule {
    /// "Chosen days" needs at least one day.
    var hasDays: Bool { pattern != .weekdays || !weekdays.isEmpty }
}

struct PlanView: View {
    @Environment(\.modelContext) private var context
    @Bindable var plan: Plan

    var body: some View {
        NavigationStack {
            Form {
                Section("Your iron") {
                    TextField("Name on the pack", text: $plan.medicine)
                    TextField("Dose on the label", text: $plan.dose)
                }
                ScheduleSection(schedule: $plan.schedule)
                RulesSection(rules: $plan.rules)
                Section("Reminders") {
                    Toggle("When it's time for iron", isOn: $plan.remindDose)
                    Toggle("When the window is over", isOn: $plan.remindWindow)
                }
                Section("Good to know") {
                    Text("Forgot a dose? Many leaflets say to take it when you remember, unless the next one is nearly due. Never take two at once. Check your own leaflet.")
                    Text("Keep iron out of reach of children. Too much is dangerous: get medical help right away, even if there are no symptoms.")
                }
            }
            .navigationTitle("Plan")
            .onDisappear { save() }
            .onChange(of: plan.scheduleData) { save() }
            .onChange(of: plan.rulesData) { save() }
            .onChange(of: plan.remindDose) { save() }
            .onChange(of: plan.remindWindow) { save() }
        }
    }

    private func save() {
        try? context.save()
        Task { await ReminderScheduler.sync(context) }
    }
}

struct ScheduleSection: View {
    @Binding var schedule: Schedule

    private var calendar: Calendar { .current }

    var body: some View {
        Section {
            Picker("Days", selection: $schedule.pattern) {
                ForEach(Schedule.Pattern.allCases) { Text(verbatim: $0.label).tag($0) }
            }
            switch schedule.pattern {
            case .everyDay:
                EmptyView()
            case .everyOtherDay:
                DatePicker("A day with iron", selection: anchor, displayedComponents: .date)
            case .weekdays:
                ForEach(1...7, id: \.self) { day in
                    Toggle(isOn: weekday(day)) { Text(verbatim: calendar.standaloneWeekdaySymbols[day - 1]) }
                }
            }
            ForEach(schedule.times.indices, id: \.self) { index in
                DatePicker("Time", selection: time(index), displayedComponents: .hourAndMinute)
            }
            if schedule.times.count < Schedule.maxTimes {
                Button("Add another time") { addTime() }
            }
            if schedule.times.count > 1 {
                Button("Remove the last time", role: .destructive) { schedule.times.removeLast() }
            }
        } header: {
            Text("Schedule")
        } footer: {
            Text("Copy it from your prescription or label.")
        }
    }

    private func addTime() {
        // A free time, so two doses never land on the same minute.
        var minute = ((schedule.times.max() ?? 600) + 360) % 1440
        while schedule.times.contains(minute) { minute = (minute + 60) % 1440 }
        schedule.times.append(minute)
    }

    private var anchor: Binding<Date> {
        Binding(get: { DayKey.date(schedule.anchorDay, calendar: calendar) ?? Date() },
                set: { schedule.anchorDay = DayKey.of($0, calendar: calendar) })
    }

    private func weekday(_ day: Int) -> Binding<Bool> {
        Binding(get: { schedule.weekdays.contains(day) },
                set: { if $0 { schedule.weekdays.insert(day) } else { schedule.weekdays.remove(day) } })
    }

    private func time(_ index: Int) -> Binding<Date> {
        Binding(
            get: {
                // The row can still ask for its value while it is being removed.
                let minutes = schedule.times.indices.contains(index) ? schedule.times[index] : 0
                return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
            },
            set: {
                let parts = calendar.dateComponents([.hour, .minute], from: $0)
                let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                guard schedule.times.indices.contains(index), !schedule.times.contains(minute) else { return }
                schedule.times[index] = minute
            })
    }
}

struct RulesSection: View {
    @Binding var rules: [GapRule]

    var body: some View {
        Section {
            ForEach($rules) { $rule in
                Toggle(isOn: isOn($rule)) { Label(rule.item.label, systemImage: rule.item.symbol) }
                if rule.on {
                    Stepper(value: $rule.minutes, in: GapRule.allowedMinutes, step: 30) {
                        Text("Keep \(GapLabel.text(rule.minutes)) apart")
                    }
                    if rule.item == .antibiotic {
                        Text("The gap depends on the antibiotic. Set the one your pharmacist gives you.")
                            .font(.footnote).foregroundStyle(Palette.rustText)
                    }
                }
            }
        } header: {
            Text("Keep away from iron")
        } footer: {
            Text("These gaps are starting points from public leaflets, and leaflets differ. If your pharmacist or leaflet says something else, change them.")
        }
    }

    private func isOn(_ rule: Binding<GapRule>) -> Binding<Bool> {
        Binding(get: { rule.wrappedValue.on },
                set: { on in
                    rule.wrappedValue.on = on
                    if on, rule.wrappedValue.minutes < GapRule.allowedMinutes.lowerBound {
                        rule.wrappedValue.minutes = 240
                    }
                })
    }
}
