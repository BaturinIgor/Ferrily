import SwiftData
import SwiftUI

struct ReportView: View {
    @Bindable var plan: Plan

    @Query private var doses: [DoseLog]
    @Query private var intakes: [IntakeLog]
    @Query private var effects: [EffectLog]
    @Query(sort: \BloodTest.at, order: .reverse) private var tests: [BloodTest]

    var body: some View {
        let lines = reportLines(now: Date())
        NavigationStack {
            Form {
                Section("Last 30 days") {
                    ForEach(lines, id: \.self) { Text(verbatim: $0) }
                }
                Section("Questions for my doctor") {
                    TextField("Write them down here", text: $plan.questions, axis: .vertical).lineLimit(3...10)
                }
                Section {
                    ShareLink(item: shareText(lines)) { Label("Share the summary", systemImage: "square.and.arrow.up") }
                } footer: {
                    Text("The summary only counts what you logged. It stays on this iPhone until you share it.")
                }
            }
            .navigationTitle("For my doctor")
        }
    }

    private func reportLines(now: Date) -> [String] {
        let r = VisitReport.make(days: 30, started: plan.createdAt, schedule: plan.schedule, rules: plan.rules,
                                 doses: doses.map(\.record), intakes: intakes.compactMap(\.intake),
                                 effects: effects.compactMap(\.record), now: now, calendar: .current)
        var lines = [
            String(localized: "Doses taken: \(r.taken) of \(r.planned)"),
            String(localized: "Skipped: \(r.skipped), not logged: \(r.unlogged)"),
            String(localized: "Taken with nothing logged too close: \(r.keptApart) of \(r.taken + r.extra)"),
        ]
        lines += r.effects.map {
            String(localized: "\($0.kind.label), days: \($0.days), worst: \(SeverityLabel.text($0.worst))")
        }
        for marker in BloodMarker.allCases {
            lines += tests.filter { $0.marker == marker }.prefix(3).map {
                "\(marker.label), \($0.at.formatted(date: .abbreviated, time: .omitted)): \($0.value.formatted()) \($0.unitRaw)"
            }
        }
        return lines
    }

    private func shareText(_ lines: [String]) -> String {
        let medicine = [plan.medicine, plan.dose].filter { !$0.isEmpty }.joined(separator: ", ")
        let questions = plan.questions.trimmingCharacters(in: .whitespacesAndNewlines)
        return ([String(localized: "Iron summary, last 30 days"), medicine] + lines + [questions])
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
