import Foundation

/// A calendar day as "yyyy-MM-dd", so a day stays the same day when the phone changes time zone.
enum DayKey {
    static func of(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

/// The schedule the user copied from their prescription. Ferrily never picks or changes it.
struct Schedule: Codable, Equatable {
    enum Pattern: String, Codable, CaseIterable, Identifiable {
        case everyDay, everyOtherDay, weekdays
        var id: String { rawValue }
    }

    var pattern: Pattern = .everyDay
    /// Minutes after midnight, one per dose.
    var times: [Int] = [600]
    /// A day with iron, for the every-other-day pattern.
    var anchorDay: String = ""
    /// Calendar weekday numbers, 1 is Sunday.
    var weekdays: Set<Int> = []

    static let maxTimes = 3

    func isDoseDay(_ date: Date, calendar: Calendar) -> Bool {
        switch pattern {
        case .everyDay:
            return true
        case .weekdays:
            return weekdays.contains(calendar.component(.weekday, from: date))
        case .everyOtherDay:
            guard let anchor = DayKey.date(anchorDay, calendar: calendar) else { return true }
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: anchor),
                                               to: calendar.startOfDay(for: date)).day ?? 0
            return days % 2 == 0
        }
    }

    /// Dose times on the day of `date`, earliest first. Empty on a day without iron.
    func doses(on date: Date, calendar: Calendar) -> [PlannedDose] {
        guard isDoseDay(date, calendar: calendar) else { return [] }
        let key = DayKey.of(date, calendar: calendar)
        return times.sorted().enumerated().compactMap { index, minutes in
            calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: date)
                .map { PlannedDose(day: key, slot: index, at: $0) }
        }
    }

    /// Doses on the days from `date` on, for `days` days.
    func upcoming(from date: Date, days: Int, calendar: Calendar) -> [PlannedDose] {
        let start = calendar.startOfDay(for: date)
        return (0..<days).flatMap { offset -> [PlannedDose] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return [] }
            return doses(on: day, calendar: calendar)
        }
    }
}

struct PlannedDose: Equatable, Identifiable {
    let day: String
    let slot: Int
    let at: Date

    var id: String { "\(day)-\(slot)" }
}
