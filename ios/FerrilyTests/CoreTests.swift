import XCTest
#if canImport(FerrilyCore)
@testable import FerrilyCore
#else
@testable import Ferrily
#endif

final class CoreTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 1) -> Date {
        cal.date(from: DateComponents(year: 2027, month: month, day: day, hour: hour, minute: minute))!
    }

    private let coffee = [GapRule(item: .coffeeTea, minutes: 120, on: true)]

    private func day(_ schedule: Schedule = Schedule(), rules: [GapRule]? = nil, doses: [DoseRecord] = [],
                     intakes: [Intake] = [], now: Date) -> IronDay {
        IronDay.make(schedule: schedule, rules: rules ?? coffee, doses: doses, intakes: intakes, now: now, calendar: cal)
    }

    // MARK: Gaps

    func testMedicinesStartOffAndAntibioticsHaveNoStartingGap() {
        for rule in GapRule.starting { XCTAssertEqual(rule.on, !rule.item.isMedicine) }
        XCTAssertNil(AvoidItem.antibiotic.startingGap)
        XCTAssertFalse(GapRule(item: .antibiotic, minutes: 0, on: true).isActive)
    }

    func testCompletedKeepsTheUsersGap() {
        let rules = GapRule.completed([GapRule(item: .coffeeTea, minutes: 60, on: true)])
        XCTAssertEqual(rules.count, AvoidItem.allCases.count)
        XCTAssertEqual(rules.first { $0.item == .coffeeTea }?.minutes, 60)
        XCTAssertEqual(rules.first { $0.item == .dairy }?.on, false)
    }

    func testCoffeeBlocksIronUntilTheGapHasPassed() {
        let intakes = [Intake(item: .coffeeTea, at: at(5, 9))]
        XCTAssertEqual(day(intakes: intakes, now: at(5, 10)).block, .init(item: .coffeeTea, until: at(5, 11)))
        XCTAssertNil(day(intakes: intakes, now: at(5, 11)).block)
    }

    func testTheLongestBlockWins() {
        let rules = coffee + [GapRule(item: .thyroid, minutes: 240, on: true)]
        let intakes = [Intake(item: .coffeeTea, at: at(5, 9)), Intake(item: .thyroid, at: at(5, 8))]
        XCTAssertEqual(day(rules: rules, intakes: intakes, now: at(5, 10)).block, .init(item: .thyroid, until: at(5, 12)))
    }

    func testCoffeeWaitsAfterIron() {
        let doses = [DoseRecord(day: "2027-01-05", slot: 0, takenAt: at(5, 10))]
        XCTAssertEqual(day(doses: doses, now: at(5, 11)).answers[.coffeeTea], .wait(until: at(5, 12)))
        XCTAssertEqual(day(doses: doses, now: at(5, 12)).answers[.coffeeTea], .clear)
    }

    func testCoffeeWaitsAcrossMidnight() {
        let doses = [DoseRecord(day: "2027-01-05", slot: 0, takenAt: at(5, 23))]
        XCTAssertEqual(day(doses: doses, now: at(6, 0, 30)).answers[.coffeeTea], .wait(until: at(6, 1)))
    }

    func testCoffeeShortlyBeforeADoseWarnsThatItMoves() {
        XCTAssertEqual(day(now: at(5, 9)).answers[.coffeeTea], .delaysDose(from: at(5, 10), to: at(5, 11)))
        XCTAssertEqual(day(now: at(5, 7)).answers[.coffeeTea], .clear)
    }

    func testRulesThatAreOffGiveNoAnswer() {
        let off = [GapRule(item: .coffeeTea, minutes: 120, on: false)]
        XCTAssertTrue(day(rules: off, now: at(5, 9)).answers.isEmpty)
    }

    // MARK: Schedule

    func testEveryOtherDayHoldsAcrossDaylightSaving() {
        // US clocks change on 14 March 2027.
        let s = Schedule(pattern: .everyOtherDay, times: [600], anchorDay: "2027-03-13")
        XCTAssertTrue(s.isDoseDay(at(13, 23, month: 3), calendar: cal))
        XCTAssertFalse(s.isDoseDay(at(14, 12, month: 3), calendar: cal))
        XCTAssertTrue(s.isDoseDay(at(15, 0, month: 3), calendar: cal))
        XCTAssertTrue(s.isDoseDay(at(11, 12, month: 3), calendar: cal))
    }

    func testRestDayPointsToTheNextDose() {
        let s = Schedule(pattern: .everyOtherDay, times: [600], anchorDay: "2027-01-04")
        let d = day(s, now: at(5, 12))
        XCTAssertFalse(d.hasDosesToday)
        XCTAssertEqual(d.nextDose?.at, at(6, 10))
    }

    func testWeekdaysWithoutAnyDayHaveNoNextDose() {
        XCTAssertNil(day(Schedule(pattern: .weekdays), now: at(5, 12)).nextDose)
    }

    func testDosesAreSortedAndALateOneStaysPending() {
        let d = day(Schedule(times: [1200, 480]), now: at(5, 12))
        XCTAssertEqual(d.pending.map(\.at), [at(5, 8), at(5, 20)])
        XCTAssertEqual(d.nextDose?.at, at(5, 8))
    }

    // MARK: Dial

    func testDialArcsSplitAtMidnight() {
        XCTAssertEqual(DialArc.around(minute: 720, gap: 120), [DialArc(from: 600 / 1440, to: 840 / 1440)])
        XCTAssertEqual(DialArc.around(minute: 60, gap: 120),
                       [DialArc(from: 0, to: 180 / 1440), DialArc(from: 1380 / 1440, to: 1)])
        XCTAssertEqual(DialArc.around(minute: 1380, gap: 120),
                       [DialArc(from: 0, to: 60 / 1440), DialArc(from: 1260 / 1440, to: 1)])
        XCTAssertEqual(DialArc.around(minute: 720, gap: 720), [DialArc(from: 0, to: 1)])
    }

    // MARK: Reminders

    private func plan(_ s: Schedule, doses: [DoseRecord] = [], now: Date) -> ReminderPlan {
        ReminderPlan.make(schedule: s, rules: coffee, doses: doses, remindDose: true, remindWindow: true, now: now, calendar: cal)
    }

    func testRemindersStayBelowTheSystemLimit() {
        let doses = [DoseRecord(day: "2027-01-05", slot: 99, takenAt: at(5, 0))]
        XCTAssertLessThan(plan(Schedule(times: [480, 840, 1200]), doses: doses, now: at(5, 0, 1)).items.count, 64)
    }

    func testNoReminderForALoggedDoseAndOneWhenTheWindowEnds() {
        let doses = [DoseRecord(day: "2027-01-05", slot: 0, takenAt: at(5, 9))]
        let items = plan(Schedule(), doses: doses, now: at(5, 9, 30)).items
        XCTAssertEqual(items.first, .init(id: "window-over", kind: .windowOver, at: at(5, 11)))
        XCTAssertEqual(items.dropFirst().first?.at, at(6, 10))
    }

    // MARK: Blood tests

    func testUnitsConvert() {
        XCTAssertEqual(BloodUnit.gPerL.convert(120, to: .gPerDL), 12, accuracy: 0.001)
        XCTAssertEqual(BloodUnit.mmolPerL.convert(7.4472, to: .gPerDL), 12, accuracy: 0.001)
        XCTAssertEqual(BloodUnit.ugPerL.convert(18, to: .ngPerML), 18)
    }

    func testLabNumbersAcceptAComma() {
        XCTAssertEqual(LabNumber.parse(" 12,5 "), 12.5)
        XCTAssertNil(LabNumber.parse("0"))
        XCTAssertNil(LabNumber.parse("inf"))
        XCTAssertNil(LabNumber.parse("abc"))
    }

    // MARK: Report

    private func report(_ s: Schedule = Schedule(), started: Date, doses: [DoseRecord] = [], intakes: [Intake] = [],
                        effects: [EffectRecord] = [], now: Date) -> VisitReport {
        VisitReport.make(days: 30, started: started, schedule: s, rules: coffee, doses: doses, intakes: intakes,
                         effects: effects, now: now, calendar: cal)
    }

    func testReportCountsFromTheStartAndNotLaterToday() {
        let doses = [DoseRecord(day: "2027-01-04", slot: 0, takenAt: at(4, 10)),
                     DoseRecord(day: "2027-01-05", slot: 0, takenAt: nil)]
        let r = report(started: at(4, 8), doses: doses, now: at(7, 9))
        XCTAssertEqual([r.planned, r.taken, r.skipped, r.unlogged], [3, 1, 1, 1])
    }

    func testReportDoesNotCountADoseFromBeforeTheStart() {
        XCTAssertEqual(report(started: at(5, 15), now: at(5, 20)).planned, 0)
    }

    func testReportCountsDosesKeptApartInBothDirections() {
        let doses = [DoseRecord(day: "2027-01-04", slot: 0, takenAt: at(4, 10)),
                     DoseRecord(day: "2027-01-05", slot: 0, takenAt: at(5, 10)),
                     DoseRecord(day: "2027-01-06", slot: 0, takenAt: at(6, 10))]
        let intakes = [Intake(item: .coffeeTea, at: at(4, 9)), Intake(item: .coffeeTea, at: at(5, 11)),
                       Intake(item: .coffeeTea, at: at(6, 12))]
        XCTAssertEqual(report(started: at(4, 0), doses: doses, intakes: intakes, now: at(6, 13)).keptApart, 1)
    }

    func testReportGroupsEffectsByDay() {
        let effects = [EffectRecord(kind: .nausea, severity: 1, at: at(4, 10)),
                       EffectRecord(kind: .nausea, severity: 3, at: at(4, 12))]
        XCTAssertEqual(report(started: at(4, 0), effects: effects, now: at(5, 9)).effects,
                       [.init(kind: .nausea, days: 1, worst: 3)])
    }
}
