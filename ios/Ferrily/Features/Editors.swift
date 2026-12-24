import SwiftUI

extension Schedule {
    /// "Chosen days" needs at least one day.
    var hasDays: Bool { pattern != .weekdays || !weekdays.isEmpty }

    var summary: String {
        let clock = times.sorted().map(MinuteLabel.text).joined(separator: ", ")
        return "\(pattern.label), \(clock)"
    }
}

/// A row with a title on the left and a control on the right, at least 44 pt high.
struct SettingRow<Control: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            Text(title).foregroundStyle(Palette.ink)
            Spacer(minLength: 8)
            control
        }
        .frame(minHeight: 44)
    }
}

/// Days and times of the iron. Used in the first-run questions and in the plan.
struct ScheduleEditor: View {
    @Binding var schedule: Schedule

    private var calendar: Calendar { .current }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Days", selection: $schedule.pattern) {
                ForEach(Schedule.Pattern.allCases) { Text(verbatim: $0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            switch schedule.pattern {
            case .everyDay:
                EmptyView()
            case .everyOtherDay:
                DatePicker("A day with iron", selection: anchor, displayedComponents: .date).frame(minHeight: 44)
            case .weekdays:
                weekdayRow
            }
            ForEach(schedule.times.indices, id: \.self) { index in
                DatePicker(selection: time(index), displayedComponents: .hourAndMinute) {
                    schedule.times.count == 1 ? Text("Time") : Text("Time \(index + 1)")
                }
                .frame(minHeight: 44)
            }
            HStack {
                if schedule.times.count < Schedule.maxTimes {
                    Button("Add a time") { addTime() }.buttonStyle(QuietButton())
                }
                if schedule.times.count > 1 {
                    Button("Remove the last") { schedule.times.removeLast() }.buttonStyle(QuietButton())
                }
            }
        }
    }

    private var weekdayRow: some View {
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        return HStack(spacing: 4) {
            ForEach(order, id: \.self) { day in
                let on = schedule.weekdays.contains(day)
                Button {
                    if on { schedule.weekdays.remove(day) } else { schedule.weekdays.insert(day) }
                } label: {
                    Text(verbatim: calendar.veryShortStandaloneWeekdaySymbols[day - 1])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? Color.white : Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(on ? Palette.fill : Palette.bg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: calendar.standaloneWeekdaySymbols[day - 1]))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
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

/// What to keep away from iron and for how long. Every number is the user's to change.
struct GapsEditor: View {
    @Binding var rules: [GapRule]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach($rules) { $rule in
                Toggle(isOn: isOn($rule)) {
                    Label { Text(verbatim: rule.item.label).foregroundStyle(Palette.ink) } icon: {
                        Image(systemName: rule.item.symbol).foregroundStyle(Palette.accent)
                    }
                }
                .tint(Palette.fill)
                .frame(minHeight: 44)
                if rule.on {
                    Stepper(value: $rule.minutes, in: GapRule.allowedMinutes, step: 30) {
                        Text("Gap: \(GapLabel.text(rule.minutes))").font(.subheadline).foregroundStyle(Palette.muted)
                    }
                    .frame(minHeight: 44)
                    if rule.item == .antibiotic {
                        Text("The gap depends on the antibiotic. Set the one your pharmacist gives you.")
                            .font(.footnote).foregroundStyle(Palette.accent)
                    }
                }
                if rule.item != rules.last?.item { Divider().overlay(Palette.line) }
            }
        }
    }

    private func isOn(_ rule: Binding<GapRule>) -> Binding<Bool> {
        Binding(get: { rule.wrappedValue.on },
                set: { on in
                    rule.wrappedValue.on = on
                    if on, rule.wrappedValue.minutes < GapRule.allowedMinutes.lowerBound { rule.wrappedValue.minutes = 240 }
                })
    }
}
