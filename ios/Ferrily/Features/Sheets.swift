import SwiftData
import SwiftUI

struct AddEffectView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind = SideEffect.constipation
    @State private var severity = 1
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Picker("What", selection: $kind) {
                    ForEach(SideEffect.allCases) { Text(verbatim: $0.label).tag($0) }
                }
                Picker("How strong", selection: $severity) {
                    ForEach(1...3, id: \.self) { Text(verbatim: SeverityLabel.text($0)).tag($0) }
                }
                .pickerStyle(.segmented)
                TextField("Note for your doctor (optional)", text: $note, axis: .vertical).lineLimit(1...4)
                Section {
                    if kind == .darkStool {
                        Text("Iron leaflets list darker stools as a common effect. If they are tarry, bloody or come with pain, contact a doctor right away.")
                    } else if severity == 3 {
                        Text("Contact your doctor or pharmacist about a severe side effect.")
                    } else {
                        Text("If a side effect bothers you, your pharmacist or doctor can suggest what to change.")
                    }
                }
                .font(.footnote).foregroundStyle(Palette.muted)
            }
            .navigationTitle("Side effect")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        context.insert(EffectLog(kind: kind, severity: severity,
                                                 note: note.trimmingCharacters(in: .whitespacesAndNewlines), at: Date()))
                        Journal(context: context).save()
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// The weekly check-in: five quick ratings in the user's own judgement.
struct CheckInView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var scores: [Feeling: Int] = [:]
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.gap) {
                    Text("How you felt this week, to show your doctor. Skip any line.")
                        .font(.subheadline).foregroundStyle(Palette.muted)
                    ForEach(Feeling.allCases) { feeling in
                        Card {
                            Label(feeling.label, systemImage: feeling.symbol).font(.headline).foregroundStyle(Palette.ink)
                            HStack(spacing: 8) {
                                ForEach(1...5, id: \.self) { value in
                                    scoreButton(feeling, value)
                                }
                            }
                            HStack {
                                Text("Bad week")
                                Spacer()
                                Text("Good week")
                            }
                            .font(.caption).foregroundStyle(Palette.muted)
                        }
                    }
                    Card {
                        TextField("Anything else? (optional)", text: $note, axis: .vertical).lineLimit(1...4)
                    }
                    Button("Save") { save() }
                        .buttonStyle(FilledButton())
                        .disabled(scores.isEmpty)
                }
                .screen()
            }
            .background(Palette.bg)
            .navigationTitle("Your week")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Not now") { dismiss() } }
            }
        }
    }

    private func scoreButton(_ feeling: Feeling, _ value: Int) -> some View {
        let on = scores[feeling] == value
        return Button {
            scores[feeling] = on ? nil : value
        } label: {
            Text(verbatim: "\(value)")
                .font(.headline)
                .foregroundStyle(on ? .white : Palette.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(on ? Palette.fill : Palette.bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(feeling.label): \(value) of 5"))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func save() {
        let raw = Dictionary(uniqueKeysWithValues: scores.map { ($0.key.rawValue, $0.value) })
        context.insert(CheckIn(scores: raw, note: note.trimmingCharacters(in: .whitespacesAndNewlines), at: Date()))
        Journal(context: context).save()
        dismiss()
    }
}

struct WidgetHelpView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("widgetTipDone") private var widgetTipDone = false

    private let steps: [LocalizedStringKey] = [
        "Touch and hold an empty spot on your Home Screen until the apps jiggle.",
        "Tap Edit, then Add Widget, and search for Ferrily.",
        "Pick a size and tap Add Widget.",
        "For the Lock Screen: touch and hold it, tap Customize, then add Ferrily under the clock.",
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.gap) {
                    lockPreview
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 14) {
                            Text(verbatim: "\(index + 1)")
                                .font(.headline).foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Palette.fill, in: Circle())
                            Text(step).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text("After you log your iron, the gap also counts down on your Lock Screen by itself.")
                        .font(.subheadline).foregroundStyle(Palette.muted)
                    Button("Got it") {
                        widgetTipDone = true
                        dismiss()
                    }
                    .buttonStyle(FilledButton())
                }
                .screen()
            }
            .background(Palette.bg)
            .navigationTitle("Add the widget")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents(Demo.isOn ? [.large] : [.medium, .large])
    }

    /// A drawing of the Lock Screen with the countdown, in the user's own color: what they get after logging iron.
    private var lockPreview: some View {
        let theme = GlanceStore.load()?.theme ?? .ember
        let real = Date()
        let now = Demo.isOn ? Calendar.current.date(bySettingHour: 9, minute: 41, second: 0, of: real) ?? real : real
        let until = now.addingTimeInterval(25 * 60)
        return VStack(spacing: 6) {
            Text(now, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
            Text(now, style: .time)
                .font(.system(size: 64, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 14) {
                Image(systemName: "cup.and.saucer.fill").font(.title2).foregroundStyle(theme.glowColors[0])
                VStack(alignment: .leading, spacing: 2) {
                    Text("Gap ends").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                    Text(until, style: .time).font(.headline).foregroundStyle(.white)
                }
                Spacer(minLength: 0)
                Text(timerInterval: real...real.addingTimeInterval(25 * 60), countsDown: true)
                    .font(.system(.title, design: .rounded).weight(.heavy)).monospacedDigit()
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                    .multilineTextAlignment(.trailing)
            }
            .padding(16)
            .background(Color(hex: theme.colors[0]), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .padding(.top, 10)
        }
        .padding(.horizontal, 18).padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .background(Color(red: 0.07, green: 0.09, blue: 0.13), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// A logged time the user wants to correct: they took it earlier than they tapped.
struct TimeEdit: Identifiable {
    let id = UUID()
    let title: String
    let date: Date
    let save: (Date) -> Void
}

struct TimeEditSheet: View {
    let edit: TimeEdit
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            VStack(spacing: Metrics.gap) {
                DatePicker("When", selection: $date, in: Calendar.current.startOfDay(for: edit.date)...max(Date(), edit.date),
                           displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                Button("Save") {
                    edit.save(date)
                    dismiss()
                }
                .buttonStyle(FilledButton())
                Spacer(minLength: 0)
            }
            .screen()
            .background(Palette.bg)
            .navigationTitle(Text(verbatim: edit.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .onAppear { date = edit.date }
        }
        .presentationDetents([.medium])
    }
}

/// One past day from the calendar: what was planned, what was logged, and a way to fix it.
struct DaySheet: View {
    let day: Date
    let plan: Plan

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<DoseLog> { $0.deletedAt == nil }) private var doseLogs: [DoseLog]

    private var journal: Journal { Journal(context: context) }

    var body: some View {
        let calendar = Calendar.current
        let key = DayKey.of(day, calendar: calendar)
        let planned = plan.timeline.doses(on: day, calendar: calendar)
        let logs = doseLogs.filter { $0.day == key }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.gap) {
                    if planned.isEmpty && logs.isEmpty {
                        Text("No iron was planned for this day.").foregroundStyle(Palette.muted)
                    }
                    ForEach(planned) { dose in
                        Card { row(dose, log: logs.first { $0.slot == dose.slot }) }
                    }
                    ForEach(logs.filter { $0.slot == DoseRecord.extraSlot }) { log in
                        Card {
                            HStack {
                                Text("Extra iron, \(log.takenAt?.clock ?? "")").foregroundStyle(Palette.ink)
                                Spacer()
                                Button("Remove") { journal.remove(log) }.buttonStyle(QuietButton())
                            }
                        }
                    }
                }
                .screen()
            }
            .background(Palette.bg)
            .navigationTitle(Text(day, format: .dateTime.weekday(.wide).day().month(.wide)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func row(_ dose: PlannedDose, log: DoseLog?) -> some View {
        Text("Iron planned for \(dose.at.clock)").font(.headline).foregroundStyle(Palette.ink)
        if let log {
            HStack {
                if let taken = log.takenAt { Text("Taken at \(taken.clock)") } else { Text("Skipped") }
                Spacer()
                Button("Remove") { journal.remove(log) }.buttonStyle(QuietButton())
            }
            .foregroundStyle(Palette.muted)
        } else {
            Text("Not logged").foregroundStyle(Palette.muted)
            HStack(spacing: 10) {
                Button("I took it") { journal.log(dose, takenAt: min(dose.at, Date())) }.buttonStyle(FilledButton())
                Button("I skipped it") { journal.log(dose, takenAt: nil) }.buttonStyle(QuietButton())
            }
        }
    }
}
