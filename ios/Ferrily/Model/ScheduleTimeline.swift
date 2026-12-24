import Foundation

/// Every schedule the user has had, with the day each one started. A new schedule never rewrites the past:
/// last month's rest days stay rest days.
struct ScheduleTimeline: Codable, Equatable {
    struct Change: Codable, Equatable {
        /// First day (`DayKey`) this schedule applies to.
        var from: String
        var schedule: Schedule
    }

    private(set) var changes: [Change]

    init(_ schedule: Schedule = Schedule(), from day: String = "0001-01-01") {
        changes = [Change(from: day, schedule: schedule)]
    }

    var current: Schedule { changes.last?.schedule ?? Schedule() }

    /// The schedule on a day. Days before the first one use the first one.
    func schedule(on day: String) -> Schedule {
        (changes.last { $0.from <= day } ?? changes.first)?.schedule ?? Schedule()
    }

    /// Applies from `day` on. Several edits on one day leave one entry.
    mutating func set(_ schedule: Schedule, from day: String) {
        guard schedule != current else { return }
        changes.removeAll { $0.from >= day }
        changes.append(Change(from: day, schedule: schedule))
    }

    func doses(on date: Date, calendar: Calendar) -> [PlannedDose] {
        schedule(on: DayKey.of(date, calendar: calendar)).doses(on: date, calendar: calendar)
    }

    func upcoming(from date: Date, days: Int, calendar: Calendar) -> [PlannedDose] {
        let start = calendar.startOfDay(for: date)
        return (0..<max(0, days)).flatMap { offset -> [PlannedDose] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return [] }
            return doses(on: day, calendar: calendar)
        }
    }
}
