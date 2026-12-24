import Charts
import SwiftData
import SwiftUI

/// The course: how far along, the calendar, how the weeks felt, blood tests and patterns.
struct CourseView: View {
    let plan: Plan

    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<DoseLog> { $0.deletedAt == nil }) private var doseLogs: [DoseLog]
    @Query(filter: #Predicate<IntakeLog> { $0.deletedAt == nil }) private var intakeLogs: [IntakeLog]
    @Query(filter: #Predicate<EffectLog> { $0.deletedAt == nil }) private var effectLogs: [EffectLog]
    @Query(filter: #Predicate<BloodTest> { $0.deletedAt == nil }, sort: \BloodTest.at, order: .reverse)
    private var tests: [BloodTest]
    @Query(filter: #Predicate<CheckIn> { $0.deletedAt == nil }, sort: \CheckIn.at) private var checkIns: [CheckIn]

    @State private var month = Date()
    @State private var marker = BloodMarker.ferritin
    @State private var feeling = Feeling.energy
    @State private var sheet: Sheet? = Demo.screen == "test" ? .test : nil
    @State private var store = PlusStore.shared
    @State private var openDay: OpenDay?

    private struct OpenDay: Identifiable {
        let date: Date
        var id: Date { date }
    }

    private enum Sheet: String, Identifiable {
        case test, checkIn, paywall
        var id: String { rawValue }
    }

    private var calendar: Calendar { .current }
    private var doses: [DoseRecord] { DoseRecord.merged(doseLogs.map(\.record)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Metrics.gap) {
                    summaryCard
                    calendarCard
                    feelingCard
                    testsCard
                    patternsCard
                }
                .screen()
            }
            .background(Palette.bg)
            .navigationTitle("Course")
            .sheet(item: $openDay) { DaySheet(day: $0.date, plan: plan) }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .test: AddBloodTestView(marker: marker, unit: tests.first { $0.marker == marker }?.unit)
                case .checkIn: CheckInView()
                case .paywall: PaywallView(source: .patterns)
                }
            }
        }
    }

    // MARK: Summary

    private var summaryCard: some View {
        let now = Date()
        let course = CourseStats.make(started: plan.createdAt, doses: doses, tests: tests.map(\.record),
                                      checkIns: checkIns.map(\.record), nextTest: plan.nextBloodTest, now: now, calendar: calendar)
        return Card {
            HStack(alignment: .top, spacing: 12) {
                Stat(value: "\(course.day)", caption: "day of your course")
                Stat(value: "\(course.dosesTaken)", caption: "doses taken")
                if let days = course.daysToNextTest {
                    Stat(value: "\(days)", caption: "days to your next test")
                }
            }
            if plan.nextBloodTest == nil {
                Text("Add the date of your next blood test in For my doctor to count down to it.")
                    .font(.footnote).foregroundStyle(Palette.muted)
            }
        }
    }

    // MARK: Calendar

    private var calendarCard: some View {
        let history = History(timeline: plan.timeline, doses: doses, started: plan.createdAt, now: Date(), calendar: calendar)
        let weeks = History.weeks(of: month, calendar: calendar)
        let isCurrent = calendar.isDate(month, equalTo: Date(), toGranularity: .month)
        return Card {
            HStack {
                Text(month, format: .dateTime.month(.wide).year()).font(.headline).foregroundStyle(Palette.ink)
                Spacer()
                monthButton("chevron.left", label: "Previous month", by: -1)
                monthButton("chevron.right", label: "Next month", by: 1).disabled(isCurrent).opacity(isCurrent ? 0.3 : 1)
            }
            VStack(spacing: 6) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                    HStack(spacing: 6) {
                        ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                            dayCell(day, history: history)
                        }
                    }
                }
            }
            legend
            Text("Tap a day to see or fix what was logged.").font(.caption).foregroundStyle(Palette.muted)
        }
    }

    private func monthButton(_ symbol: String, label: LocalizedStringKey, by months: Int) -> some View {
        Button {
            month = calendar.date(byAdding: .month, value: months, to: month) ?? month
        } label: {
            Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(Palette.accent)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(Text(label))
    }

    @ViewBuilder
    private func dayCell(_ day: Date?, history: History) -> some View {
        if let day {
            let status = history.status(of: day)
            Button { openDay = OpenDay(date: day) } label: {
                Text(verbatim: "\(calendar.component(.day, from: day))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(textColor(status))
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(fillColor(status), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        if status == .open {
                            RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Palette.accent, lineWidth: 2)
                        }
                    }
            }
            .buttonStyle(.plain)
            .disabled(status == .outside)
            .accessibilityLabel(Text(verbatim: "\(day.formatted(date: .abbreviated, time: .omitted)), \(status.label)"))
        } else {
            Color.clear.frame(maxWidth: .infinity, minHeight: 40).accessibilityHidden(true)
        }
    }

    private func fillColor(_ status: DayStatus) -> Color {
        switch status {
        case .taken: return Palette.fill
        case .partly: return Palette.accentSoft
        case .skipped, .missed: return Palette.line
        case .rest, .open, .outside: return .clear
        }
    }

    private func textColor(_ status: DayStatus) -> Color {
        switch status {
        case .taken: return .white
        case .partly: return Palette.accent
        case .outside: return Palette.idle
        default: return Palette.ink
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            legendItem(Palette.fill, "Taken")
            legendItem(Palette.accentSoft, "Partly")
            legendItem(Palette.line, "Skipped or not logged")
        }
        .font(.caption).foregroundStyle(Palette.muted)
    }

    private func legendItem(_ color: Color, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(text)
        }
    }

    // MARK: Weekly check-ins

    private var feelingCard: some View {
        let records = checkIns.map(\.record)
        let points = FeelingTrend.points(feeling, in: records)
        return Card {
            HStack {
                Text("How your weeks felt").font(.headline).foregroundStyle(Palette.ink)
                Spacer()
                Button("Check in") { sheet = .checkIn }.buttonStyle(QuietButton())
            }
            if records.isEmpty {
                Text("Ferritin moves slowly. A 10-second check-in once a week keeps a record of how you feel in between, to show your doctor.")
                    .font(.subheadline).foregroundStyle(Palette.muted)
            } else {
                Picker("Feeling", selection: $feeling) {
                    ForEach(Feeling.allCases) { Text(verbatim: $0.label).tag($0) }
                }
                .pickerStyle(.menu)
                .tint(Palette.accent)
                Chart(Array(points.enumerated()), id: \.offset) { _, point in
                    LineMark(x: .value("Week", point.at), y: .value("Score", point.score))
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Palette.accent)
                    PointMark(x: .value("Week", point.at), y: .value("Score", point.score))
                        .foregroundStyle(Palette.accent)
                }
                .chartYScale(domain: 1...5)
                .chartYAxis { AxisMarks(values: [1, 3, 5]) }
                .frame(height: 150)
                .accessibilityLabel(Text("\(feeling.label), week by week"))
                Text("1 is a bad week, 5 is a good week. Your own ratings.").font(.caption).foregroundStyle(Palette.muted)
            }
        }
    }

    // MARK: Blood tests

    private var testsCard: some View {
        let shown = tests.filter { $0.marker == marker }
        // The unit of the latest result; older results in other units are converted to it.
        let unit = shown.first?.unit ?? marker.units[0]
        return Card {
            HStack {
                Text("Your entered results").font(.headline).foregroundStyle(Palette.ink)
                Spacer()
                Button("Add") { sheet = .test }.buttonStyle(QuietButton())
            }
            Picker("Test", selection: $marker) {
                ForEach(BloodMarker.allCases) { Text(verbatim: $0.label).tag($0) }
            }
            .pickerStyle(.menu)
            .tint(Palette.accent)
            if shown.isEmpty {
                Text("Copy results from your lab report to see them over time.").font(.subheadline).foregroundStyle(Palette.muted)
            } else {
                Chart(shown) { test in
                    LineMark(x: .value("Date", test.at), y: .value("Result", test.unit.convert(test.value, to: unit)))
                        .foregroundStyle(Palette.accent)
                    PointMark(x: .value("Date", test.at), y: .value("Result", test.unit.convert(test.value, to: unit)))
                        .foregroundStyle(Palette.accent)
                }
                .chartYAxisLabel(unit.rawValue)
                .frame(height: 170)
                ForEach(shown) { test in
                    testRow(test)
                }
            }
            Text("Ferrily shows what you entered. Ranges differ between labs: your doctor can tell you what a result means.")
                .font(.caption).foregroundStyle(Palette.muted)
        }
    }

    private func testRow(_ test: BloodTest) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(test.at, format: .dateTime.day().month().year()).foregroundStyle(Palette.ink)
                if !test.note.isEmpty { Text(verbatim: test.note).font(.caption).foregroundStyle(Palette.muted) }
            }
            Spacer()
            Text(verbatim: "\(test.value.formatted()) \(test.unitRaw)").font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
            Button {
                Journal(context: context).remove(test)
            } label: {
                Image(systemName: "trash").foregroundStyle(Palette.muted).frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("Delete this result"))
        }
    }

    // MARK: Patterns (Plus)

    private var patternsCard: some View {
        let insights = Insight.make(timeline: plan.timeline, rules: plan.rules, doses: doses,
                                    intakes: intakeLogs.compactMap(\.intake), effects: effectLogs.compactMap(\.record),
                                    tests: tests.map(\.record), started: plan.createdAt, now: Date(), calendar: calendar)
        return Card {
            HStack {
                Text("Patterns in your log").font(.headline).foregroundStyle(Palette.ink)
                if !store.isPlus { PlusBadge() }
            }
            if insights.isEmpty {
                Text("Patterns appear after a couple of weeks of logging.").font(.subheadline).foregroundStyle(Palette.muted)
            } else if store.isPlus {
                ForEach(Array(insights.enumerated()), id: \.offset) { _, insight in
                    Label(InsightText.text(insight), systemImage: InsightText.symbol(insight))
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Counts from your own log. They don't show what caused what.").font(.caption).foregroundStyle(Palette.muted)
            } else {
                Text("\(insights.count) patterns found in your log.").font(.subheadline).foregroundStyle(Palette.muted)
                Button("See them with Plus") { sheet = .paywall }.buttonStyle(QuietButton())
            }
        }
    }
}

