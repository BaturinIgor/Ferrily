import SwiftData
import SwiftUI

/// Everything for the next visit: the date, the questions, the summary and the report.
struct DoctorView: View {
    @Bindable var plan: Plan

    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<DoseLog> { $0.deletedAt == nil }) private var doseLogs: [DoseLog]
    @Query(filter: #Predicate<IntakeLog> { $0.deletedAt == nil }) private var intakeLogs: [IntakeLog]
    @Query(filter: #Predicate<EffectLog> { $0.deletedAt == nil }) private var effectLogs: [EffectLog]
    @Query(filter: #Predicate<BloodTest> { $0.deletedAt == nil }, sort: \BloodTest.at, order: .reverse)
    private var tests: [BloodTest]
    @Query(filter: #Predicate<CheckIn> { $0.deletedAt == nil }, sort: \CheckIn.at) private var checkIns: [CheckIn]

    @State private var store = PlusStore.shared
    @State private var paywall = false
    @State private var pdf: URL?
    @State private var sinceVisit = false
    @State private var visit = Calendar.current.date(byAdding: .day, value: -60, to: Date()) ?? Date()

    private var hasTest: Binding<Bool> {
        Binding(get: { plan.nextBloodTest != nil },
                set: { plan.nextBloodTest = $0 ? Calendar.current.date(byAdding: .day, value: 56, to: Date()) : nil; save() })
    }

    private var testDate: Binding<Date> {
        Binding(get: { plan.nextBloodTest ?? Date() }, set: { plan.nextBloodTest = $0; save() })
    }

    var body: some View {
        let report = makeReport(days: 30, since: nil)
        NavigationStack {
            ScrollView {
                VStack(spacing: Metrics.gap) {
                    Card {
                        Toggle(isOn: hasTest) { Text("Next blood test or visit").font(.headline).foregroundStyle(Palette.ink) }
                            .tint(Palette.fill)
                        if plan.nextBloodTest != nil {
                            DatePicker("Date", selection: testDate, in: Date()..., displayedComponents: .date)
                            Text("Ferrily reminds you the evening before and counts down on Today.")
                                .font(.footnote).foregroundStyle(Palette.muted)
                        }
                    }
                    Card {
                        Text("Questions for my doctor").font(.headline).foregroundStyle(Palette.ink)
                        TextField("Write them down as they come up", text: $plan.questions, axis: .vertical)
                            .lineLimit(3...10)
                            .onChange(of: plan.questions) { save() }
                    }
                    Card {
                        Text("Last 30 days").font(.headline).foregroundStyle(Palette.ink)
                        ForEach(ReportText.lines(report), id: \.self) { line in
                            Text(verbatim: line).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                        }
                        ShareLink(item: ReportText.share(report, plan: plan)) {
                            Label("Share as text", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(QuietButton())
                    }
                    pdfCard
                    Text("The summary only counts what you logged. Nothing leaves this iPhone until you share it.")
                        .font(.footnote).foregroundStyle(Palette.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .screen()
            }
            .background(Palette.bg)
            .navigationTitle("For my doctor")
            .sheet(isPresented: $paywall) { PaywallView(source: .report) }
        }
    }

    private var pdfCard: some View {
        Card {
            HStack {
                Text("Report as a PDF").font(.headline).foregroundStyle(Palette.ink)
                if !store.isPlus { PlusBadge() }
            }
            Text("Doses, blood tests, side effects and weekly check-ins with charts, ready to print or send.")
                .font(.subheadline).foregroundStyle(Palette.muted)
            if store.isPlus {
                Toggle("Since my last visit", isOn: $sinceVisit).tint(Palette.fill)
                if sinceVisit {
                    DatePicker("Last visit", selection: $visit, in: ...Date(), displayedComponents: .date)
                }
                if let pdf {
                    ShareLink(item: pdf) { Label("Share the PDF", systemImage: "square.and.arrow.up") }
                        .buttonStyle(FilledButton())
                }
                Button(pdf == nil ? "Make the PDF" : "Make it again") { makePDF() }.buttonStyle(QuietButton())
            } else {
                Button("Get the PDF with Plus") { paywall = true }.buttonStyle(QuietButton())
            }
        }
    }

    private func makeReport(days: Int, since: Date?) -> ReportData {
        let now = Date()
        let calendar = Calendar.current
        let span = since.map { max(1, (calendar.dateComponents([.day], from: calendar.startOfDay(for: $0), to: now).day ?? 0) + 1) } ?? days
        let doses = DoseRecord.merged(doseLogs.map(\.record))
        let summary = VisitReport.make(days: span, started: plan.createdAt, timeline: plan.timeline, rules: plan.rules, doses: doses,
                                     intakes: intakeLogs.compactMap(\.intake), effects: effectLogs.compactMap(\.record),
                                     now: now, calendar: calendar)
        let history = History(timeline: plan.timeline, doses: doses, started: plan.createdAt, now: now, calendar: calendar)
        let dayCount = (calendar.dateComponents([.day], from: summary.from, to: calendar.startOfDay(for: now)).day ?? 0) + 1
        let dates = (0..<dayCount).compactMap { calendar.date(byAdding: .day, value: $0, to: summary.from) }
        return ReportData(visit: summary, days: dates.map { history.status(of: $0) },
                          tests: tests.map(\.record).filter { $0.at >= summary.from },
                          allTests: tests.map(\.record),
                          checkIns: checkIns.map(\.record).filter { $0.at >= summary.from },
                          notes: effectLogs.filter { !$0.note.isEmpty && $0.at >= summary.from }.map { "\($0.record?.kind.label ?? ""): \($0.note)" })
    }

    private func makePDF() {
        let report = makeReport(days: 90, since: sinceVisit ? visit : nil)
        pdf = try? ReportPDF.file(report, plan: plan)
    }

    private func save() { Journal(context: context).save() }
}

/// What a report is made from.
struct ReportData {
    let visit: VisitReport
    /// One status per day of the period, oldest first.
    let days: [DayStatus]
    let tests: [TestRecord]
    let allTests: [TestRecord]
    let checkIns: [CheckInRecord]
    let notes: [String]
}

@MainActor
enum ReportText {
    static func lines(_ report: ReportData) -> [String] {
        let r = report.visit
        var lines = [
            String(localized: "Doses taken: \(r.taken) of \(r.planned) planned"),
            String(localized: "Skipped: \(r.skipped), not logged: \(r.unlogged)"),
            String(localized: "Taken outside every gap set: \(r.keptApart) of \(r.taken + r.extra)"),
        ]
        lines += r.effects.map {
            String(localized: "\($0.kind.label): \($0.days) days, at worst \(SeverityLabel.text($0.worst).lowercased())")
        }
        for marker in BloodMarker.allCases {
            lines += report.allTests.filter { $0.marker == marker }.sorted { $0.at > $1.at }.prefix(3).map {
                "\(marker.label), \($0.at.formatted(date: .abbreviated, time: .omitted)): \($0.value.formatted()) \($0.unit.rawValue)"
            }
        }
        for feeling in Feeling.allCases {
            let scores = FeelingTrend.points(feeling, in: report.checkIns).map { String($0.score) }
            if !scores.isEmpty {
                lines.append(String(localized: "\(feeling.label), weekly, 1 to 5: \(scores.joined(separator: " "))"))
            }
        }
        return lines
    }

    static func share(_ report: ReportData, plan: Plan) -> String {
        let medicine = [plan.medicine, plan.dose].filter { !$0.isEmpty }.joined(separator: ", ")
        let from = report.visit.from.formatted(date: .abbreviated, time: .omitted)
        let to = report.visit.to.formatted(date: .abbreviated, time: .omitted)
        let questions = plan.questions.trimmingCharacters(in: .whitespacesAndNewlines)
        let head = [String(localized: "Iron summary, \(from) to \(to)"), medicine, plan.notes]
        let tail = questions.isEmpty ? [] : [String(localized: "Questions:"), questions]
        return (head + lines(report) + report.notes + tail).filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
