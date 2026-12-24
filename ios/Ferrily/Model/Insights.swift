import Foundation

/// Patterns in the user's own log. Counts only: no causes, no advice.
enum Insight: Equatable {
    /// Days with a side effect, on days with iron and on days without.
    case effectDays(kind: SideEffect, ironDays: Int, ofIron: Int, otherDays: Int, ofOther: Int)
    /// Doses kept apart in the last two weeks and the two weeks before.
    case keptApart(now: Int, of: Int, before: Int, ofBefore: Int)
    /// Doses missed at weekends and on weekdays.
    case weekends(missed: Int, of: Int, weekdayMissed: Int, ofWeekday: Int)
    /// The usual difference between plan and log, in minutes. Positive is later.
    case usualDelay(minutes: Int, doses: Int)
    /// First and latest ferritin in one unit, with doses taken in between.
    case ferritin(from: Double, to: Double, unit: BloodUnit, doses: Int, days: Int)

    static let minimumDays = 5

    static func make(timeline: ScheduleTimeline, rules: [GapRule], doses: [DoseRecord], intakes: [Intake],
                     effects: [EffectRecord], tests: [TestRecord], started: Date, now: Date, calendar: Calendar) -> [Insight] {
        var out: [Insight] = []
        if let i = ferritin(tests, doses, calendar) { out.append(i) }

        let today = calendar.startOfDay(for: now)
        let first = max(calendar.startOfDay(for: started), calendar.date(byAdding: .day, value: -89, to: today) ?? today)
        let count = (calendar.dateComponents([.day], from: first, to: today).day ?? 0) + 1
        let days = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
        let ironDays = Set(doses.filter { $0.takenAt != nil }.map(\.day))

        // Side effects, most frequent first.
        let keys = days.map { DayKey.of($0, calendar: calendar) }
        let iron = keys.filter(ironDays.contains), other = keys.filter { !ironDays.contains($0) }
        if iron.count >= minimumDays && other.count >= minimumDays {
            let lines = SideEffect.allCases.compactMap { kind -> (Int, Insight)? in
                let own = Set(effects.filter { $0.kind == kind }.map { DayKey.of($0.at, calendar: calendar) })
                let a = iron.filter(own.contains).count, b = other.filter(own.contains).count
                guard a + b >= 3 else { return nil }
                return (a + b, .effectDays(kind: kind, ironDays: a, ofIron: iron.count, otherDays: b, ofOther: other.count))
            }
            out += lines.sorted { $0.0 > $1.0 }.prefix(2).map(\.1)
        }

        // Kept apart, two weeks against the two before.
        if let split = calendar.date(byAdding: .day, value: -14, to: now), let start = calendar.date(byAdding: .day, value: -28, to: now) {
            let taken = doses.compactMap(\.takenAt).filter { $0 > start && $0 <= now }
            let recent = taken.filter { $0 > split }, before = taken.filter { $0 <= split }
            if recent.count >= minimumDays && before.count >= minimumDays {
                let apart = { (times: [Date]) in times.filter { VisitReport.isApart($0, intakes: intakes, rules: rules) }.count }
                out.append(.keptApart(now: apart(recent), of: recent.count, before: apart(before), ofBefore: before.count))
            }
        }

        // Past planned doses: missed ones by kind of day, and how late the taken ones were.
        let byID = Dictionary(doses.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let past = days.dropLast().flatMap { timeline.doses(on: $0, calendar: calendar) }.filter { $0.at >= started }
        let weekend = past.filter { calendar.isDateInWeekend($0.at) }, weekday = past.filter { !calendar.isDateInWeekend($0.at) }
        let missed = { (list: [PlannedDose]) in list.filter { byID[$0.id]?.takenAt == nil }.count }
        if weekend.count >= 4 && weekday.count >= minimumDays && missed(past) >= 3 {
            out.append(.weekends(missed: missed(weekend), of: weekend.count, weekdayMissed: missed(weekday), ofWeekday: weekday.count))
        }
        let delays = past.compactMap { dose in byID[dose.id]?.takenAt.map { Int($0.timeIntervalSince(dose.at) / 60) } }.sorted()
        if delays.count >= 7 {
            let median = delays[delays.count / 2]
            if abs(median) >= 30 { out.append(.usualDelay(minutes: median, doses: delays.count)) }
        }
        return out
    }

    private static func ferritin(_ tests: [TestRecord], _ doses: [DoseRecord], _ calendar: Calendar) -> Insight? {
        let own = tests.filter { $0.marker == .ferritin }.sorted { $0.at < $1.at }
        guard let first = own.first, let last = own.last,
              let days = calendar.dateComponents([.day], from: first.at, to: last.at).day, days >= 14 else { return nil }
        let taken = doses.compactMap(\.takenAt).filter { $0 >= first.at && $0 <= last.at }.count
        return .ferritin(from: first.unit.convert(first.value, to: last.unit), to: last.value, unit: last.unit, doses: taken, days: days)
    }
}
