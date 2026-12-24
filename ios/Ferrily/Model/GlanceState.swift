import Foundation

/// The small copy of the plan that widgets and the Control Center read. It holds no medicine name.
struct GlanceData: Codable, Equatable {
    var timeline: ScheduleTimeline
    var rules: [GapRule]
    /// The last two days are enough for every gap.
    var doses: [DoseRecord]
    var intakes: [Intake]
    var theme: DialTheme
}

/// One answer for a widget, the Lock Screen and Siri.
enum GlanceState: Equatable {
    /// Coffee and iron have to stay apart until this time.
    case window(taken: Date, until: Date)
    /// A dose is due, but something was had too recently.
    case blocked(until: Date)
    case takeNow
    case next(Date)
    case nothingPlanned

    static func make(_ data: GlanceData, now: Date, calendar: Calendar) -> GlanceState {
        let day = IronDay.make(timeline: data.timeline, rules: data.rules, doses: data.doses, intakes: data.intakes,
                               now: now, calendar: calendar)
        let due = day.pending.first.map { $0.at <= now } ?? false
        if due { return day.block.map { .blocked(until: $0.until) } ?? .takeNow }
        let gap = data.rules.filter { $0.isActive && !$0.item.isMedicine }.map(\.seconds).max() ?? 0
        if let taken = day.lastTaken, taken.addingTimeInterval(gap) > now {
            return .window(taken: taken, until: taken.addingTimeInterval(gap))
        }
        return day.nextDose.map { .next($0.at) } ?? .nothingPlanned
    }

    /// When the picture changes by itself.
    static func nextChange(_ data: GlanceData, now: Date, calendar: Calendar) -> Date {
        var times: [Date] = []
        if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) { times.append(midnight) }
        switch make(data, now: now, calendar: calendar) {
        case .window(_, let until), .blocked(let until): times.append(until)
        default: break
        }
        times += data.timeline.upcoming(from: now, days: 1, calendar: calendar).map(\.at)
        return times.filter { $0 > now }.min() ?? now.addingTimeInterval(3600)
    }
}
