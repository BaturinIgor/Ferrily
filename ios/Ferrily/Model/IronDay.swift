import Foundation

/// One logged dose. `takenAt` is nil when the user skipped it.
struct DoseRecord: Codable, Equatable {
    /// Slot for iron taken outside the schedule.
    static let extraSlot = 99

    var day: String
    var slot: Int
    var takenAt: Date?

    var id: String { "\(day)-\(slot)" }

    /// Two phones can log the same dose before iCloud brings them together. Taken wins over skipped,
    /// and the earlier time wins. Extra iron is never merged: each entry is its own.
    static func merged(_ all: [DoseRecord]) -> [DoseRecord] {
        var byID: [String: DoseRecord] = [:]
        var extra: [DoseRecord] = []
        for record in all {
            if record.slot == extraSlot { extra.append(record); continue }
            guard let old = byID[record.id] else { byID[record.id] = record; continue }
            if let new = record.takenAt, new < (old.takenAt ?? .distantFuture) { byID[record.id] = record }
        }
        return (Array(byID.values) + extra).sorted { ($0.day, $0.slot) < ($1.day, $1.slot) }
    }
}

/// Coffee, milk or a medicine the user logged.
struct Intake: Codable, Equatable {
    var item: AvoidItem
    var at: Date
}

/// What Today shows, worked out from the schedule, the user's gaps and the log.
/// It answers two questions: can I take my iron now, and can I have coffee now.
struct IronDay: Equatable {
    struct Block: Equatable {
        let item: AvoidItem
        let until: Date
    }

    enum Answer: Equatable {
        /// Nothing about iron stands in the way.
        case clear
        /// Iron was taken recently: wait until this time.
        case wait(until: Date)
        /// Having it now is too close to the next dose, which would have to move to `to`.
        case delaysDose(from: Date, to: Date)
    }

    /// Today's doses that are neither taken nor skipped.
    let pending: [PlannedDose]
    let hasDosesToday: Bool
    let lastTaken: Date?
    /// Why iron should wait, if it should.
    let block: Block?
    let nextDose: PlannedDose?
    let answers: [AvoidItem: Answer]

    static func make(timeline: ScheduleTimeline, rules: [GapRule], doses: [DoseRecord], intakes: [Intake],
                     now: Date, calendar: Calendar) -> IronDay {
        let logged = Set(doses.map(\.id))
        let today = timeline.doses(on: now, calendar: calendar)
        let pending = today.filter { !logged.contains($0.id) }
        let nextDose = pending.first ?? timeline.upcoming(from: now, days: 15, calendar: calendar)
            .first { $0.at > now && !logged.contains($0.id) }
        let lastTaken = doses.compactMap(\.takenAt).filter { $0 <= now }.max()
        let active = rules.filter(\.isActive)

        let block = active.compactMap { rule -> Block? in
            guard let last = intakes.filter({ $0.item == rule.item && $0.at <= now }).map(\.at).max() else { return nil }
            let until = last.addingTimeInterval(rule.seconds)
            return until > now ? Block(item: rule.item, until: until) : nil
        }.max { $0.until < $1.until }

        var answers: [AvoidItem: Answer] = [:]
        for rule in active {
            if let taken = lastTaken, taken.addingTimeInterval(rule.seconds) > now {
                answers[rule.item] = .wait(until: taken.addingTimeInterval(rule.seconds))
            } else if let next = nextDose, now.addingTimeInterval(rule.seconds) > next.at {
                answers[rule.item] = .delaysDose(from: next.at, to: now.addingTimeInterval(rule.seconds))
            } else {
                answers[rule.item] = .clear
            }
        }
        return IronDay(pending: pending, hasDosesToday: !today.isEmpty, lastTaken: lastTaken,
                       block: block, nextDose: nextDose, answers: answers)
    }
}

extension GapRule {
    var seconds: TimeInterval { TimeInterval(minutes * 60) }
}

/// Part of the day dial, as fractions of 24 hours.
struct DialArc: Equatable {
    let from: Double
    let to: Double

    /// The time around a dose, cut in two when it crosses midnight.
    static func around(minute: Int, gap: Int) -> [DialArc] {
        let day = 1440
        guard gap > 0 else { return [] }
        guard gap * 2 < day else { return [DialArc(from: 0, to: 1)] }
        let start = minute - gap, end = minute + gap
        func f(_ m: Int) -> Double { Double(m) / Double(day) }
        if start < 0 { return [DialArc(from: 0, to: f(end)), DialArc(from: f(start + day), to: 1)] }
        if end > day { return [DialArc(from: 0, to: f(end - day)), DialArc(from: f(start), to: 1)] }
        return [DialArc(from: f(start), to: f(end))]
    }
}