/// Wording for patterns: counts side by side, never a cause.
enum InsightText {
    static func text(_ insight: Insight) -> String {
        switch insight {
        case .effectDays(let kind, let ironDays, let ofIron, let otherDays, let ofOther):
            return String(localized: "\(kind.label): on \(ironDays) of \(ofIron) days with iron and \(otherDays) of \(ofOther) days without.")
        case .keptApart(let now, let of, let before, let ofBefore):
            return String(localized: "Doses outside every gap you set: \(now) of \(of) in the last two weeks, \(before) of \(ofBefore) in the two before.")
        case .weekends(let missed, let of, let weekdayMissed, let ofWeekday):
            return String(localized: "Not taken: \(missed) of \(of) weekend doses and \(weekdayMissed) of \(ofWeekday) weekday doses.")
        case .usualDelay(let minutes, let doses):
            let time = GapLabel.text(abs(minutes))
            return minutes > 0
                ? String(localized: "You usually log your iron \(time) after the planned time (\(doses) doses).")
                : String(localized: "You usually log your iron \(time) before the planned time (\(doses) doses).")
        case .ferritin(let from, let to, let unit, let doses, let days):
            return String(localized: "Ferritin you entered: \(from.formatted()) then \(to.formatted()) \(unit.rawValue), \(days) days apart, with \(doses) doses logged in between.")
        }
    }

