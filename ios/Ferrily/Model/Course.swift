import Foundation

/// What the user rates in the weekly check-in. Their own words for how they feel, to show a doctor.
enum Feeling: String, Codable, CaseIterable, Identifiable {
    case energy, breath, focus, sleep, legs
    var id: String { rawValue }
}

/// One weekly check-in: each feeling from 1 (bad week) to 5 (good week). A feeling left out was not answered.
struct CheckInRecord: Codable, Equatable {
    var scores: [String: Int]
    var at: Date

    func score(_ feeling: Feeling) -> Int? { scores[feeling.rawValue] }
}

/// Numbers for the course view. Nothing here ever resets: a day off never takes anything away.
struct CourseStats: Equatable {
    /// Day 1 is the day the plan was made.
    let day: Int
    let dosesTaken: Int
    /// Doses taken since the latest ferritin result, when there is one.
    let sinceLastTest: Int?
    let daysToNextTest: Int?
    /// A check-in is offered once seven days have passed since the last one (or since the start).
    let checkInDue: Bool

    static let checkInEvery = 7

    static func make(started: Date, doses: [DoseRecord], tests: [TestRecord], checkIns: [CheckInRecord],
                     nextTest: Date?, now: Date, calendar: Calendar) -> CourseStats {
        func days(_ from: Date, _ to: Date) -> Int {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)).day ?? 0
        }
        let taken = doses.compactMap(\.takenAt)
        let lastTest = tests.filter { $0.marker == .ferritin && $0.at <= now }.map(\.at).max()
        let toNext = nextTest.map { days(now, $0) }.flatMap { $0 >= 0 ? $0 : nil }
        let lastCheckIn = checkIns.map(\.at).max() ?? started
        return CourseStats(day: max(1, days(started, now) + 1), dosesTaken: taken.count,
                           sinceLastTest: lastTest.map { test in taken.filter { $0 > test }.count },
                           daysToNextTest: toNext, checkInDue: days(lastCheckIn, now) >= checkInEvery)
    }

    /// Milestones are plain facts about the log.
    enum Milestone: Equatable { case firstDose, doses(Int) }

    static let milestoneCounts = [7, 30, 60, 90, 120, 180]

    /// The milestone reached by the dose that was just logged, if any.
    static func milestone(afterDose count: Int) -> Milestone? {
        if count == 1 { return .firstDose }
        return milestoneCounts.contains(count) ? .doses(count) : nil
    }
}

/// Averages of the weekly check-ins, oldest first, for the trend lines.
enum FeelingTrend {
    struct Point: Equatable {
        let at: Date
        let score: Int
    }

    static func points(_ feeling: Feeling, in checkIns: [CheckInRecord]) -> [Point] {
        checkIns.sorted { $0.at < $1.at }.compactMap { record in
            record.score(feeling).map { Point(at: record.at, score: $0) }
        }
    }
}
