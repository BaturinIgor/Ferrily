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
        IronDay.make(timeline: ScheduleTimeline(schedule), rules: rules ?? coffee, doses: doses, intakes: intakes, now: now, calendar: cal)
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

    private func plan(_ s: Schedule, doses: [DoseRecord] = [], options: ReminderPlan.Options = .init(), now: Date) -> ReminderPlan {
        ReminderPlan.make(timeline: ScheduleTimeline(s), rules: coffee, doses: doses, options: options, now: now, calendar: cal)
    }

    func testRemindersStayBelowTheSystemLimit() {
        let doses = [DoseRecord(day: "2027-01-05", slot: 99, takenAt: at(5, 0))]
        let all = ReminderPlan.Options(lastCall: true, tabletsLeft: 1, nextBloodTest: at(9, 9))
        let items = plan(Schedule(times: [480, 840, 1200]), doses: doses, options: all, now: at(5, 0, 1)).items
        XCTAssertLessThan(items.count, 64)
        XCTAssertEqual(items.map(\.at), items.map(\.at).sorted())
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
        VisitReport.make(days: 30, started: started, timeline: ScheduleTimeline(s), rules: coffee, doses: doses, intakes: intakes,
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

    // MARK: Last call, refill, blood test

    func testLastCallComesBeforeTheWindow() {
        let items = plan(Schedule(), options: .init(dose: false, lastCall: true), now: at(5, 6)).items
        XCTAssertEqual(items.first, .init(id: "last-call-2027-01-05-0", kind: .lastCall, at: at(5, 7, 45)))
    }

    func testRefillReminderOnlyWhenLow() {
        func kinds(_ left: Int?) -> [ReminderPlan.Kind] {
            plan(Schedule(), options: .init(dose: false, tabletsLeft: left, tabletsPerDose: 2), now: at(5, 12)).items.map(\.kind)
        }
        XCTAssertEqual(kinds(14), [.refill])
        XCTAssertEqual(kinds(15), [])
        XCTAssertEqual(kinds(nil), [])
    }

    func testCheckInReminderComesOnceAWeek() {
        func when(_ now: Date) -> [Date] {
            plan(Schedule(), options: .init(dose: false, windowOver: false, lastCheckIn: at(1, 9)), now: now).items
                .filter { $0.kind == .checkIn }.map(\.at)
        }
        XCTAssertEqual(when(at(5, 12)), [at(8, 18, 30)])
        XCTAssertEqual(when(at(8, 19)), [at(15, 18, 30)])
        XCTAssertEqual(when(at(12, 9)), [at(15, 18, 30)])
    }

    func testBloodTestReminderTheEveningBefore() {
        let items = plan(Schedule(), options: .init(dose: false, nextBloodTest: at(9, 8)), now: at(5, 12)).items
        XCTAssertEqual(items.map(\.at), [at(8, 18)])
    }

    func testCheckInReminderAWeekAfterTheLastOne() {
        func when(_ last: Date, now: Date) -> [Date] {
            plan(Schedule(), options: .init(dose: false, lastCheckIn: last), now: now).items.map(\.at)
        }
        XCTAssertEqual(when(at(1, 9), now: at(5, 12)), [at(8, 18, 30)])
        XCTAssertEqual(when(at(1, 9), now: at(20, 12)), [at(22, 18, 30)])
        XCTAssertEqual(when(at(1, 9), now: at(22, 19)), [at(29, 18, 30)])
    }

    // MARK: Course

    func testCourseNumbersNeverReset() {
        let doses = takenDays([1, 2, 5, 9]) + [DoseRecord(day: "2027-01-03", slot: 0, takenAt: nil)]
        let tests = [TestRecord(marker: .ferritin, value: 9, unit: .ngPerML, at: at(4, 9))]
        let c = CourseStats.make(started: at(1, 8), doses: doses, tests: tests, checkIns: [], nextTest: at(20, 9),
                                 now: at(10, 23), calendar: cal)
        XCTAssertEqual(c, CourseStats(day: 10, dosesTaken: 4, sinceLastTest: 2, daysToNextTest: 10, checkInDue: true))
    }

    func testCheckInIsNotDueRightAfterOne() {
        let recent = [CheckInRecord(scores: ["energy": 3], at: at(8, 9))]
        let c = CourseStats.make(started: at(1, 8), doses: [], tests: [], checkIns: recent, nextTest: at(2, 9), now: at(10, 9), calendar: cal)
        XCTAssertFalse(c.checkInDue)
        XCTAssertNil(c.daysToNextTest)
        XCTAssertNil(c.sinceLastTest)
    }

    func testMilestonesAndTrend() {
        XCTAssertEqual(CourseStats.milestone(afterDose: 1), .firstDose)
        XCTAssertEqual(CourseStats.milestone(afterDose: 30), .doses(30))
        XCTAssertNil(CourseStats.milestone(afterDose: 31))
        let records = [CheckInRecord(scores: ["energy": 4], at: at(9, 9)), CheckInRecord(scores: ["energy": 2, "legs": 1], at: at(2, 9))]
        XCTAssertEqual(FeelingTrend.points(.energy, in: records).map(\.score), [2, 4])
        XCTAssertEqual(FeelingTrend.points(.legs, in: records).count, 1)
    }

    // MARK: Schedule history

    func testANewScheduleLeavesThePastAlone() {
        var t = ScheduleTimeline(Schedule(pattern: .everyOtherDay, anchorDay: "2027-01-01"), from: "2027-01-01")
        t.set(Schedule(), from: "2027-01-05")
        XCTAssertTrue(t.doses(on: at(4, 12), calendar: cal).isEmpty)
        XCTAssertEqual(t.doses(on: at(6, 12), calendar: cal).count, 1)
        t.set(Schedule(times: [480]), from: "2027-01-05")
        XCTAssertEqual(t.changes.count, 2)
    }

    func testMergedKeepsTakenOverSkippedAndEveryExtra() {
        let a = DoseRecord(day: "2027-01-05", slot: 0, takenAt: nil), b = DoseRecord(day: "2027-01-05", slot: 0, takenAt: at(5, 10))
        let extra = DoseRecord(day: "2027-01-05", slot: 99, takenAt: at(5, 20))
        XCTAssertEqual(DoseRecord.merged([a, b, extra, extra]), [b, extra, extra])
        XCTAssertEqual(DoseRecord.merged([b, a]), [b])
    }

    // MARK: Calendar

    func testDayStatuses() {
        let doses = [DoseRecord(day: "2027-01-04", slot: 0, takenAt: at(4, 10)), DoseRecord(day: "2027-01-06", slot: 0, takenAt: nil)]
        let h = History(timeline: ScheduleTimeline(Schedule()), doses: doses, started: at(4, 8), now: at(8, 9), calendar: cal)
        XCTAssertEqual((3...9).map { h.status(of: at($0, 12)) }, [.outside, .taken, .missed, .skipped, .missed, .open, .outside])
    }

    func testPartlyTakenAndRestDays() {
        let s = Schedule(pattern: .everyOtherDay, times: [480, 1200], anchorDay: "2027-01-04")
        let doses = [DoseRecord(day: "2027-01-04", slot: 0, takenAt: at(4, 8))]
        let h = History(timeline: ScheduleTimeline(s), doses: doses, started: at(4, 0), now: at(8, 9), calendar: cal)
        XCTAssertEqual(h.status(of: at(4, 12)), .partly)
        XCTAssertEqual(h.status(of: at(5, 12)), .rest)
    }

    func testMonthGridStartsOnTheFirstWeekday() {
        let weeks = History.weeks(of: at(15, 0), calendar: cal)
        XCTAssertEqual(weeks.flatMap { $0 }.compactMap { $0 }.count, 31)
        XCTAssertTrue(weeks.allSatisfy { $0.count == 7 })
        // 1 January 2027 is a Friday; US weeks start on Sunday.
        XCTAssertEqual(weeks[0].firstIndex { $0 != nil }, 5)
    }

    // MARK: Planner

    func testPlannerFindsTheWidestSlot() {
        let habits = [Habit(item: .coffeeTea, minute: 480), Habit(item: .coffeeTea, minute: 840)]
        let p = DayPlanner.make(habits: habits, rules: coffee, wake: 420, sleep: 1380)
        XCTAssertEqual(p.slots, [.init(from: 600, to: 720), .init(from: 960, to: 1380)])
        XCTAssertEqual(p.best, .init(from: 960, to: 1380))
    }

    func testPlannerCountsAcrossMidnight() {
        let p = DayPlanner.make(habits: [Habit(item: .coffeeTea, minute: 30)], rules: coffee, wake: 1200, sleep: 60)
        XCTAssertEqual(p.slots, [.init(from: 1200, to: 1350)])
    }

    func testPlannerNamesWhatBlocksADay() {
        let habits = [Habit(item: .coffeeTea, minute: 480), Habit(item: .coffeeTea, minute: 720)]
        let p = DayPlanner.make(habits: habits, rules: [GapRule(item: .coffeeTea, minutes: 180, on: true)], wake: 480, sleep: 780)
        XCTAssertTrue(p.slots.isEmpty)
        XCTAssertEqual(p.blockers, [.coffeeTea])
    }

    // MARK: Insights

    private func insights(doses: [DoseRecord], intakes: [Intake] = [], effects: [EffectRecord] = [], tests: [TestRecord] = [],
                          schedule: Schedule = Schedule(), now: Date) -> [Insight] {
        Insight.make(timeline: ScheduleTimeline(schedule), rules: coffee, doses: doses, intakes: intakes, effects: effects,
                     tests: tests, started: at(1, 0), now: now, calendar: cal)
    }

    private func takenDays(_ days: [Int], hour: Int = 10) -> [DoseRecord] {
        days.map { DoseRecord(day: String(format: "2027-01-%02d", $0), slot: 0, takenAt: at($0, hour)) }
    }

    func testEffectsAreCountedOnIronDaysAndOtherDays() {
        let s = Schedule(pattern: .everyOtherDay, anchorDay: "2027-01-01")
        let effects = [1, 3, 5, 6].map { EffectRecord(kind: .nausea, severity: 1, at: at($0, 15)) }
        let out = insights(doses: takenDays([1, 3, 5, 7, 9]), effects: effects, schedule: s, now: at(10, 20))
        XCTAssertTrue(out.contains(.effectDays(kind: .nausea, ironDays: 3, ofIron: 5, otherDays: 1, ofOther: 5)))
    }

    func testFerritinChangeUsesOneUnitAndCountsDoses() {
        let tests = [TestRecord(marker: .ferritin, value: 12, unit: .ngPerML, at: at(1, 9)),
                     TestRecord(marker: .ferritin, value: 25, unit: .ugPerL, at: at(20, 9))]
        XCTAssertEqual(insights(doses: takenDays([2, 3]), tests: tests, now: at(21, 9)).first,
                       .ferritin(from: 12, to: 25, unit: .ugPerL, doses: 2, days: 19))
    }

    func testUsualDelay() {
        let out = insights(doses: takenDays(Array(1...8), hour: 11), now: at(9, 9))
        XCTAssertTrue(out.contains(.usualDelay(minutes: 60, doses: 8)))
    }

    func testAShortLogGivesNoInsights() {
        XCTAssertEqual(insights(doses: takenDays([1, 2]), now: at(3, 9)), [])
    }

    // MARK: Backup

    func testBackupComesBackTheSame() throws {
        var s = Snapshot()
        s.plan = .init(createdAt: at(1, 8), medicine: "Iron", dose: "1", timeline: ScheduleTimeline(Schedule()), rules: GapRule.starting,
                       habits: [Habit(item: .dairy, minute: 480)], wake: 420, sleep: 1380, tabletsLeft: 20, tabletsPerDose: 1,
                       nextBloodTest: nil, questions: "?", notes: "orange juice", theme: .ocean)
        s.doses = [.init(id: UUID(), value: DoseRecord(day: "2027-01-05", slot: 0, takenAt: at(5, 10)), loggedAt: at(5, 10), deletedAt: at(6, 1))]
        s.tests = [.init(id: UUID(), value: TestRecord(marker: .crp, value: 1.5, unit: .mgPerL, at: at(2, 9)), note: "lab", loggedAt: at(2, 9))]
        s.checkIns = [.init(id: UUID(), value: CheckInRecord(scores: ["energy": 4], at: at(6, 9)), loggedAt: at(6, 9))]
        XCTAssertEqual(try BackupFile.decode(BackupFile.encode(s, at: at(7, 7))).data, s)
    }

    func testBackupRefusesOtherAndNewerFiles() {
        func error(_ json: String) -> BackupFile.ReadError? {
            do { _ = try BackupFile.decode(Data(json.utf8)); return nil } catch { return error as? BackupFile.ReadError }
        }
        XCTAssertEqual(error("{}"), .notABackup)
        XCTAssertEqual(error("{\"format\":\"ferrily-backup\",\"formatVersion\":99}"), .newerVersion)
        XCTAssertEqual(error("{\"format\":\"ferrily-backup\",\"formatVersion\":1}"), .damaged)
    }

    func testCSVDefusesFormulasAndQuotes() {
        XCTAssertEqual(CSV.file([["=1+1", "a \"b\""]]), "\"'=1+1\",\"a \"\"b\"\"\"\r\n")
    }

    // MARK: Widgets

    private func glance(doses: [DoseRecord] = [], intakes: [Intake] = [], now: Date) -> GlanceState {
        GlanceState.make(GlanceData(timeline: ScheduleTimeline(Schedule()), rules: coffee, doses: doses, intakes: intakes, theme: .ember),
                         now: now, calendar: cal)
    }

    func testGlanceStates() {
        let taken = [DoseRecord(day: "2027-01-05", slot: 0, takenAt: at(5, 10))]
        XCTAssertEqual(glance(now: at(5, 9)), .next(at(5, 10)))
        XCTAssertEqual(glance(now: at(5, 10)), .takeNow)
        XCTAssertEqual(glance(intakes: [Intake(item: .coffeeTea, at: at(5, 9))], now: at(5, 10)), .blocked(until: at(5, 11)))
        XCTAssertEqual(glance(doses: taken, now: at(5, 11)), .window(taken: at(5, 10), until: at(5, 12)))
        XCTAssertEqual(glance(doses: taken, now: at(5, 12)), .next(at(6, 10)))
    }

    // MARK: Colors

    func testTextIsReadableInBothThemes() {
        typealias H = PaletteHex
        let pairs: [(String, H.Pair, H.Pair)] = [
            ("ink/bg", H.ink, H.bg), ("ink/card", H.ink, H.card), ("muted/bg", H.muted, H.bg), ("muted/card", H.muted, H.card),
            ("accent/card", H.accent, H.card), ("accent/bg", H.accent, H.bg), ("accent/soft", H.accent, H.accentSoft),
            ("good/card", H.good, H.card), ("good/soft", H.good, H.goodSoft),
        ]
        for (name, text, back) in pairs {
            XCTAssertGreaterThanOrEqual(Contrast.ratio(text.light, back.light), 4.5, "\(name) light")
            XCTAssertGreaterThanOrEqual(Contrast.ratio(text.dark, back.dark), 4.5, "\(name) dark")
        }
        XCTAssertGreaterThanOrEqual(Contrast.ratio(0xFFFFFF, H.fill.light), 4.5)
        XCTAssertGreaterThanOrEqual(Contrast.ratio(0xFFFFFF, H.fill.dark), 4.5)
        for theme in DialTheme.allCases {
            for color in theme.colors { XCTAssertGreaterThanOrEqual(Contrast.ratio(0xFFFFFF, color), 4.5, theme.rawValue) }
        }
    }
}
