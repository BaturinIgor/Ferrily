import Foundation

enum DayStatus: String, Equatable {
    case taken, partly, skipped, missed, rest, open, outside
}

/// How each day went, for the calendar.
struct History {
    let timeline: ScheduleTimeline
    let doses: [DoseRecord]
    let started: Date
    let now: Date
    let calendar: Calendar

    func status(of date: Date) -> DayStatus {
        let key = DayKey.of(date, calendar: calendar)
        let own = doses.filter { $0.day == key }
        let taken = own.contains { $0.takenAt != nil }
        let today = DayKey.of(now, calendar: calendar)
        guard key <= today else { return .outside }
        // Something logged for a day before the start still shows.
        if key < DayKey.of(started, calendar: calendar) { return taken ? .taken : .outside }

        let logged = Set(own.map(\.id))
        let planned = timeline.doses(on: date, calendar: calendar).filter { $0.at >= started || logged.contains($0.id) }
        if planned.isEmpty { return taken ? .taken : .rest }
        let missing = planned.filter { !logged.contains($0.id) }
        if missing.isEmpty { return own.allSatisfy { $0.takenAt != nil } ? .taken : (taken ? .partly : .skipped) }
        if key == today { return .open }
        return taken ? .partly : (own.isEmpty ? .missed : .skipped)
    }

    /// The month of `date` as weeks of 7, padded with nil, starting on the calendar's first weekday.
    static func weeks(of date: Date, calendar: Calendar) -> [[Date?]] {
        guard let month = calendar.dateInterval(of: .month, for: date),
              let count = calendar.range(of: .day, in: .month, for: date)?.count else { return [] }
        let lead = (calendar.component(.weekday, from: month.start) - calendar.firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: lead)
        cells += (0..<count).map { calendar.date(byAdding: .day, value: $0, to: month.start) }
        while cells.count % 7 != 0 { cells.append(nil) }
        return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
    }
}
