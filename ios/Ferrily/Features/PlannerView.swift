import SwiftData
import SwiftUI

/// Plus: put in what you usually have and when, and see the times of day that keep every gap you set.
/// It only does the arithmetic with the user's own numbers.
struct PlannerView: View {
    @Bindable var plan: Plan
    @Environment(\.modelContext) private var context
    @State private var store = PlusStore.shared

    private var habits: Binding<[Habit]> {
        Binding(get: { plan.habits }, set: { plan.habits = $0; save() })
    }

    var body: some View {
        SettingsPage(title: "Fit iron into my day") {
            if store.isPlus {
                dayCard
                habitsCard
                resultCard
                Footnote("The times only keep the gaps you set. Whether iron goes with food or on an empty stomach is on your label.")
            } else {
                locked
            }
        }
    }

    private var locked: some View {
        Card {
            HStack { Text("Fit iron into my day").font(.headline).foregroundStyle(Palette.ink); PlusBadge() }
            Text(verbatim: Plus.Feature.planner.summary).foregroundStyle(Palette.muted)
            Button("See Ferrily Plus") { AppRouter.shared.showPlus(.planner) }.buttonStyle(FilledButton())
        }
    }

    private var dayCard: some View {
        Card {
            Text("My day").font(.headline).foregroundStyle(Palette.ink)
            DatePicker("I get up", selection: minute(\.wake), displayedComponents: .hourAndMinute).frame(minHeight: 44)
            DatePicker("I go to bed", selection: minute(\.sleep), displayedComponents: .hourAndMinute).frame(minHeight: 44)
        }
    }

    private var habitsCard: some View {
        Card {
            Text("What I usually have").font(.headline).foregroundStyle(Palette.ink)
            ForEach(habits) { $habit in
                HStack(spacing: 8) {
                    Menu {
                        Picker("What", selection: $habit.item) {
                            ForEach(AvoidItem.allCases) { Text(verbatim: $0.label).tag($0) }
                        }
                    } label: {
                        // A label of our own: the system one wraps long names over three lines.
                        HStack(spacing: 4) {
                            Text(verbatim: habit.item.label).lineLimit(1).minimumScaleFactor(0.7)
                            Image(systemName: "chevron.up.chevron.down").font(.caption2)
                        }
                        .foregroundStyle(Palette.accent)
                        .frame(minHeight: 44)
                    }
                    Spacer(minLength: 0)
                    DatePicker("When", selection: time($habit.minute), displayedComponents: .hourAndMinute).labelsHidden()
                    Button { habits.wrappedValue.removeAll { $0.id == habit.id } } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(Palette.idle).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(Text("Remove"))
                }
                .frame(minHeight: 44)
            }
            Button("Add something") {
                habits.wrappedValue.append(Habit(item: .coffeeTea, minute: 480))
            }
            .buttonStyle(QuietButton())
            .disabled(plan.habits.count >= 8)
        }
    }

    @ViewBuilder
    private var resultCard: some View {
        let planner = DayPlanner.make(habits: plan.habits, rules: plan.rules, wake: plan.wake, sleep: plan.sleep)
        let off = Set(plan.habits.map(\.item)).filter { item in !plan.rules.contains { $0.item == item && $0.isActive } }
        Card(tint: planner.slots.isEmpty ? Palette.accentSoft : Palette.goodSoft) {
            if planner.best != nil {
                Text("Times that keep every gap").font(.headline).foregroundStyle(Palette.ink)
                ForEach(planner.slots, id: \.from) { slot in
                    HStack {
                        Text(verbatim: slot.length == 0 ? MinuteLabel.text(slot.from) : "\(MinuteLabel.text(slot.from)) – \(MinuteLabel.text(slot.to))")
                            .font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink)
                    }
                }
                Text("Your iron is set for \(plan.timeline.current.times.sorted().map(MinuteLabel.text).joined(separator: ", ")).")
                    .font(.subheadline).foregroundStyle(Palette.muted)
                NavigationLink(value: PlanView.Screen.schedule) { Text("Change the schedule") }
                    .font(.subheadline.weight(.semibold))
            } else {
                Text("No time of day keeps every gap").font(.headline).foregroundStyle(Palette.ink)
                if !planner.blockers.isEmpty {
                    Text("A time opens up if one of these moves: \(planner.blockers.map(\.label).joined(separator: ", ")).")
                        .foregroundStyle(Palette.muted)
                }
                Text("Your pharmacist can tell you which gap matters most.").font(.subheadline).foregroundStyle(Palette.muted)
            }
        }
        if !off.isEmpty {
            Footnote("Not counted, because its gap is switched off: \(off.map(\.label).sorted().joined(separator: ", ")).")
        }
    }

    private func minute(_ key: ReferenceWritableKeyPath<Plan, Int>) -> Binding<Date> {
        time(Binding(get: { plan[keyPath: key] }, set: { plan[keyPath: key] = $0; save() }))
    }

    private func time(_ minute: Binding<Int>) -> Binding<Date> {
        let calendar = Calendar.current
        return Binding(
            get: { calendar.date(bySettingHour: minute.wrappedValue / 60 % 24, minute: minute.wrappedValue % 60, second: 0, of: Date()) ?? Date() },
            set: {
                let parts = calendar.dateComponents([.hour, .minute], from: $0)
                minute.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            })
    }

    private func save() { Journal(context: context).save() }
}
