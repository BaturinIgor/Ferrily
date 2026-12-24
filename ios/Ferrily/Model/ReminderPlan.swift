import Foundation

/// Which reminders to schedule. Pure, so it can be tested; the wording lives in the UI layer.
struct ReminderPlan: Equatable {
    enum Kind: String { case dose, windowOver, lastCall, refill, bloodTest, checkIn }

    struct Item: Equatable {
        let id: String
        let kind: Kind
        let at: Date
        /// The planned dose this is about, so "I took it" on the notification logs the right one.
        var dose: PlannedDose? = nil
    }

    struct Options: Equatable {
        var dose = true
        var windowOver = true
        /// Plus: a nudge before coffee would get too close to the next dose.
        var lastCall = false
        var refill = true
        var tabletsLeft: Int? = nil
        var tabletsPerDose = 1
        var nextBloodTest: Date? = nil
        /// One quiet notification a week: the check-in and the week's numbers together.
        var checkIn = true
        var lastCheckIn: Date? = nil
    }

    /// iOS keeps the 64 soonest requests and drops the rest, so the list is cut here, soonest first.
    static let limit = 60
    static let daysAhead = 14
    static let lastCallLead: TimeInterval = 15 * 60
    /// Remind about a refill when this many doses are left.
    static let refillAtDoses = 7

    let items: [Item]

    static func make(timeline: ScheduleTimeline, rules: [GapRule], doses: [DoseRecord], options: Options,
                     now: Date, calendar: Calendar) -> ReminderPlan {
        var items: [Item] = []
        let logged = Set(doses.map(\.id))
        let ahead = timeline.upcoming(from: now, days: daysAhead, calendar: calendar).filter { !logged.contains($0.id) }
        // Food and drink only: medicine gaps are shown on Today, because each has its own instructions.
        let gap = rules.filter { $0.isActive && !$0.item.isMedicine }.map(\.seconds).max()

        if options.dose {
            items += ahead.filter { $0.at > now }.map { Item(id: "dose-\($0.id)", kind: .dose, at: $0.at, dose: $0) }
        }
        if options.lastCall, let gap {
            items += ahead.map { Item(id: "last-call-\($0.id)", kind: .lastCall, at: $0.at.addingTimeInterval(-gap - lastCallLead)) }
                .filter { $0.at > now }
        }
        if options.windowOver, let gap, let taken = doses.compactMap(\.takenAt).filter({ $0 <= now }).max() {
            let end = taken.addingTimeInterval(gap)
            if end > now { items.append(Item(id: "window-over", kind: .windowOver, at: end)) }
        }
        if options.refill, let left = options.tabletsLeft, left <= refillAtDoses * max(1, options.tabletsPerDose),
           let at = morning(after: now, calendar: calendar) {
            items.append(Item(id: "refill", kind: .refill, at: at))
        }
        if let test = options.nextBloodTest, let dayBefore = calendar.date(byAdding: .day, value: -1, to: test),
           let at = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: dayBefore), at > now {
            items.append(Item(id: "blood-test", kind: .bloodTest, at: at))
        }
        if options.checkIn, let last = options.lastCheckIn,
           let due = calendar.date(byAdding: .day, value: CourseStats.checkInEvery, to: calendar.startOfDay(for: last)),
           var at = calendar.date(bySettingHour: 18, minute: 30, second: 0, of: due) {
            // Once a week from the day it falls due, however long the user leaves it.
            while at <= now, let next = calendar.date(byAdding: .day, value: CourseStats.checkInEvery, to: at) { at = next }
            if at > now { items.append(Item(id: "check-in", kind: .checkIn, at: at)) }
        }
        return ReminderPlan(items: Array(items.sorted { $0.at < $1.at }.prefix(limit)))
    }

    private static func morning(after now: Date, calendar: Calendar) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: 10, minute: 0), matchingPolicy: .nextTime)
    }
}
