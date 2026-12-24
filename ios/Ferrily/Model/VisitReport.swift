import Foundation

enum SideEffect: String, Codable, CaseIterable, Identifiable {
    case constipation, nausea, stomachPain, diarrhea, darkStool, metallicTaste
    var id: String { rawValue }
}

struct EffectRecord: Codable, Equatable {
    var kind: SideEffect
    /// 1 mild, 2 moderate, 3 severe.
    var severity: Int
    var at: Date
}

/// Numbers for the visit summary. It counts what was logged and draws no conclusions.
struct VisitReport: Equatable {
    struct EffectLine: Equatable {
        let kind: SideEffect
        let days: Int
        let worst: Int
    }

    let from: Date
    let to: Date
    let planned: Int
    let taken: Int
    let skipped: Int
    let unlogged: Int
    let extra: Int
    /// Doses taken with nothing logged too close to them.
    let keptApart: Int
    let effects: [EffectLine]

    /// Counts the last `days` days, but nothing before the user started with the app.
    static func make(days: Int, started: Date, timeline: ScheduleTimeline, rules: [GapRule], doses: [DoseRecord],
                     intakes: [Intake], effects: [EffectRecord], now: Date, calendar: Calendar) -> VisitReport {
        let today = calendar.startOfDay(for: now)
        let earliest = calendar.date(byAdding: .day, value: -(days - 1), to: today) ?? today
        let from = max(earliest, calendar.startOfDay(for: started))
        let fromKey = DayKey.of(from, calendar: calendar), toKey = DayKey.of(now, calendar: calendar)
        let inRange = doses.filter { $0.day >= fromKey && $0.day <= toKey }
        let regular = inRange.filter { $0.slot != DoseRecord.extraSlot }
        let logged = Set(regular.map(\.id))

        let count = (calendar.dateComponents([.day], from: from, to: today).day ?? 0) + 1
        let missing = timeline.upcoming(from: from, days: count, calendar: calendar)
            .filter { $0.at <= now && $0.at >= started && !logged.contains($0.id) }.count
        let taken = regular.filter { $0.takenAt != nil }.count

        let active = rules.filter(\.isActive)
        let takenTimes = inRange.compactMap(\.takenAt)
        let keptApart = takenTimes.filter { isApart($0, intakes: intakes, rules: active) }.count

        let recent = effects.filter { $0.at >= from && $0.at <= now }
        let lines = SideEffect.allCases.compactMap { kind -> EffectLine? in
            let own = recent.filter { $0.kind == kind }
            guard let worst = own.map(\.severity).max() else { return nil }
            return EffectLine(kind: kind, days: Set(own.map { DayKey.of($0.at, calendar: calendar) }).count, worst: worst)
        }
        return VisitReport(from: from, to: now, planned: regular.count + missing, taken: taken,
                           skipped: regular.count - taken, unlogged: missing,
                           extra: inRange.count - regular.count, keptApart: keptApart, effects: lines)
    }

    static func isApart(_ taken: Date, intakes: [Intake], rules: [GapRule]) -> Bool {
        !rules.contains { rule in
            rule.isActive && intakes.contains { $0.item == rule.item && abs($0.at.timeIntervalSince(taken)) < rule.seconds }
        }
    }
}