    static func symbol(_ insight: Insight) -> String {
        switch insight {
        case .effectDays: return "waveform.path.ecg"
        case .keptApart: return "arrow.left.and.right"
        case .weekends: return "calendar"
        case .usualDelay: return "clock"
        case .ferritin: return "drop.fill"
        }
    }
}

struct AddBloodTestView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var marker: BloodMarker
    @State private var unit: BloodUnit
    @State private var text = ""
    @State private var note = ""
    @State private var date = Date()

    init(marker: BloodMarker, unit: BloodUnit?) {
        _marker = State(initialValue: marker)
        _unit = State(initialValue: unit ?? marker.units[0])
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Test", selection: $marker) {
                    ForEach(BloodMarker.allCases) { Text(verbatim: $0.label).tag($0) }
                }
                .onChange(of: marker) { unit = marker.units[0] }
                TextField("Result", text: $text).keyboardType(.decimalPad)
                Picker("Unit", selection: $unit) {
                    ForEach(marker.units) { Text(verbatim: $0.rawValue).tag($0) }
                }
                DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                TextField("Note (optional)", text: $note)
            }
            .navigationTitle("Add a result")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let value = LabNumber.parse(text) else { return }
                        context.insert(BloodTest(marker: marker, value: value, unit: unit,
                                                 note: note.trimmingCharacters(in: .whitespaces), at: date))
                        Journal(context: context).save()
                        dismiss()
                    }
                    .disabled(LabNumber.parse(text) == nil)
                }
            }
        }
    }
}
