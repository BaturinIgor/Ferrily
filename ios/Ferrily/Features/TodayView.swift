import SwiftData
import SwiftUI

struct TodayView: View {
    let plan: Plan

    @Environment(\.modelContext) private var context
    @Query(sort: \DoseLog.loggedAt, order: .reverse) private var doseLogs: [DoseLog]
    @Query(sort: \IntakeLog.at, order: .reverse) private var intakeLogs: [IntakeLog]
    @Query(sort: \EffectLog.at, order: .reverse) private var effectLogs: [EffectLog]
    @State private var addingEffect = false
    @State private var confirmingEarly = false

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                content(now: timeline.date)
            }
            .background(Palette.bg)
            .navigationTitle("Today")
            .sheet(isPresented: $addingEffect) { AddEffectView() }
        }
    }

    private func content(now: Date) -> some View {
        let calendar = Calendar.current
        let schedule = plan.schedule, rules = plan.rules
        let day = IronDay.make(schedule: schedule, rules: rules, doses: doseLogs.map(\.record),
                               intakes: intakeLogs.compactMap(\.intake), now: now, calendar: calendar)
        let active = rules.filter(\.isActive)
        // The dial shows the longest food or drink gap: the part of the day to keep clear.
        let gap = active.filter { !$0.item.isMedicine }.map(\.minutes).max() ?? 0
        let parts = calendar.dateComponents([.hour, .minute], from: now)

        return ScrollView {
            VStack(spacing: 16) {
                DayDial(doseMinutes: dialMinutes(schedule, now: now, calendar: calendar), gap: gap,
                        nowMinute: (parts.hour ?? 0) * 60 + (parts.minute ?? 0),
                        summary: String(localized: "The ring shows 24 hours. The colored part is the time to keep clear around iron.")) {
                    headline(day, now: now)
                }
                .frame(maxWidth: 320)

                doseCard(day, now: now, calendar: calendar)

                if !active.isEmpty {
                    Card {
                        Text("Can I have it now?").font(.headline)
                        ForEach(active) { rule in
                            itemRow(rule, answer: day.answers[rule.item] ?? .clear, now: now)
                        }
                        Text("This is only about iron. Follow the leaflets of your other medicines too.")
                            .font(.footnote).foregroundStyle(Palette.muted)
                    }
                }

                logCard(now: now, calendar: calendar)
            }
            .padding(20)
        }
    }

    private func headline(_ day: IronDay, now: Date) -> some View {
        VStack(spacing: 6) {
            if let block = day.block, !day.pending.isEmpty {
                Text("Iron from").foregroundStyle(Palette.muted)
                Text(verbatim: block.until.clock(from: now)).font(.largeTitle.bold())
                Text(verbatim: block.item.label).font(.footnote).foregroundStyle(Palette.muted)
            } else if let next = day.nextDose, next.at <= now {
                Text("Your window is clear").font(.title2.bold())
                Text("Take your iron").foregroundStyle(Palette.muted)
            } else if let next = day.nextDose {
                Text(day.hasDosesToday ? "Next iron" : "No iron today").foregroundStyle(Palette.muted)
                Text(verbatim: next.at.clock(from: now)).font(.largeTitle.bold())
            } else {
                Text("No iron planned").font(.title2.bold())
            }
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.6)
        .foregroundStyle(Palette.ink)
    }

    @ViewBuilder
    private func doseCard(_ day: IronDay, now: Date, calendar: Calendar) -> some View {
        if let dose = day.pending.first {
            Card {
                HStack {
                    Text(verbatim: plan.medicine.isEmpty ? String(localized: "Iron") : plan.medicine).font(.headline)
                    Spacer()
                    Text(verbatim: dose.at.clock).foregroundStyle(Palette.muted)
                }
                if !plan.dose.isEmpty { Text(verbatim: plan.dose).foregroundStyle(Palette.muted) }
                Button("I took it") {
                    if day.block == nil { log(dose, takenAt: now) } else { confirmingEarly = true }
                }
                .buttonStyle(FilledButton())
                .confirmationDialog("Your window isn't clear yet", isPresented: $confirmingEarly, titleVisibility: .visible) {
                    Button("I already took it") { log(dose, takenAt: now) }
                    Button("Not yet", role: .cancel) {}
                }
                Button("Skip this one") { log(dose, takenAt: nil) }
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    private func itemRow(_ rule: GapRule, answer: IronDay.Answer, now: Date) -> some View {
        HStack(spacing: 12) {
            Image(systemName: rule.item.symbol).frame(width: 28).foregroundStyle(Palette.rustText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: rule.item.label)
                Group {
                    switch answer {
                    case .clear:
                        Text("Yes, it's far enough from iron")
                    case .wait(let until):
                        Text("Wait until \(until.clock(from: now))")
                    case .delaysDose(let from, let to):
                        Text("It would move your \(from.clock(from: now)) iron to \(to.clock(from: now))")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(answer == .clear ? Palette.muted : Palette.rustText)
            }
            Spacer()
            Button("Had it") {
                context.insert(IntakeLog(item: rule.item, at: now))
                save()
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(Text("Had it: \(rule.item.label)"))
        }
        .frame(minHeight: 48)
    }

    private func logCard(now: Date, calendar: Calendar) -> some View {
        let today = DayKey.of(now, calendar: calendar)
        let doses = doseLogs.filter { $0.day == today }
        let intakes = intakeLogs.filter { calendar.isDate($0.at, inSameDayAs: now) }
        let effects = effectLogs.filter { calendar.isDate($0.at, inSameDayAs: now) }
        return Card {
            Text("Logged today").font(.headline)
            ForEach(doses) { log in
                logRow(log.takenAt.map { String(localized: "Iron, \($0.clock)") } ?? String(localized: "Iron skipped"), log)
            }
            ForEach(intakes) { log in
                logRow("\(log.intake?.item.label ?? ""), \(log.at.clock)", log)
            }
            ForEach(effects) { log in
                logRow("\(log.record?.kind.label ?? ""), \(SeverityLabel.text(log.severity))", log)
            }
            if doses.isEmpty && intakes.isEmpty && effects.isEmpty {
                Text("Nothing yet").foregroundStyle(Palette.muted)
            }
            Button("Add a side effect") { addingEffect = true }.frame(minHeight: 44)
        }
    }

    private func logRow(_ text: String, _ model: any PersistentModel) -> some View {
        HStack {
            Text(verbatim: text)
            Spacer()
            Button("Undo") {
                context.delete(model)
                save()
            }
            .accessibilityLabel(Text("Undo: \(text)"))
        }
        .frame(minHeight: 44)
    }

    /// Where the doses sit on the ring: the real time once taken, the planned time before that.
    private func dialMinutes(_ schedule: Schedule, now: Date, calendar: Calendar) -> [Int] {
        let today = DayKey.of(now, calendar: calendar)
        let logs = doseLogs.filter { $0.day == today }
        func minute(_ date: Date) -> Int {
            calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        }
        let planned = schedule.doses(on: now, calendar: calendar)
            .filter { dose in !logs.contains { $0.slot == dose.slot } }
            .map { minute($0.at) }
        return Array(Set(planned + logs.compactMap(\.takenAt).map(minute))).sorted()
    }

    private func log(_ dose: PlannedDose, takenAt: Date?) {
        context.insert(DoseLog(day: dose.day, slot: dose.slot, takenAt: takenAt))
        save()
    }

    private func save() {
        try? context.save()
        Task { await ReminderScheduler.sync(context) }
    }
}

struct AddEffectView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind = SideEffect.constipation
    @State private var severity = 1

    var body: some View {
        NavigationStack {
            Form {
                Picker("What", selection: $kind) {
                    ForEach(SideEffect.allCases) { Text(verbatim: $0.label).tag($0) }
                }
                Picker("How strong", selection: $severity) {
                    ForEach(1...3, id: \.self) { Text(verbatim: SeverityLabel.text($0)).tag($0) }
                }
                if kind == .darkStool {
                    Text("Leaflets list darker stools as a common effect of iron. If they are tarry, bloody or come with pain, contact a doctor right away.")
                } else if severity == 3 {
                    Text("Contact your doctor or pharmacist about a severe side effect.")
                }
            }
            .navigationTitle("Side effect")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        context.insert(EffectLog(kind: kind, severity: severity, at: Date()))
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
