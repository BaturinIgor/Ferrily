import Foundation

/// Which reminders to schedule. Pure, so it can be tested; the wording lives in the UI layer.
struct ReminderPlan: Equatable {
    enum Kind: String { case dose, windowOver }

    struct Item: Equatable {
        let id: String
        let kind: Kind
        let at: Date
    }

    /// iOS keeps at most 64 pending requests: 14 days with 3 doses plus one end of window stays below.
    static let daysAhead = 14

    let items: [Item]

    static func make(schedule: Schedule, rules: [GapRule], doses: [DoseRecord], remindDose: Bool,
                     remindWindow: Bool, now: Date, calendar: Calendar) -> ReminderPlan {
        var items: [Item] = []
        if remindDose {
            let logged = Set(doses.map { "\($0.day)-\($0.slot)" })
            items += schedule.upcoming(from: now, days: daysAhead, calendar: calendar)
                .filter { $0.at > now && !logged.contains($0.id) }
                .map { Item(id: "dose-\($0.id)", kind: .dose, at: $0.at) }
        }
        // The window is over once every food and drink gap has passed. Medicine gaps are shown on Today only.
        let longest = rules.filter { $0.isActive && !$0.item.isMedicine }.map(\.seconds).max()
        if remindWindow, let longest, let taken = doses.compactMap(\.takenAt).filter({ $0 <= now }).max() {
            let end = taken.addingTimeInterval(longest)
            if end > now { items.append(Item(id: "window-over", kind: .windowOver, at: end)) }
        }
        return ReminderPlan(items: items.sorted { $0.at < $1.at })
    }
}
